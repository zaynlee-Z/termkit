# TermKit PowerShell initialization (~/.config/termkit/init.ps1)
# Pure ASCII for full Windows PowerShell 5.1 & PowerShell 7 compatibility.
# Zero network calls, zero login banners, pure-.NET fast path + single bundled init cache.

if ($Host.Name -eq 'Windows PowerShell ISE Host') { return }

$_tkCfgHome = [IO.Path]::Combine($HOME, ".config")
$_tkCacheDir = if ($env:LOCALAPPDATA) { [IO.Path]::Combine($env:LOCALAPPDATA, "termkit\cache") } else { [IO.Path]::Combine($HOME, ".cache\termkit\init") }

function _TermKit-ReadFirstLine([string]$Path) {
    if (-not [IO.File]::Exists($Path)) { return $null }
    $sr = [IO.StreamReader]::new($Path)
    try { return $sr.ReadLine() } finally { $sr.Dispose() }
}

function _TermKit-FileStamp([string]$Path) {
    if (-not $Path -or -not [IO.File]::Exists($Path)) { return "0" }
    try {
        $fi = [IO.FileInfo]::new($Path)
        return "$($fi.LastWriteTimeUtc.Ticks):$($fi.Length)"
    }
    catch { return "0" }
}

function _TermKit-FindWtSettings {
    $cands = New-Object System.Collections.Generic.List[string]
    if ($env:USERPROFILE) { $cands.Add([IO.Path]::Combine($env:USERPROFILE, "scoop\persist\windows-terminal\settings\settings.json")) }
    if ($env:SCOOP) { $cands.Add([IO.Path]::Combine($env:SCOOP, "persist\windows-terminal\settings\settings.json")) }
    if ($env:SCOOP_GLOBAL) { $cands.Add([IO.Path]::Combine($env:SCOOP_GLOBAL, "persist\windows-terminal\settings\settings.json")) }
    if ($env:LOCALAPPDATA) {
        $cands.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"))
        $cands.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"))
        $cands.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Packages\Microsoft.WindowsTerminalCanary_8wekyb3d8bbwe\LocalState\settings.json"))
        $cands.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Microsoft\Windows Terminal\settings.json"))
    }
    foreach ($c in $cands) {
        if ($c -and [IO.File]::Exists($c)) { return $c }
    }
    return $null
}

# 0. Auto font & icon routing (cached pure-.NET check; falls back to ASCII if no Nerd Font)
function _TermKit-DetectFontMode {
    param([switch]$NoCache)
    if ($env:TERMKIT_PLAIN -eq "1") { return "plain" }
    if ($env:TERM_PROGRAM -in @("ghostty", "WezTerm")) { return "nf3" }
    if ($env:TERM_PROGRAM -eq "Termius") { return "nf2" }

    $stateFile = [IO.Path]::Combine($script:_tkCfgHome, "termkit\font.state")
    $manifestFile = [IO.Path]::Combine($script:_tkCfgHome, "termkit\font-manifest.txt")
    $wtCfg = if ($env:WT_SESSION) { _TermKit-FindWtSettings } else { $null }
    $sig = "v1|$(if ($env:WT_SESSION) {'1'} else {'0'})|$(_TermKit-FileStamp $wtCfg)|$(_TermKit-FileStamp $stateFile)"
    $cacheFile = [IO.Path]::Combine($script:_tkCacheDir, "font-detect.txt")

    if (-not $NoCache -and [IO.File]::Exists($cacheFile)) {
        try {
            $lines = [IO.File]::ReadAllLines($cacheFile)
            if ($lines.Count -ge 2 -and $lines[0] -eq $sig -and $lines[1]) {
                return $lines[1]
            }
        }
        catch {}
    }

    $result = "nf2"
    $savedMode = ""
    if ([IO.File]::Exists($stateFile) -and [IO.File]::Exists($manifestFile)) {
        $tmpSaved = ([IO.File]::ReadAllText($stateFile)).Trim()
        $firstLine = _TermKit-ReadFirstLine $manifestFile
        if ($tmpSaved -in @("nf3", "nf2") -and $firstLine) {
            $fp = ($firstLine.Split("|"))[0]
            if ($fp -and [IO.File]::Exists($fp)) { $savedMode = $tmpSaved }
        }
    }

    $wtMissingNf = $false
    if ($wtCfg) {
        try {
            $wtText = [IO.File]::ReadAllText($wtCfg)
            if ($wtText -notmatch '(?i)"face"\s*:\s*"[^"]*(nerd|\bnf\b|\bnfm\b|\bnfp\b|nerdfont|caskaydia)') {
                $wtMissingNf = $true
            }
        }
        catch {}
    }

    if ($wtMissingNf) {
        $result = "auto-plain"
    }
    elseif ($savedMode) {
        $result = $savedMode
    }
    else {
        # Pure .NET registry scan (avoids slow PowerShell Registry provider Get-ItemProperty)
        $hasNf = $false
        $nfRe = '(?i)(nerd|\bnf\b|\bnfm\b|\bnfp\b|nerdfont|caskaydia)'
        $roots = @(
            @([Microsoft.Win32.Registry]::CurrentUser, "Software\Microsoft\Windows NT\CurrentVersion\Fonts"),
            @([Microsoft.Win32.Registry]::LocalMachine, "SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts")
        )
        foreach ($pair in $roots) {
            try {
                $key = $pair[0].OpenSubKey($pair[1])
                if (-not $key) { continue }
                try {
                    foreach ($vn in $key.GetValueNames()) {
                        if ($vn -match $nfRe) { $hasNf = $true; break }
                        $val = [string]$key.GetValue($vn, "")
                        if ($val -match $nfRe) { $hasNf = $true; break }
                    }
                }
                finally { $key.Dispose() }
            }
            catch {}
            if ($hasNf) { break }
        }
        if (-not $hasNf) { $result = "auto-plain" }
    }

    try {
        [void][IO.Directory]::CreateDirectory($script:_tkCacheDir)
        [IO.File]::WriteAllText($cacheFile, "$sig`r`n$result`r`n", [Text.UTF8Encoding]::new($false))
    }
    catch {}
    return $result
}

$_tkFontMode = _TermKit-DetectFontMode
$env:STARSHIP_CONFIG = [IO.Path]::Combine($_tkCfgHome, "starship.toml")
if ($_tkFontMode -in @("plain", "auto-plain")) {
    if ($_tkFontMode -eq "auto-plain") { $env:TERMKIT_AUTO_PLAIN = "1" } else { Remove-Item Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue }
    Remove-Item Env:EZA_ICONS_AUTO -ErrorAction SilentlyContinue
    $_tkPlainCfg = [IO.Path]::Combine($_tkCfgHome, "starship.plain.toml")
    if ([IO.File]::Exists($_tkPlainCfg)) { $env:STARSHIP_CONFIG = $_tkPlainCfg }
    Remove-Variable _tkPlainCfg -ErrorAction SilentlyContinue
}
elseif ($_tkFontMode -eq "nf3") {
    Remove-Item Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue
}
else {
    Remove-Item Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue
    if (-not $env:EZA_CONFIG_DIR) {
        $_tkUserEza = [IO.Path]::Combine($_tkCfgHome, "eza\theme.yml")
        $_tkEzaDir = [IO.Path]::Combine($_tkCfgHome, "termkit\eza")
        if (-not [IO.File]::Exists($_tkUserEza) -and [IO.File]::Exists([IO.Path]::Combine($_tkEzaDir, "theme.yml"))) {
            $env:EZA_CONFIG_DIR = $_tkEzaDir
        }
        Remove-Variable _tkUserEza, _tkEzaDir -ErrorAction SilentlyContinue
    }
}
Remove-Variable _tkFontMode -ErrorAction SilentlyContinue
if ($PSVersionTable.PSVersion.Major -lt 7) {
    try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
}

# 1. Pure-.NET PATH binary lookup (avoids slow repeated Get-Command scans)
$_tkSearchDirs = New-Object System.Collections.Generic.List[string]
if ($env:PATH) {
    foreach ($d in ($env:PATH -split ';')) {
        $c = $d.Trim().Trim('"')
        if ($c) { $_tkSearchDirs.Add($c) }
    }
}
if ($env:LOCALAPPDATA) { $_tkSearchDirs.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Microsoft\WinGet\Links")) }
if ($env:USERPROFILE) {
    $_tkSearchDirs.Add([IO.Path]::Combine($env:USERPROFILE, ".cargo\bin"))
    $_tkSearchDirs.Add([IO.Path]::Combine($env:USERPROFILE, "scoop\shims"))
}
if ($env:SCOOP) { $_tkSearchDirs.Add([IO.Path]::Combine($env:SCOOP, "shims")) }
if ($env:SCOOP_GLOBAL) { $_tkSearchDirs.Add([IO.Path]::Combine($env:SCOOP_GLOBAL, "shims")) }
if ($env:ChocolateyInstall) { $_tkSearchDirs.Add([IO.Path]::Combine($env:ChocolateyInstall, "bin")) }

function _TermKit-FindBin {
    param([string]$ExeName, [string[]]$ExtraPaths)
    foreach ($d in $script:_tkSearchDirs) {
        try {
            $p = [IO.Path]::Combine($d, $ExeName)
            if ([IO.File]::Exists($p)) { return $p }
        }
        catch {}
    }
    if ($ExtraPaths) {
        foreach ($p in $ExtraPaths) {
            if ($p -and [IO.File]::Exists($p)) { return $p }
        }
    }
    return $null
}

# 2. Native PSReadLine ergonomics (single option call, no Import-Module overhead)
if (Get-Module -Name PSReadLine) {
    try {
        if ($PSVersionTable.PSVersion.Major -ge 7) {
            Set-PSReadLineOption -HistoryNoDuplicates -PredictionSource History -PredictionViewStyle InlineView -ErrorAction SilentlyContinue
        }
        else {
            Set-PSReadLineOption -HistoryNoDuplicates -ErrorAction SilentlyContinue
        }
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ErrorAction SilentlyContinue

        # Lightweight 0ms Ctrl+R fuzzy history via fzf.exe (skipped if user already loaded PSFzf)
        $fzfBin = _TermKit-FindBin "fzf.exe"
        if ($fzfBin -and -not (Get-Module -Name PSFzf)) {
            $script:_TermKitFzfBin = $fzfBin
            Set-PSReadLineKeyHandler -Chord 'Ctrl+r' -BriefDescription 'TermKitFzfHistory' -ScriptBlock {
                $histPath = (Get-PSReadLineOption).HistorySavePath
                if (-not [IO.File]::Exists($histPath)) { return }
                $lines = [IO.File]::ReadAllLines($histPath)
                [Array]::Reverse($lines)
                $seen = [System.Collections.Generic.HashSet[string]]::new()
                $unique = New-Object System.Collections.Generic.List[string]
                foreach ($l in $lines) {
                    if ($l -and $seen.Add($l)) { $unique.Add($l) }
                }
                $selected = $unique | & $script:_TermKitFzfBin --height=40% --layout=reverse --no-sort
                if ($selected) {
                    [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
                    [Microsoft.PowerShell.PSConsoleReadLine]::Insert($selected)
                }
            }
        }
    }
    catch {}
}

# 3. Lightweight env hooks (YAZI_FILE_ONE is resolved lazily inside 'y' for 0ms startup cost)
if (-not $env:GIT_PAGER -and (_TermKit-FindBin "delta.exe")) {
    $env:GIT_PAGER = "delta"
}

# 4. Curated aliases & helpers
$_tkAliasFile = [IO.Path]::Combine($_tkCfgHome, "termkit\aliases.ps1")
if ([IO.File]::Exists($_tkAliasFile)) {
    . $_tkAliasFile
}
Remove-Variable _tkAliasFile -ErrorAction SilentlyContinue

# 5. Single bundled init cache for zoxide + starship (cuts AMSI scans in half)
$_tkStExtra = @()
if ($env:USERPROFILE) { $_tkStExtra += [IO.Path]::Combine($env:USERPROFILE, "scoop\apps\starship\current\starship.exe") }
if ($env:SCOOP) { $_tkStExtra += [IO.Path]::Combine($env:SCOOP, "apps\starship\current\starship.exe") }
if ($env:SCOOP_GLOBAL) { $_tkStExtra += [IO.Path]::Combine($env:SCOOP_GLOBAL, "apps\starship\current\starship.exe") }
if ($env:ProgramFiles) { $_tkStExtra += [IO.Path]::Combine($env:ProgramFiles, "starship\bin\starship.exe") }

$_tkZoxBin = _TermKit-FindBin "zoxide.exe"
$_tkStarshipBin = _TermKit-FindBin "starship.exe" $_tkStExtra
Remove-Variable _tkStExtra -ErrorAction SilentlyContinue

if ($_tkZoxBin -or $_tkStarshipBin) {
    $_tkBundleFile = [IO.Path]::Combine($_tkCacheDir, "bundle.ps1")
    $_tkSig = "# termkit-bundle-v3|$_tkZoxBin|$(_TermKit-FileStamp $_tkZoxBin)|$_tkStarshipBin|$(_TermKit-FileStamp $_tkStarshipBin)"
    $_tkCurSig = _TermKit-ReadFirstLine $_tkBundleFile

    if ($_tkCurSig -ne $_tkSig) {
        [void][IO.Directory]::CreateDirectory($_tkCacheDir)
        $_tkTmp = "$_tkBundleFile.tmp.$PID"
        try {
            $_tkParts = New-Object System.Collections.Generic.List[string]
            $_tkParts.Add($_tkSig)
            if ($_tkZoxBin) {
                $zb = (& $_tkZoxBin init powershell | Out-String)
                if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($zb)) { $_tkParts.Add($zb) }
            }
            if ($_tkStarshipBin) {
                $sb = (& $_tkStarshipBin init powershell --print-full-init | Out-String)
                if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($sb)) {
                    # Eliminate per-launch starship.exe --continuation subprocess (~120-180ms on Windows)
                    $sb = [Regex]::Replace($sb, '(?s)Set-PSReadLineOption -ContinuationPrompt \(\s*Invoke-Native\b.*?"--continuation"\s*\)\s*\)', 'Set-PSReadLineOption -ContinuationPrompt ">> "')
                    $_tkParts.Add($sb)
                }
            }
            if ($_tkParts.Count -gt 1) {
                [IO.File]::WriteAllText($_tkTmp, ($_tkParts -join "`r`n"), [Text.UTF8Encoding]::new($true))
                Move-Item -LiteralPath $_tkTmp -Destination $_tkBundleFile -Force
            }
            else {
                Remove-Item -LiteralPath $_tkTmp -Force -ErrorAction SilentlyContinue
            }
        }
        catch {
            Remove-Item -LiteralPath $_tkTmp -Force -ErrorAction SilentlyContinue
        }
        Remove-Variable _tkTmp, _tkParts -ErrorAction SilentlyContinue
    }

    if ([IO.File]::Exists($_tkBundleFile)) {
        . $_tkBundleFile
    }
    Remove-Variable _tkBundleFile, _tkSig, _tkCurSig -ErrorAction SilentlyContinue
}
Remove-Variable _tkZoxBin, _tkStarshipBin -ErrorAction SilentlyContinue
