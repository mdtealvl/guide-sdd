#!/usr/bin/env pwsh
# link_check — every spec cross-ref/href resolves to a real anchor/shard.
#
# Generic gate. Content-only spec shards keep the parse trivial, so link_check is a
# pure set operation: collect the anchor set (declared anchors UNION clause-IDs) across
# all shards, then assert every internal cross-ref points into it. Skips http/mailto.
#
# A clause-ID is DECLARED only by its own anchor (id=, name=, {#..}, <!-- §..), or as the first
# clause-ID of an anchored / heading / list-or-bold definition line (Get-ClauseDecls, _common.ps1).
# Every other occurrence - a clause body citing another clause included - is a citation that
# must resolve to a declaration. A retired clause (tombstone at its anchor) still resolves; a live
# line citing one is WARNed. SAFETY FALLBACK: if nothing is declared, treat all clause-IDs as
# declared and print a NOTE.
#
# paths.archive (default spec/archive/**) is non-normative: its shards are not read, and an href
# into it is not checked. linkCheck.skipGlobs (optional): project-root globs for repo files that are
# not shards. A relative href whose file part, resolved against the linking shard's directory,
# matches one is not checked.
#
# Exit 0 PASS, 1 FAIL, 2 config error.
# Usage:  pwsh gates/link_check.ps1 [-Config gates/gates.config.json]

[CmdletBinding()]
param(
    [string]$Config = 'gates/gates.config.json'
)
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_common.ps1"

$cfg = Read-Config $Config 'link_check'
$clausePattern = Get-CfgValue $cfg 'clauseIdRegex' '\b[A-Z]{2,}\.\d+\b'
$specGlob = 'spec/**/*.body.md'
if ($cfg.PSObject.Properties.Name -contains 'paths' -and $cfg.paths -and ($cfg.paths.PSObject.Properties.Name -contains 'spec') -and $cfg.paths.spec) {
    $specGlob = $cfg.paths.spec
}
$clauseRe = [regex]$clausePattern
$skipRes = @()
if ($cfg.PSObject.Properties.Name -contains 'linkCheck' -and $cfg.linkCheck -and ($cfg.linkCheck.PSObject.Properties.Name -contains 'skipGlobs')) {
    $skipRes = @(@($cfg.linkCheck.skipGlobs) | Where-Object { $_ } | ForEach-Object { ConvertTo-Regex $_ })
}
$skipRes += @(Get-ArchiveRegexes $cfg)

# Resolve-Href: fp relative to the directory of shard path src (a leading / is the project root),
# with . and .. folded. A .. above the root is kept, so it matches no project glob.
function Resolve-Href([string]$src, [string]$fp) {
    $src = $src -replace '\\', '/'
    if ($fp.StartsWith('/')) { $p = $fp.Substring(1) }
    else { $p = ($src -replace '[^/]*$', '') + $fp }
    $st = New-Object System.Collections.Generic.List[string]
    foreach ($seg in $p.Split('/')) {
        if ($seg -eq '' -or $seg -eq '.') { continue }
        if ($seg -eq '..' -and $st.Count -gt 0 -and $st[$st.Count - 1] -ne '..') { $st.RemoveAt($st.Count - 1); continue }
        $st.Add($seg)
    }
    return ($st -join '/')
}

$shards = @(Remove-Archived (Expand-Globs $specGlob) $cfg)
if ($shards.Count -eq 0) {
    Write-Output "FAIL link_check: no spec shards matched $specGlob"
    exit 1
}

# Anchor declarations, stack-agnostic across Markdown + content-only HTML fragments.
$anchorPatterns = @(
    [regex]'id\s*=\s*["'']([^"'']+)["'']',
    [regex]'name\s*=\s*["'']([^"'']+)["'']',
    [regex]'\{#([^}\s]+)\}',
    [regex]'<!--\s*§\s*([^\s]+)'
)
# Cross-references: capture the href target (with optional file part + #fragment).
$hrefPatterns = @(
    [regex]'\]\(\s*([^)\s]+)\s*\)',
    [regex]'href\s*=\s*["'']([^"'']+)["'']'
)

$globalAnchors  = New-Object 'System.Collections.Generic.HashSet[string]'
$globalClauses  = New-Object 'System.Collections.Generic.HashSet[string]'
$declaredClauses = New-Object 'System.Collections.Generic.HashSet[string]'
$shardNames = New-Object 'System.Collections.Generic.HashSet[string]'
$perShard = @{}   # basename -> HashSet(anchors+clauses)
$texts = @{}

foreach ($s in $shards) {
    $t = Read-FileText $s
    $texts[$s] = $t
    $name = Split-Path -Leaf $s
    [void]$shardNames.Add($name)

    $anchors = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($pat in $anchorPatterns) {
        foreach ($m in $pat.Matches($t)) { [void]$anchors.Add($m.Groups[1].Value) }
    }
    $clauses = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($m in $clauseRe.Matches($t)) { [void]$clauses.Add($m.Value) }

    $ps = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($a in $anchors) { [void]$ps.Add($a) }
    foreach ($c in $clauses) { [void]$ps.Add($c) }
    $perShard[$name] = $ps
    foreach ($a in $anchors) { [void]$globalAnchors.Add($a) }
    foreach ($c in $clauses) { [void]$globalAnchors.Add($c); [void]$globalClauses.Add($c) }
}

# Declarations: only an ID's own anchor, or the first ID of a declaring line (Get-ClauseDecls).
$retiredClauses = New-Object 'System.Collections.Generic.HashSet[string]'
$retiredLines = New-Object 'System.Collections.Generic.HashSet[string]'
$lineDecls = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($d in (Get-ClauseDecls $shards $cfg)) {
    [void]$declaredClauses.Add($d.id)
    [void]$lineDecls.Add("$($d.file)|$($d.line)|$($d.id)")
    if ($d.st -eq 'R') { [void]$retiredClauses.Add($d.id); [void]$retiredLines.Add("$($d.file)|$($d.line)") }
}

# SAFETY FALLBACK: a project that never anchors its clauses must not false-FAIL.
if ($declaredClauses.Count -eq 0) {
    foreach ($c in $globalClauses) { [void]$declaredClauses.Add($c) }
    Write-Output "NOTE link_check: no anchored clause declarations found; treating all clause-IDs as declared."
}

# Check every href and every cited clause-ID resolves.
$broken = New-Object System.Collections.Generic.List[object]
$retiredCites = New-Object System.Collections.Generic.List[object]
$warned = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($s in $shards) {
    $t = $texts[$s]
    $src = Split-Path -Leaf $s
    foreach ($pat in $hrefPatterns) {
        foreach ($m in $pat.Matches($t)) {
            $href = $m.Groups[1].Value
            if ($href -match '^(https?://|mailto:|tel:)') { continue }
            $hashIdx = $href.IndexOf('#')
            if ($hashIdx -ge 0) {
                $filePart = $href.Substring(0, $hashIdx)
                $frag = $href.Substring($hashIdx + 1)
            } else {
                $filePart = $href
                $frag = ''
            }
            if ($filePart) {
                if ($skipRes.Count -gt 0) {
                    $resolved = Resolve-Href $s $filePart
                    if (@($skipRes | Where-Object { $_.IsMatch($resolved) }).Count -gt 0) { continue }
                }
                $target = Split-Path -Leaf $filePart
                if (-not $shardNames.Contains($target)) {
                    $broken.Add([pscustomobject]@{ src = $src; ref = $href; why = 'no such shard' })
                    continue
                }
                if ($frag -and (-not $perShard[$target].Contains($frag))) {
                    $broken.Add([pscustomobject]@{ src = $src; ref = $href; why = "shard has no anchor #$frag" })
                }
            } elseif ($frag) {
                if (-not $globalAnchors.Contains($frag)) {
                    $broken.Add([pscustomobject]@{ src = $src; ref = $href; why = "no anchor #$frag anywhere" })
                }
            }
        }
    }
    $ln = 0
    foreach ($line in ($t -split "`n")) {
        $ln++
        foreach ($m in $clauseRe.Matches($line)) {
            $cid = $m.Value
            if (-not $declaredClauses.Contains($cid)) {
                $broken.Add([pscustomobject]@{ src = $src; ref = $cid; why = 'cited clause-ID not declared (no anchored declaration found)' })
            } elseif ($retiredClauses.Contains($cid) -and -not $lineDecls.Contains("$s|$ln|$cid") -and -not $retiredLines.Contains("$s|$ln") -and $warned.Add("$src|$cid")) {
                $retiredCites.Add([pscustomobject]@{ src = $src; cid = $cid })
            }
        }
    }
}

foreach ($w in $retiredCites) {
    Write-Output "WARN link_check: $($w.src) cites retired clause $($w.cid) - point it at the replacement or drop the reference."
}

if ($broken.Count -eq 0) {
    Write-Output "PASS link_check: $($shards.Count) shard(s), all cross-refs resolve."
    exit 0
}

Write-Output "FAIL link_check: $($broken.Count) unresolved reference(s):"
foreach ($b in $broken) {
    Write-Output "  $($b.src): '$($b.ref)' - $($b.why)"
}
exit 1
