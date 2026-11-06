#!/usr/bin/env pwsh
# coverage_check — every behavioural clause-ID resolves to >=1 test-ID, both directions.
#
# Generic gate. Stack-agnostic: pure text scan parameterised by gates.config.json.
#
# Default mode  : clauses from spec shards (paths.spec); tags from test files (testGlobs).
# -Plan mode    : tags from the Stage-4 test plan (a *plan* shard tagged with @clause: lines),
#                 so the plan is coverage-checked before any test exists. Plan glob:
#                 -PlanGlob > paths.plan > paths.spec with its last segment *X made
#                 *plan*X (so *.body.html shards get *plan*.body.html) > spec/**/*plan*.body.md.
#
# Clause-set scope:
#   default       = WHOLE-CORPUS — every clause in paths.spec needs a test. This is the
#                   SHIP-TIME invariant; run it with no flag at Stage 5/7.
#   -Manifest <f> = PER-UNIT — restrict the clause set to the clause-IDs listed in the
#                   shard manifest <f> (one clause-ID per line, OR any text whose clause-IDs
#                   are matched by clauseIdRegex). For fast in-loop feedback on a single
#                   shard/unit; NOT a substitute for the whole-corpus ship check.
#
# The clause set is the DECLARED, LIVE clauses (Get-ClauseDecls in _common.ps1): an ID declared
# by its own anchor or leading a heading / definition line, outside paths.archive (default
# spec/archive/**, non-normative). An ID merely cited is not a clause (link_check resolves it).
# A clause whose declaring line carries a tombstone (clauseRetiredRegex: SUPERSEDED / MOVED /
# REMOVED <date>) is retired: no test may tag it, and a tag that does is dangling.
# No declaration anywhere: every clause-ID in the spec is a clause, with a NOTE.
#
# A clause CB.12 is "covered" when some test/plan file contains the literal tag
# "<testClauseTag>CB.12" (default tag prefix "@clause:").
#
# PASS when clauses == tagged (no orphan clauses, no tags for unknown or retired clauses).
# Exit 0 PASS, 1 FAIL, 2 config/usage error.
#
# Usage:
#   pwsh gates/coverage_check.ps1 [-Config gates/gates.config.json] [-Plan]
#        [-PlanGlob <glob>] [-Manifest <file>]

[CmdletBinding()]
param(
    [string]$Config = 'gates/gates.config.json',
    [switch]$Plan,
    [string]$PlanGlob = '',
    [string]$Manifest
)
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_common.ps1"

$cfg = Read-Config $Config 'coverage_check'

$clausePattern = Get-CfgValue $cfg 'clauseIdRegex' '\b[A-Z]{2,}\.\d+\b'
$tagPrefix     = Get-CfgValue $cfg 'testClauseTag' '@clause:'
$specGlob      = 'spec/**/*.body.md'
if ($cfg.PSObject.Properties.Name -contains 'paths' -and $cfg.paths -and ($cfg.paths.PSObject.Properties.Name -contains 'spec') -and $cfg.paths.spec) {
    $specGlob = $cfg.paths.spec
}
if (-not $PlanGlob -and $cfg.PSObject.Properties.Name -contains 'paths' -and $cfg.paths -and ($cfg.paths.PSObject.Properties.Name -contains 'plan') -and $cfg.paths.plan) {
    $PlanGlob = $cfg.paths.plan
}
if (-not $PlanGlob) {
    $last = $specGlob.Substring($specGlob.LastIndexOf('/') + 1)
    if ($last.Length -gt 1 -and $last.StartsWith('*') -and -not $last.StartsWith('**')) {
        $PlanGlob = $specGlob.Substring(0, $specGlob.Length - $last.Length) + '*plan' + $last
    } else {
        $PlanGlob = 'spec/**/*plan*.body.md'
    }
}
$testGlobs = $null
if ($cfg.PSObject.Properties.Name -contains 'testGlobs' -and $cfg.testGlobs) { $testGlobs = @($cfg.testGlobs) }
if (-not $testGlobs) {
    $defTests = 'tests/**'
    if ($cfg.PSObject.Properties.Name -contains 'paths' -and $cfg.paths -and ($cfg.paths.PSObject.Properties.Name -contains 'tests') -and $cfg.paths.tests) { $defTests = $cfg.paths.tests }
    $testGlobs = @($defTests)
}

$clauseRe = [regex]$clausePattern

$specFiles = @(Remove-Archived (Expand-Globs $specGlob) $cfg)
if ($specFiles.Count -eq 0) {
    Write-Output "FAIL coverage_check: no spec shards matched $specGlob"
    exit 1
}

$decls = @(Get-ClauseDecls $specFiles $cfg)
if ($decls.Count -eq 0) {
    Write-Output "NOTE coverage_check: no clause declarations found (anchor, heading or definition line); treating every clause-ID in the spec as a clause."
    $decls = @(foreach ($p in $specFiles) {
        foreach ($m in $clauseRe.Matches((Read-FileText $p))) { [pscustomobject]@{ st = 'D'; id = $m.Value; file = $p; line = 0 } }
    })
}
# Retired wins: an ID tombstoned anywhere is retired, though a stale copy still declares it live.
$retiredIds = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($d in $decls) { if ($d.st -eq 'R') { [void]$retiredIds.Add($d.id) } }

# clause-ID -> set(shard paths declaring it)
$clauses = @{}
foreach ($d in $decls) {
    if ($d.st -ne 'D' -or $retiredIds.Contains($d.id)) { continue }
    if (-not $clauses.ContainsKey($d.id)) { $clauses[$d.id] = New-Object 'System.Collections.Generic.HashSet[string]' }
    [void]$clauses[$d.id].Add($d.file)
}

$scope = 'whole-corpus'
if ($Manifest) {
    if (-not (Test-Path -LiteralPath $Manifest -PathType Leaf)) {
        Write-Output "FAIL coverage_check: cannot read manifest ${Manifest}: no such file"
        exit 2
    }
    # Restrict the clause set to clause-IDs named in the manifest (one per line, or any
    # clause-IDs matched by clauseIdRegex anywhere in the file — the per-unit shard manifest).
    $manifestText = Read-FileText $Manifest
    $wanted = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($m in $clauseRe.Matches($manifestText)) { [void]$wanted.Add($m.Value) }
    $filtered = @{}
    foreach ($cid in $clauses.Keys) {
        if ($wanted.Contains($cid)) { $filtered[$cid] = $clauses[$cid] }
    }
    $clauses = $filtered
    $retiredIds = [System.Collections.Generic.HashSet[string]]::new([string[]]@($retiredIds | Where-Object { $wanted.Contains($_) }))
    $scope = "manifest $Manifest"
}

if ($Plan) {
    $tagFiles = Expand-Globs $PlanGlob
    $what = 'test plan'
} else {
    $tagFiles = Expand-Globs $testGlobs
    $what = 'tests'
    # A tag in a note, README or fixture description covers nothing: exclude non-test text
    # files from the tag scan (testTagExcludeGlobs; default markdown + plain text).
    $exclGlobs = @('**/*.md', '**/*.txt')
    if ($cfg.PSObject.Properties.Name -contains 'testTagExcludeGlobs' -and $null -ne $cfg.testTagExcludeGlobs) { $exclGlobs = @($cfg.testTagExcludeGlobs) }
    $exclRes = @()
    foreach ($g in $exclGlobs) { if ($g) { $exclRes += ,(ConvertTo-Regex $g) } }
    if ($exclRes.Count -gt 0) {
        $tagFiles = @($tagFiles | Where-Object { $p = $_; -not ($exclRes | Where-Object { $_.IsMatch($p) } | Select-Object -First 1) })
    }
}

# clause-ID -> set(test/plan paths tagging it)
$tagRe = [regex]([regex]::Escape($tagPrefix) + '\s*(' + $clausePattern + ')')
$tags = @{}
foreach ($p in $tagFiles) {
    $text = Read-FileText $p
    foreach ($m in $tagRe.Matches($text)) {
        $cid = $m.Groups[1].Value
        if (-not $tags.ContainsKey($cid)) { $tags[$cid] = New-Object 'System.Collections.Generic.HashSet[string]' }
        [void]$tags[$cid].Add($p)
    }
}

if ($Manifest) {
    # Per-unit scope: only judge tags for clause-IDs in this manifest. A tag pointing at a
    # real clause OUTSIDE the manifest is another unit's concern, not a dangling tag here.
    $tagsScoped = @{}
    foreach ($cid in $tags.Keys) {
        if ($wanted.Contains($cid)) { $tagsScoped[$cid] = $tags[$cid] }
    }
    $tags = $tagsScoped
}

$clauseIds = [System.Collections.Generic.HashSet[string]]::new([string[]]@($clauses.Keys))
$taggedIds = [System.Collections.Generic.HashSet[string]]::new([string[]]@($tags.Keys))

$orphans = @($clauses.Keys | Where-Object { -not $taggedIds.Contains($_) } | Sort-Object)
$dangling = @($tags.Keys   | Where-Object { -not $clauseIds.Contains($_) } | Sort-Object)
# A dangling tag names an unknown clause, or a retired one (a tombstone has no behaviour to test).
$retiredTags = @($dangling | Where-Object { $retiredIds.Contains($_) })
$unknown = @($dangling | Where-Object { -not $retiredIds.Contains($_) })
$retiredNote = if ($retiredIds.Count -gt 0) { "; $($retiredIds.Count) retired" } else { '' }

# A tag on a skipped / focused test covers nothing. The gate cannot prove a test RAN (that is
# suite_green + the Matrix audit at Stage 7); it can at least name the files carrying skip or
# only markers so the reviewer looks.
if (-not $Plan) {
    $skipRe = [regex]'\.skip\(|\bxit\(|\bxdescribe\(|\bxtest\(|pytest\.mark\.skip|\[Ignore|\[Skip|@Ignore\b|@Disabled\b|t\.Skip\(|\.only\('
    $taggedFiles = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($set in $tags.Values) { foreach ($f in $set) { [void]$taggedFiles.Add($f) } }
    foreach ($f in ($taggedFiles | Sort-Object)) {
        $n = @((Read-FileLines $f) | Where-Object { $skipRe.IsMatch($_) }).Count
        if ($n -gt 0) { Write-Output "WARN coverage_check: $f has $n skip/only marker line(s) - a skipped test covers nothing; the suite must run it." }
    }
}

if ($orphans.Count -eq 0 -and $dangling.Count -eq 0) {
    Write-Output "PASS coverage_check ($what, $scope): $($clauseIds.Count) clauses, all covered$retiredNote."
    exit 0
}

Write-Output "FAIL coverage_check ($what, $scope): $($orphans.Count) uncovered clause(s), $($dangling.Count) dangling tag(s)."
foreach ($cid in $orphans) {
    $where = ($clauses[$cid] | Sort-Object) -join ', '
    Write-Output "  UNCOVERED $cid  (declared in $where)"
}
foreach ($cid in $unknown) {
    $where = ($tags[$cid] | Sort-Object) -join ', '
    Write-Output "  UNKNOWN-CLAUSE $cid  (tagged in $where)"
}
foreach ($cid in $retiredTags) {
    $where = ($tags[$cid] | Sort-Object) -join ', '
    Write-Output "  RETIRED-CLAUSE $cid  (tagged in $where; the clause is tombstoned - drop the tag)"
}
exit 1
