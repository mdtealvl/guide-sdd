#!/usr/bin/env pwsh
# amend_check - an amended clause needs a test (or a planned scenario) changed in the same unit.
#
# Coverage is per clause-ID. A unit that changes what an existing clause says keeps the ID, so the
# test that proved the old text still satisfies coverage_check. This gate reads the amendment from
# the diff instead of asking for a second ID:
#
#   amended  = a clause declared live at the branch point AND live now, whose text differs.
#              Text = the clause's block: its declaring line up to the next declaration or heading,
#              whitespace collapsed (a reflow is not an amendment), over every live spec shard
#              outside paths.archive. So the WORKING FORM of an amendment is to redeclare the
#              clause under its own ID in the working shard, with the full new text; the fold then
#              replaces the canonical block and the clause is still "amended" until the unit merges.
#   proven   = a file that carries the clause's tag (<testClauseTag><id>) was added or changed since
#              the branch point: a test file (default), or a Stage-4 plan shard (-Plan).
#   excused  = a commit since the branch point holds a line "Wording-only: <id> [<id> ...]"
#              (the spec commit's message: the record that the edit changes no behaviour).
#
# An amended clause neither proven nor excused is listed as AMENDED. amendCheck.mode: warn (default;
# the list prints, exit 0) | strict (exit 1) | off.
#
# Branch point = -From <sha>, else merge-base(baseRef, HEAD) (origin/<baseRef> if the local branch
# is missing). HEAD on baseRef itself has no branch point: only uncommitted work is judged, and the
# gate says so; pass -From for a unit committed straight to the base branch. No branch point
# resolvable: warn skips, strict is exit 2. The granularity is the file: any change to a file
# carrying the tag counts, so red_check (the changed tests are red on the frozen tree) is the proof
# that the change is real.
#
# Exit 0 PASS, 1 FAIL, 2 config/usage error.
# Usage:  pwsh gates/amend_check.ps1 [-Config gates/gates.config.json] [-Plan] [-PlanGlob <glob>]
#            [-From <sha>]

[CmdletBinding()]
param(
    [string]$Config = 'gates/gates.config.json',
    [switch]$Plan,
    [string]$PlanGlob = '',
    [string]$From = ''
)
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_common.ps1"

$GateName = 'amend_check'
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Write-Output "FAIL ${GateName}: need git"; exit 2 }
if (-not (Test-Path -LiteralPath $Config)) { Write-Output "FAIL ${GateName}: cannot read config ${Config}: no such file"; exit 2 }
$Config = (Resolve-Path -LiteralPath $Config).Path
$cfg = Read-Config $Config $GateName
$ac = Get-CfgValue $cfg 'amendCheck' $null
$mode = Get-CfgValue $ac 'mode' 'warn'
if ($mode -eq 'off') { Write-Output "PASS ${GateName}: mode off."; exit 0 }
if ($mode -ne 'warn' -and $mode -ne 'strict') { Write-Output "FAIL ${GateName}: amendCheck.mode must be warn, strict or off (got '$mode')"; exit 2 }

$top = (& git -C $PSScriptRoot rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $top) { Write-Output "FAIL ${GateName}: not inside a git work tree"; exit 2 }
Set-Location -LiteralPath $top

$what = if ($Plan) { 'test plan' } else { 'tests' }

# --- the branch point
$baseRef = Get-CfgValue $cfg 'baseRef' 'main'
$auto = $false
if (-not $From) {
    $auto = $true
    $From = (& git merge-base $baseRef HEAD 2>$null)
    if ($LASTEXITCODE -ne 0 -or -not $From) { $From = (& git merge-base "origin/$baseRef" HEAD 2>$null) }
    if ($LASTEXITCODE -ne 0 -or -not $From) {
        if ($mode -eq 'warn') { Write-Output "PASS ${GateName}: no branch point resolvable (baseRef '$baseRef') - skipped"; exit 0 }
        Write-Output "FAIL ${GateName}: no merge-base of baseRef '$baseRef' and HEAD - fetch the base branch or pass --from <sha>."; exit 2
    }
}
$From = (& git rev-parse --verify --quiet "$From^{commit}" 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $From) { Write-Output "FAIL ${GateName}: --from does not resolve to a commit."; exit 2 }
$From = "$From".Trim()
$f7 = $From.Substring(0, [Math]::Min(7, $From.Length))
# HEAD on the base branch has no branch point: only uncommitted work is in the diff.
$onBase = ''
if ($auto -and $From -eq ("$(& git rev-parse HEAD)".Trim())) {
    $onBase = " (HEAD is on ${baseRef}: only uncommitted work is judged; pass --from <sha> for a unit committed there)"
}

$clausePattern = [string](Get-CfgValue $cfg 'clauseIdRegex' '\b[A-Z]{2,}\.\d+\b')
$clauseRe = [regex]$clausePattern
$tagPrefix = [string](Get-CfgValue $cfg 'testClauseTag' '@clause:')
$paths = Get-CfgValue $cfg 'paths' $null
$specGlob = [string](Get-CfgValue $paths 'spec' 'spec/**/*.body.md')

# git prints paths and file content as UTF-8; read them as such whatever the console code page.
$prevEnc = [Console]::OutputEncoding
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('amend_check-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $tmp | Out-Null
try {
    # --- what changed since the branch point (working tree, incl. untracked)
    $changed = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($l in @(& git -c core.quotepath=off diff --name-only --no-renames $From -- 2>$null)) { $p = "$l".Trim(); if ($p) { [void]$changed.Add($p) } }
    foreach ($l in @(& git -c core.quotepath=off ls-files --others --exclude-standard 2>$null)) { $p = "$l".Trim(); if ($p) { [void]$changed.Add($p) } }
    $specRe = ConvertTo-Regex $specGlob
    $chSpec = @(Remove-Archived @($changed | Where-Object { $specRe.IsMatch($_) } | Sort-Object) $cfg)
    if ($chSpec.Count -eq 0) {
        Write-Output "PASS ${GateName} ($what): no spec shard changed since $f7$onBase."
        exit 0
    }
    $chSpecSet = [System.Collections.Generic.HashSet[string]]::new([string[]]$chSpec)

    # Get-ClauseBlocks - one object per declared clause: st (D|R), id, file, text.
    # A block runs from a declaring line (Get-ClauseDecls) to the next declaring line or heading.
    function Get-ClauseBlocks([string[]]$Files) {
        $out = New-Object System.Collections.Generic.List[object]
        if (-not $Files -or $Files.Count -eq 0) { return $out }
        $ids = @{}; $sts = @{}
        foreach ($d in @(Get-ClauseDecls $Files $cfg)) {
            $k = "$($d.file)`t$($d.line)"
            if ($ids.ContainsKey($k)) { $ids[$k] = $ids[$k] + "`t" + $d.id } else { $ids[$k] = $d.id }
            $sts[$k] = $d.st
        }
        $headRe = [regex]'^[ \t]*#+[ \t]|<[hH][1-6][ \t>]'
        foreach ($f in $Files) {
            $cur = ''; $cst = ''; $txt = New-Object System.Collections.Generic.List[string]
            $ln = 0
            foreach ($raw in (Read-FileLines $f)) {
                $ln++
                $line = $raw -replace "`r$", ''
                $k = "$f`t$ln"
                if ($ids.ContainsKey($k)) {
                    # a wrapped clause can declare itself twice (the leading id, then its anchor): one block
                    if ($ids[$k] -cne $cur) {
                        if ($cur) { foreach ($id in ($cur -split "`t")) { $out.Add([pscustomobject]@{ st = $cst; id = $id; file = $f; text = ($txt -join ' ') }) } }
                        $cur = $ids[$k]; $cst = $sts[$k]; $txt = New-Object System.Collections.Generic.List[string]
                    }
                } elseif ($headRe.IsMatch($line)) {
                    if ($cur) { foreach ($id in ($cur -split "`t")) { $out.Add([pscustomobject]@{ st = $cst; id = $id; file = $f; text = ($txt -join ' ') }) } }
                    $cur = ''; $txt = New-Object System.Collections.Generic.List[string]
                    continue
                }
                if (-not $cur) { continue }
                $norm = ($line -replace '[ \t]+', ' ').Trim(' ')
                if ($norm) { $txt.Add($norm) }
            }
            if ($cur) { foreach ($id in ($cur -split "`t")) { $out.Add([pscustomobject]@{ st = $cst; id = $id; file = $f; text = ($txt -join ' ') }) } }
        }
        return $out
    }

    # --- now: every live spec shard in the tree
    $nowFiles = @(Remove-Archived (Expand-Globs $specGlob) $cfg)
    $now = @(Get-ClauseBlocks $nowFiles)
    if ($now.Count -eq 0) {
        Write-Output "PASS ${GateName} ($what): no clause declarations found (anchor, heading or definition line) - nothing to compare."
        exit 0
    }

    # --- then: the unchanged shards as they are, plus the changed shards as they were at the branch point
    $then = New-Object System.Collections.Generic.List[object]
    foreach ($b in $now) { if (-not $chSpecSet.Contains(($b.file -replace '\\', '/'))) { $then.Add($b) } }
    $wasFiles = New-Object System.Collections.Generic.List[string]
    $n = 0
    foreach ($f in $chSpec) {
        & git cat-file -e "${From}:$f" 2>$null
        if ($LASTEXITCODE -ne 0) { continue }
        $lines = @(& git show "${From}:$f" 2>$null)
        if ($LASTEXITCODE -ne 0) { continue }
        $n++
        $w = Join-Path $tmp "was$n.txt"
        Write-LfFile $w @($lines | ForEach-Object { "$_" })
        $wasFiles.Add($w)
    }
    foreach ($b in @(Get-ClauseBlocks @($wasFiles))) { $then.Add($b) }

    # --- amended: live then and now, and the set of block texts differs
    $setF = @{}; $setN = @{}
    $retN = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($b in $then) {
        if ($b.st -ne 'D') { continue }
        if (-not $setF.ContainsKey($b.id)) { $setF[$b.id] = New-Object 'System.Collections.Generic.HashSet[string]' }
        [void]$setF[$b.id].Add($b.text)
    }
    $declIn = @{}
    foreach ($b in $now) {
        if ($b.st -eq 'R') { [void]$retN.Add($b.id); continue }
        if (-not $setN.ContainsKey($b.id)) { $setN[$b.id] = New-Object 'System.Collections.Generic.HashSet[string]'; $declIn[$b.id] = New-Object 'System.Collections.Generic.SortedSet[string]' ([StringComparer]::Ordinal) }
        [void]$setN[$b.id].Add($b.text)
        [void]$declIn[$b.id].Add(($b.file -replace '\\', '/'))
    }
    $amended = New-Object 'System.Collections.Generic.SortedSet[string]' ([StringComparer]::Ordinal)
    foreach ($id in $setN.Keys) {
        if ($retN.Contains($id) -or -not $setF.ContainsKey($id)) { continue }
        if (-not $setN[$id].SetEquals($setF[$id])) { [void]$amended.Add($id) }
    }
    if ($amended.Count -eq 0) {
        Write-Output "PASS ${GateName} ($what): no clause amended since $f7."
        exit 0
    }

    # --- excused: "Wording-only: <ids>" in a commit message since the branch point
    $wording = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($l in @(& git log --format=%B "$From..HEAD" 2>$null)) {
        if ("$l" -match '^\s*wording-only:') { foreach ($m in $clauseRe.Matches("$l")) { [void]$wording.Add($m.Value) } }
    }

    # --- proven: a changed file among the tag files carries the clause tag
    if ($Plan) {
        if (-not $PlanGlob) { $PlanGlob = [string](Get-CfgValue $paths 'plan' '') }
        if (-not $PlanGlob) {
            $last = $specGlob.Substring($specGlob.LastIndexOf('/') + 1)
            if ($last.Length -gt 1 -and $last.StartsWith('*') -and -not $last.StartsWith('**')) {
                $PlanGlob = $specGlob.Substring(0, $specGlob.Length - $last.Length) + '*plan' + $last
            } else {
                $PlanGlob = 'spec/**/*plan*.body.md'
            }
        }
        $tagFiles = @(Expand-Globs $PlanGlob)
    } else {
        $testGlobs = @(Get-CfgList $cfg 'testGlobs')
        if ($testGlobs.Count -eq 0) { $testGlobs = @([string](Get-CfgValue $paths 'tests' 'tests/**')) }
        $tagFiles = @(Expand-Globs $testGlobs)
        $exclGlobs = @('**/*.md', '**/*.txt')
        if ($cfg.PSObject.Properties.Name -contains 'testTagExcludeGlobs' -and $null -ne $cfg.testTagExcludeGlobs) { $exclGlobs = @($cfg.testTagExcludeGlobs) }
        $exclRes = @()
        foreach ($g in $exclGlobs) { if ($g) { $exclRes += , (ConvertTo-Regex $g) } }
        if ($exclRes.Count -gt 0) {
            $tagFiles = @($tagFiles | Where-Object { $p = $_; -not ($exclRes | Where-Object { $_.IsMatch($p) } | Select-Object -First 1) })
        }
    }
    $tagRe = [regex]([regex]::Escape($tagPrefix) + '\s*(' + $clausePattern + ')')
    $proven = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($p in $tagFiles) {
        if (-not $changed.Contains(($p -replace '\\', '/'))) { continue }
        foreach ($m in $tagRe.Matches((Read-FileText $p))) { [void]$proven.Add($m.Groups[1].Value) }
    }

    $need = @($amended | Where-Object { -not $wording.Contains($_) -and -not $proven.Contains($_) })
    $nWord = @($amended | Where-Object { $wording.Contains($_) }).Count
    $wordNote = if ($nWord -gt 0) { "; $nWord wording-only" } else { '' }

    if ($need.Count -eq 0) {
        Write-Output "PASS ${GateName} ($what): $($amended.Count) amended clause(s) since $f7, none unproven$wordNote."
        exit 0
    }

    $headWord = if ($mode -eq 'strict') { 'FAIL' } else { 'WARN' }
    Write-Output "$headWord ${GateName} ($what): $($need.Count) of $($amended.Count) amended clause(s) since $f7 have no changed file tagging them$wordNote - change the test for the new text, or record 'Wording-only: <ids>' in the spec commit message."
    foreach ($cid in $need) {
        $where = ($declIn[$cid]) -join ', '
        Write-Output "  AMENDED $cid  (declared in $where; no changed file carries $tagPrefix$cid)"
    }
    if ($mode -eq 'strict') { exit 1 }
    Write-Output "PASS ${GateName} ($what): mode warn - $($need.Count) amended clause(s) unproven (amendCheck.mode strict fails)."
    exit 0
} finally {
    [Console]::OutputEncoding = $prevEnc
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
