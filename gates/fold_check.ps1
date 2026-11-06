#!/usr/bin/env pwsh
# fold_check — the fold is committed by itself, names a resolving unit, and puts no provenance in the spec.
#
# Generic, MODE-BLIND gate (Mode A external tracker and Mode B on-disk backlog alike). Enforces
# invariant 7: at ship the unit folds into the canonical spec as terse current-state text; the spec
# change is committed by itself, and its message names the unit and says why. Provenance lives in
# git (log / blame on the shard) and on the changelog item, never in the spec text.
#
# Every non-merge commit in <base>..HEAD that changes a live spec shard (paths.spec minus
# paths.archive) is judged. It FAILs when:
#   MIXED        it also changes a file outside the spec home - paths.spec, paths.archive,
#                structureGlobs, buildPlan.glob, foldCheck.backlogRoot, foldCheck.allowGlobs (default
#                spec/index.html, the compiled view). Code, tests and config ride in their own commits.
#   NO-UNIT      its message names no unit-id (unitIdRegex).
#   UNRESOLVED   it names unit-ids, but none resolves.
#   PROVENANCE   a line it adds to a shard carries a pin "per <unit-id>, YYYY-MM-DD". History goes in
#                the commit message; a pin already in the spec is stripped when its clause changes.
# The run also FAILs on UNCOMMITTED live spec shards (modified or untracked): commit the fold first.
#
# Resolution of a <unit-id>:
#   * Mode B (default): under foldCheck.backlogRoot, a file or dir named <unit-id>*, or a
#     heading / anchor (id=, name=, {#..}) naming the unit inside any file. backlogRoot may
#     also name a single backlog file (one heading per item).
#   * Mode A: if foldCheck.resolveCmd is set ({unit} substituted) it is run; exit 0 = resolves.
#   * Neither a resolver nor backlogRoot on disk -> "syntactically valid unit-id" + a NOTE.
# One resolving unit-id in the message is enough (a message may also name SHA-256 or UTF-8).
#
# FAIL CLOSED: no git, or a base that does not resolve, is exit 2. Exit 0 PASS, 1 FAIL, 2 config/usage.
#
# -Strict: when a resolver IS configured (foldCheck.resolveCmd) but ERRORS or returns non-zero,
# treat the unit as UNRESOLVED instead of degrading to "syntactic unit-id + NOTE". CI MUST run with
# -Strict so an offline/broken resolver cannot fail open.
#
# Usage:  pwsh gates/fold_check.ps1 [-Config gates/gates.config.json] [-Base <ref>] [-Strict]

[CmdletBinding()]
param(
    [string]$Config = 'gates/gates.config.json',
    [string]$Base,
    [switch]$Strict
)
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_common.ps1"

$GateName = 'fold_check'
$cfg = Read-Config $Config $GateName
$base = $Base
if (-not $base) { $base = Get-CfgValue $cfg 'baseRef' 'main' }

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Output "FAIL ${GateName}: git unavailable - the fold is judged by its commits."
    exit 2
}
git rev-parse --verify --quiet "$base^{commit}" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Output "FAIL ${GateName}: baseRef '$base' does not resolve - set baseRef to the ship base."
    exit 2
}

function Test-AnyMatch([string]$path, $regexes) {
    foreach ($re in $regexes) { if ($re.IsMatch($path)) { return $true } }
    return $false
}

# Live spec shards: paths.spec minus paths.archive.
$paths = Get-CfgValue $cfg 'paths' $null
$specGlobs = @(Get-CfgList $paths 'spec'); if ($specGlobs.Count -eq 0) { $specGlobs = @('spec/**/*.body.md') }
$specRes = @($specGlobs | ForEach-Object { ConvertTo-Regex ($_ -replace '\\', '/') })
$archRes = @(Get-ArchiveRegexes $cfg)
function Test-LiveSpec([string]$p) { return (Test-AnyMatch $p $specRes) -and -not (Test-AnyMatch $p $archRes) }

# The spec home: what a fold commit may touch.
$fc = Get-CfgValue $cfg 'foldCheck' $null
$arc = @(Get-CfgList $paths 'archive'); if ($arc.Count -eq 0) { $arc = @('spec/archive/**') }
$struct = @(Get-CfgList $cfg 'structureGlobs'); if ($struct.Count -eq 0) { $struct = @('**/*.structure.body.md') }
$bp = Get-CfgValue $cfg 'buildPlan' $null
$buildPlan = [string](Get-CfgValue $bp 'glob' '**/*.buildplan.md')
$allow = @('spec/index.html')
if ($fc -and ($fc.PSObject.Properties.Name -contains 'allowGlobs')) { $allow = @(Get-CfgList $fc 'allowGlobs') }
$backlogRoot = [string](Get-CfgValue $fc 'backlogRoot' 'backlog')
$homeRes = @(@($specGlobs + $arc + $struct + @($buildPlan) + $allow + @($backlogRoot, "$backlogRoot/**")) |
    Where-Object { $_ } | ForEach-Object { ConvertTo-Regex ($_ -replace '\\', '/') })

$unitPattern = [string](Get-CfgValue $cfg 'unitIdRegex' '\b[A-Z]+-\d+\b')
$unitRe = [regex]$unitPattern
$pinRe = [regex]('per\s+(?:' + $unitPattern + ')\s*,\s*[0-9]{4}-[0-9]{2}-[0-9]{2}')
$resolveCmd = Get-CfgValue $fc 'resolveCmd' $null

# Test-NamesUnit: some file at/under $path has a heading or anchor naming $unit.
function Test-NamesUnit([string]$unit, [string]$path) {
    $wordRe = [regex]('(?<![A-Za-z0-9_])' + [regex]::Escape($unit) + '(?![A-Za-z0-9_])')
    $anchors = @("id=""$unit""", "id='$unit'", "name=""$unit""", "name='$unit'", "{#$unit}")
    $files = if (Test-Path -LiteralPath $path -PathType Leaf) { @(Get-Item -LiteralPath $path) } else { @(Get-ChildItem -LiteralPath $path -Recurse -File -Force -ErrorAction SilentlyContinue) }
    foreach ($file in $files) {
        foreach ($line in (Read-FileLines $file.FullName)) {
            if ($line -match '^[ \t]*#+[ \t]' -and $wordRe.IsMatch($line)) { return $true }
            foreach ($a in $anchors) { if ($line.Contains($a)) { return $true } }
        }
    }
    return $false
}

# Resolve-Unit: '' when the unit resolves, else the reason. Cached, so each unit resolves (and NOTEs) once.
$notes = New-Object System.Collections.Generic.List[string]
$resolved = @{}
function Resolve-Unit([string]$unit) {
    if ($resolved.ContainsKey($unit)) { return $resolved[$unit] }
    $why = ''
    if ($resolveCmd) {
        $expanded = $resolveCmd -replace '\{unit\}', $unit
        $rc = 1
        try {
            if (Test-WindowsHost) { cmd.exe /c $expanded 2>&1 | Out-Null } else { sh -c $expanded 2>&1 | Out-Null }
            $rc = $LASTEXITCODE
        } catch { $rc = 1 }
        if ($rc -ne 0) {
            if ($Strict) { $why = 'resolveCmd did not resolve it (strict)' }
            else { $notes.Add("NOTE ${GateName}: resolveCmd failed for $unit - accepting the syntactic unit-id.") }
        }
    } elseif (Test-Path -LiteralPath $backlogRoot -PathType Container) {
        $hits = @(Get-ChildItem -LiteralPath $backlogRoot -Filter "$unit*" -Force -ErrorAction SilentlyContinue)
        if ($hits.Count -eq 0 -and -not (Test-NamesUnit $unit $backlogRoot)) {
            $why = "no $backlogRoot/$unit* file and no heading or anchor naming it under $backlogRoot/"
        }
    } elseif (Test-Path -LiteralPath $backlogRoot -PathType Leaf) {
        if (-not (Test-NamesUnit $unit $backlogRoot)) { $why = "no heading or anchor naming it in $backlogRoot" }
    } else {
        $notes.Add("NOTE ${GateName}: no resolver and no $backlogRoot/ - accepting the syntactic unit-id $unit.")
    }
    $resolved[$unit] = $why
    return $why
}

$fails = New-Object System.Collections.Generic.List[string]
$nSpec = 0
$commits = @(git -c core.quotePath=false rev-list --no-merges --reverse "$base..HEAD" 2>$null | Where-Object { $_ })
foreach ($c in $commits) {
    $files = @(git -c core.quotePath=false diff-tree --root --no-commit-id --name-only -r --no-renames $c | Where-Object { $_ })
    $live = @($files | Where-Object { Test-LiveSpec $_ })
    if ($live.Count -eq 0) { continue }
    $nSpec++
    $short = (git rev-parse --short=12 $c).Trim()
    # MIXED: anything outside the spec home.
    $other = @($files | Where-Object { -not (Test-AnyMatch $_ $homeRes) })
    if ($other.Count -gt 0) { $fails.Add("  MIXED ${short}: also changes $($other -join ', ') - commit the spec change by itself") }
    # NO-UNIT / UNRESOLVED: one named unit-id must resolve.
    $msg = (@(git log -1 --format=%B $c) -join "`n") -replace "`r", ''
    $units = @($unitRe.Matches($msg) | ForEach-Object { $_.Value } | Sort-Object -Unique)
    if ($units.Count -eq 0) {
        $fails.Add("  NO-UNIT ${short}: the message names no unit-id - name the item and say why")
    } else {
        $ok = $false; $whys = @()
        foreach ($u in $units) {
            $w = Resolve-Unit $u
            if (-not $w) { $ok = $true; break }
            $whys += "$u ($w)"
        }
        if (-not $ok) { $fails.Add("  UNRESOLVED ${short}: $($whys -join '; ')") }
    }
    # PROVENANCE: an added shard line carrying a pin.
    $diff = @(git -c core.quotePath=false diff-tree --root -p -U0 --no-color --no-ext-diff --no-renames --src-prefix=a/ --dst-prefix=b/ $c -- @live)
    $cur = ''
    $pinned = New-Object 'System.Collections.Generic.SortedSet[string]' ([StringComparer]::Ordinal)
    foreach ($raw in $diff) {
        $line = ([string]$raw) -replace "`r$", ''
        if ($line.StartsWith('+++ ')) { $cur = $line.Substring(4) -replace '^b/', ''; continue }
        if ($line.StartsWith('+') -and $pinRe.IsMatch($line.Substring(1))) { [void]$pinned.Add($cur) }
    }
    foreach ($f in $pinned) { $fails.Add("  PROVENANCE ${short}: $f adds a provenance pin - history goes in the commit message, not the spec") }
}

# UNCOMMITTED: live spec shards modified or untracked in the working tree.
$dirty = @(@(git -c core.quotePath=false diff --name-only HEAD -- . 2>$null) + @(git -c core.quotePath=false ls-files --others --exclude-standard 2>$null)) |
    Where-Object { $_ -and (Test-LiveSpec $_) } | Sort-Object -Unique
foreach ($f in $dirty) { $fails.Add("  UNCOMMITTED $f - commit the fold by itself before the gate runs") }

foreach ($n in $notes) { Write-Output $n }
if ($fails.Count -eq 0) {
    if ($nSpec -eq 0) { Write-Output "PASS ${GateName}: no spec commit since $base." }
    else { Write-Output "PASS ${GateName}: $nSpec spec commit(s) since $base, each by itself, naming a resolving unit, no provenance in the spec." }
    exit 0
}
Write-Output "FAIL ${GateName}: $($fails.Count) problem(s) in the spec commits since $base."
foreach ($f in $fails) { Write-Output $f }
exit 1
