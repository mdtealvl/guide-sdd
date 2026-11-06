#!/usr/bin/env pwsh
# _common.ps1 — shared helpers for the PowerShell gate scripts.
# Dot-sourced by each gate (. "$PSScriptRoot/_common.ps1"). No external deps.
# Goal: reproduce Python's glob.glob(recursive=True), json config reads, and file
# reads so the .ps1 gates match the old .py gates exactly.

$ErrorActionPreference = 'Stop'

function Read-Config {
    param([string]$Path, [string]$GateName)
    try {
        $raw = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
        return ($raw | ConvertFrom-Json)
    } catch {
        Write-Output "FAIL ${GateName}: cannot read config ${Path}: $($_.Exception.Message)"
        exit 2
    }
}

function Get-CfgValue {
    # Safe property read with default; works on PSCustomObject from ConvertFrom-Json.
    param($Obj, [string]$Name, $Default = $null)
    if ($null -eq $Obj) { return $Default }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $Default }
    $v = $prop.Value
    if ($null -eq $v) { return $Default }
    return $v
}

function Resolve-FsPath {
    # .NET file APIs resolve a relative path against the PROCESS directory, which Set-Location does
    # not change; resolve against the PowerShell location instead (GitHub issue #1).
    param([string]$Path)
    return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
}

function Read-FileText {
    param([string]$Path)
    try {
        return [System.IO.File]::ReadAllText((Resolve-FsPath $Path))
    } catch {
        return ''
    }
}

function Read-FileLines {
    param([string]$Path)
    try {
        # Keep array semantics; splits on \n, strips a trailing \r so regexes that
        # don't expect CR behave like Python's universal-newline readlines().
        $t = [System.IO.File]::ReadAllText((Resolve-FsPath $Path))
        return ($t -split "`n") | ForEach-Object { $_ -replace "`r$", '' }
    } catch {
        return @()
    }
}

function ConvertTo-Regex {
    # Translate one glob (with ** / * / ? / character classes) into a .NET regex
    # anchored to the whole path, matching Python's fnmatch + recursive glob.
    # Paths are normalised to forward slashes before matching.
    param([string]$Glob)
    $g = $Glob -replace '\\', '/'
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('^')
    $i = 0
    $n = $g.Length
    while ($i -lt $n) {
        $c = $g[$i]
        if ($c -eq '*') {
            if ($i + 1 -lt $n -and $g[$i + 1] -eq '*') {
                # '**' — match any chars including '/'
                # consume a trailing '/' after ** so 'a/**/b' also matches 'a/b'
                if ($i + 2 -lt $n -and $g[$i + 2] -eq '/') {
                    [void]$sb.Append('(?:.*/)?')
                    $i += 3
                } else {
                    [void]$sb.Append('.*')
                    $i += 2
                }
            } else {
                # single '*' — match any chars except '/'
                [void]$sb.Append('[^/]*')
                $i += 1
            }
        } elseif ($c -eq '?') {
            [void]$sb.Append('[^/]')
            $i += 1
        } elseif ($c -eq '[') {
            # character class — copy until matching ']'
            $j = $i + 1
            if ($j -lt $n -and ($g[$j] -eq '!' -or $g[$j] -eq '^')) { $j++ }
            if ($j -lt $n -and $g[$j] -eq ']') { $j++ }
            while ($j -lt $n -and $g[$j] -ne ']') { $j++ }
            if ($j -ge $n) {
                # no closing bracket — treat '[' literally
                [void]$sb.Append('\[')
                $i += 1
            } else {
                $cls = $g.Substring($i + 1, $j - $i - 1)
                if ($cls.StartsWith('!')) { $cls = '^' + $cls.Substring(1) }
                [void]$sb.Append('[' + $cls + ']')
                $i = $j + 1
            }
        } else {
            [void]$sb.Append([regex]::Escape([string]$c))
            $i += 1
        }
    }
    [void]$sb.Append('$')
    return [regex]::new($sb.ToString())
}

function ConvertTo-FnmatchRegex {
    # Translate a glob into a regex with Python fnmatch semantics: '*' and '?' DO
    # match '/', and there is NO '**' special form (it is just two '*'). Used by
    # test_edit_ban, which matched changed paths with Python's fnmatch.fnmatch.
    param([string]$Glob)
    $g = $Glob -replace '\\', '/'
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('^')
    $i = 0
    $n = $g.Length
    while ($i -lt $n) {
        $c = $g[$i]
        if ($c -eq '*') {
            [void]$sb.Append('.*'); $i += 1
        } elseif ($c -eq '?') {
            [void]$sb.Append('.'); $i += 1
        } elseif ($c -eq '[') {
            $j = $i + 1
            if ($j -lt $n -and ($g[$j] -eq '!' -or $g[$j] -eq '^')) { $j++ }
            if ($j -lt $n -and $g[$j] -eq ']') { $j++ }
            while ($j -lt $n -and $g[$j] -ne ']') { $j++ }
            if ($j -ge $n) {
                [void]$sb.Append('\['); $i += 1
            } else {
                $cls = $g.Substring($i + 1, $j - $i - 1)
                if ($cls.StartsWith('!')) { $cls = '^' + $cls.Substring(1) }
                [void]$sb.Append('[' + $cls + ']')
                $i = $j + 1
            }
        } else {
            [void]$sb.Append([regex]::Escape([string]$c)); $i += 1
        }
    }
    [void]$sb.Append('$')
    return [regex]::new($sb.ToString(), [System.Text.RegularExpressions.RegexOptions]::Singleline)
}

function Expand-Globs {
    # Accept a single glob string or a list; return matching FILES (recursive),
    # relative to the current directory, forward-slashed, sorted, deduped.
    # Mirrors Python glob.glob(recursive=True) filtered to isfile.
    param($Globs)
    if ($null -eq $Globs) { return @() }
    if ($Globs -is [string]) { $Globs = @($Globs) }

    $root = (Get-Location).Path
    $rootNorm = ($root -replace '\\', '/').TrimEnd('/')

    # Enumerate every file once, store as path relative to root with forward slashes.
    $allFiles = New-Object System.Collections.Generic.List[string]
    Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $full = ($_.FullName -replace '\\', '/')
        if ($full.StartsWith($rootNorm + '/')) {
            $allFiles.Add($full.Substring($rootNorm.Length + 1))
        }
    }

    $result = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($glob in $Globs) {
        if ([string]::IsNullOrEmpty($glob)) { continue }
        $gnorm = ($glob -replace '\\', '/')
        $re = ConvertTo-Regex $gnorm
        foreach ($rel in $allFiles) {
            if ($re.IsMatch($rel)) { [void]$result.Add($rel) }
        }
    }
    return @($result | Sort-Object)
}

function Test-WindowsHost {
    # Windows PowerShell 5.1 has no $IsWindows; $env:OS is set on every Windows host.
    return ($env:OS -eq 'Windows_NT')
}

function Invoke-ShellCapture {
    # Run a configured command the way the sh twin's `sh -c` does (cmd /c on Windows) and return
    # @{ rc; out }: stdout + stderr merged, CRs dropped, trailing newlines trimmed as `$(...)` does.
    # cmd.exe is named literally, never launched via $env:ComSpec: AV heuristics read an interpreter
    # resolved from an env var as obfuscation (Bitdefender quarantined this file for it, #22).
    param([string]$Cmd)
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        # stdin is an empty pipe, as the sh twin's </dev/null: a command that reads stdin gets EOF.
        if (Test-WindowsHost) { $lines = @() | cmd.exe /c $Cmd 2>&1 } else { $lines = @() | sh -c $Cmd 2>&1 }
        $rc = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    $text = ((@($lines) | ForEach-Object { "$_" }) -join "`n") -replace "`r", ''
    return @{ rc = $rc; out = $text.TrimEnd("`n") }
}

function Get-TailLines {
    # The last $N non-empty lines of $Text (the sh twin: sed '/^$/d' | tail -n N).
    param([string]$Text, [int]$N)
    $l = @($Text.Split([char]10) | Where-Object { $_ -ne '' })
    if ($l.Count -le $N) { return $l }
    return $l[($l.Count - $N)..($l.Count - 1)]
}

function Test-PortableRegex {
    # A configured regex both twins read alike (the sh twin's check_regex), else a FAIL line + $false:
    # no inline flags (?...) or lazy quantifiers, and it must compile.
    param([string]$Gate, [string]$Key, [string]$Re)
    if ($Re -match '\(\?|\*\?|\+\?|\}\?|\?\?') {
        [Console]::Out.WriteLine("FAIL ${Gate}: $Key uses (?...) or a lazy quantifier - outside the portable regex subset (gates/README.md)")
        return $false
    }
    try { [void][regex]$Re } catch { [Console]::Out.WriteLine("FAIL ${Gate}: $Key is not a valid regex"); return $false }
    return $true
}

function Test-OneLine {
    # A configured command must be one line: cmd /c runs only the first line, sh -c runs them all.
    param([string]$Gate, [string]$Key, [string]$Cmd)
    if ($Cmd -match "[`r`n]") { [Console]::Out.WriteLine("FAIL ${Gate}: $Key must be one line (cmd /c on Windows runs only the first)"); return $false }
    return $true
}

function Get-RawText {
    # A config value as the sh twin's read_raw prints it: null/absent -> $Default; booleans as jq
    # spells them (false/true); numbers in invariant culture.
    param($Obj, [string]$Name, [string]$Default)
    if ($null -eq $Obj) { return $Default }
    $p = $Obj.PSObject.Properties[$Name]
    if ($null -eq $p -or $null -eq $p.Value -or "$($p.Value)" -eq '') { return $Default }
    $v = $p.Value
    if ($v -is [bool]) { return $(if ($v) { 'true' } else { 'false' }) }
    if ($v -is [array] -or $v -is [System.Management.Automation.PSCustomObject]) { return ($v | ConvertTo-Json -Compress) }
    return [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0}', $v)
}

function Get-CfgList {
    # A config value that is a string or an array, as a string array (blanks skipped); the sh twin's cfg_list.
    param($Obj, [string]$Name)
    $v = Get-CfgValue $Obj $Name $null
    if ($null -eq $v) { return @() }
    return @(@($v) | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
}

function Get-GlobSpecs {
    # Globs as git pathspecs (:(glob) magic: ** spans directories, * does not); the sh twin's glob_specs.
    param([string[]]$Globs, [switch]$Exclude)
    $mag = if ($Exclude) { ':(exclude,glob)' } else { ':(glob)' }
    return @($Globs | Where-Object { $_ -and -not $_.Contains("'") } | ForEach-Object { $mag + ($_ -replace '\\', '/') })
}

function Get-FileStem {
    # The file name without its last extension; the sh twin's file_stem.
    param([string]$Path)
    $b = ($Path -replace '\\', '/')
    $b = $b.Substring($b.LastIndexOf('/') + 1)
    $i = $b.LastIndexOf('.')
    if ($i -gt 0) { $b = $b.Substring(0, $i) }
    return $b
}

function Get-FrozenSha {
    param([string]$GateDir)
    $p = Join-Path $GateDir '.frozen'
    if (-not (Test-Path -LiteralPath $p)) { return '' }
    $line = (Get-Content -LiteralPath $p | Where-Object { $_ -match '^sha=([0-9a-fA-F]+)' } | Select-Object -First 1)
    if ($line) { return [regex]::Match($line, '^sha=([0-9a-fA-F]+)').Groups[1].Value }
    return ''
}

function Write-LfFile {
    # UTF-8 without BOM, LF endings: what `git grep -f` reads.
    param([string]$Path, [string[]]$Lines)
    $t = if ($Lines.Count -gt 0) { ($Lines -join "`n") + "`n" } else { '' }
    [System.IO.File]::WriteAllText($Path, $t, [System.Text.UTF8Encoding]::new($false))
}

function Get-ArchiveRegexes {
    # paths.archive (default spec/archive/**) as regexes over a forward-slashed path; the sh twin's
    # archive_alt. Archived working specs are non-normative (constitution 8): no clause, structure or
    # prose gate reads them, and a clause there is neither declared nor required.
    param($Cfg)
    $paths = Get-CfgValue $Cfg 'paths' $null
    $globs = @(Get-CfgList $paths 'archive')
    if ($globs.Count -eq 0) { $globs = @('spec/archive/**') }
    return @($globs | ForEach-Object { ConvertTo-Regex ($_ -replace '\\', '/') })
}

function Remove-Archived {
    # A path list minus the archived paths; the sh twin's drop_archived.
    param([string[]]$Paths, $Cfg)
    $res = @(Get-ArchiveRegexes $Cfg)
    return @($Paths | Where-Object { $p = ($_ -replace '\\', '/'); $_ -and -not ($res | Where-Object { $_.IsMatch($p) } | Select-Object -First 1) })
}

function Get-ClauseRetiredPattern {
    # clauseRetiredRegex: a lifecycle tombstone that retires the clause declared on its line. Default
    # [SUPERSEDED|MOVED|REMOVED <date> (lifecycle-states.md); DEPRECATED still needs a test.
    param($Cfg)
    return [string](Get-CfgValue $Cfg 'clauseRetiredRegex' '\[(SUPERSEDED|MOVED|REMOVED) [0-9]{4}-[0-9]{2}-[0-9]{2}')
}

function Get-ClauseDecls {
    # The clause DECLARATIONS in spec shards; the sh twin's clause_decls. One object per declaration:
    # st = D (live) | R (retired: its declaring line carries a tombstone), id, file, line.
    # A line declares the clause-IDs its own anchors name (id= / name= / {#..} / <!-- §..). Failing
    # that, an anchored or heading line, or a definition line (a list / numbered / bold item led by
    # the id), declares its FIRST clause-ID. Every other clause-ID is a citation (a table row too:
    # anchor a table clause).
    param([string[]]$Files, $Cfg)
    $pattern = [string](Get-CfgValue $Cfg 'clauseIdRegex' '\b[A-Z]{2,}\.\d+\b')
    $clauseRe = [regex]$pattern
    $fullRe = [regex]('^(?:' + $pattern + ')$')
    $retired = Get-ClauseRetiredPattern $Cfg
    $retiredRe = if ($retired) { [regex]$retired } else { $null }
    $anchorRes = @([regex]'(?:id|name)[ \t]*=[ \t]*(?:"([^"]*)"|''([^'']*)'')', [regex]'\{#([^}\s]+)\}', [regex]'<!--[ \t]*§[ \t]*([^ \t]+)')
    $declLineRe = [regex]'(?:id|name)[ \t]*=[ \t]*(?:"[^"]*"|''[^'']*'')|\{#[^}\s]+\}|<!--[ \t]*§|^[ \t]*#+[ \t]|<[hH][1-6][ \t>]'
    $leadRe = [regex]'^[ \t]*(?:#+[ \t]+|[-*+][ \t]+|[0-9]+[.)][ \t]+)?[*_]*'
    $out = New-Object System.Collections.Generic.List[object]
    foreach ($f in $Files) {
        $ln = 0
        foreach ($line in (Read-FileLines $f)) {
            $ln++
            $line = $line -replace "`r$", ''
            $ids = New-Object System.Collections.Generic.List[string]
            foreach ($re in $anchorRes) {
                foreach ($m in $re.Matches($line)) {
                    $v = if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }
                    if ($v -and $fullRe.IsMatch($v) -and -not $ids.Contains($v)) { $ids.Add($v) }
                }
            }
            if ($ids.Count -eq 0) {
                $first = $clauseRe.Match($line)
                if ($first.Success -and ($declLineRe.IsMatch($line) -or $first.Index -eq $leadRe.Match($line).Length)) { $ids.Add($first.Value) }
            }
            if ($ids.Count -eq 0) { continue }
            $st = if ($retiredRe -and $retiredRe.IsMatch($line)) { 'R' } else { 'D' }
            foreach ($id in $ids) { $out.Add([pscustomobject]@{ st = $st; id = $id; file = $f; line = $ln }) }
        }
    }
    return $out
}
