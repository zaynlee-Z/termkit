# TermKit PowerShell initialization (~/.config/termkit/init.ps1)
# Pure ASCII for full Windows PowerShell 5.1 & PowerShell 7 compatibility.
# Zero network calls, zero login banners, fast cached tool init.

if ($Host.Name -eq 'Windows PowerShell ISE Host') { return }

$env:STARSHIP_CONFIG = Join-Path $HOME ".config\starship.toml"
if ($env:TERMKIT_PLAIN -eq "1") {
    Remove-Item Env:EZA_ICONS_AUTO -ErrorAction SilentlyContinue
}
if (-not $env:EZA_CONFIG_DIR) {
    $userEzaTheme = Join-Path $HOME ".config\eza\theme.yml"
    $tkEzaDir = Join-Path $HOME ".config\termkit\eza"
    if (-not (Test-Path -LiteralPath $userEzaTheme) -and (Test-Path -LiteralPath (Join-Path $tkEzaDir "theme.yml"))) {
        $env:EZA_CONFIG_DIR = $tkEzaDir
    }
}
if ($PSVersionTable.PSVersion.Major -lt 7) {
    try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
}

# 1. Helper: locate binary across PATH and common Windows package manager dirs
function _TermKit-FindBin {
    param([string]$ExeName, [string[]]$ExtraPaths)
    $cmd = Get-Command $ExeName -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }

    $candidates = @()
    if ($env:LOCALAPPDATA) { $candidates += Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\$ExeName" }
    if ($env:USERPROFILE) {
        $candidates += Join-Path $env:USERPROFILE ".cargo\bin\$ExeName"
        $candidates += Join-Path $env:USERPROFILE "scoop\shims\$ExeName"
    }
    if ($env:SCOOP) { $candidates += Join-Path $env:SCOOP "shims\$ExeName" }
    if ($env:SCOOP_GLOBAL) { $candidates += Join-Path $env:SCOOP_GLOBAL "shims\$ExeName" }
    if ($env:ChocolateyInstall) { $candidates += Join-Path $env:ChocolateyInstall "bin\$ExeName" }
    if ($ExtraPaths) { $candidates += $ExtraPaths }

    return ($candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1)
}

# 2. Atomic signature-based init cache helper (avoids multi-spawn Defender overhead)
$_tkCacheDir = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "termkit\cache" } else { Join-Path $HOME ".cache\termkit\init" }

function _TermKit-InvokeCached {
    param(
        [string]$Name,
        [string]$BinPath,
        [string[]]$InitArgs
    )
    $cacheFile = Join-Path $_tkCacheDir "$Name.ps1"
    $item = Get-Item -LiteralPath $BinPath -ErrorAction SilentlyContinue
    $meta = if ($item) { "$($item.LastWriteTimeUtc.Ticks):$($item.Length)" } else { "0" }
    $sig = "# termkit-cache-v1|$BinPath|$meta"

    $curSig = $null
    if (Test-Path -LiteralPath $cacheFile) {
        $curSig = Get-Content -LiteralPath $cacheFile -TotalCount 1 -ErrorAction SilentlyContinue
    }

    if ($curSig -ne $sig) {
        New-Item -ItemType Directory -Path $_tkCacheDir -Force | Out-Null
        $tmpFile = "$cacheFile.tmp.$PID"
        try {
            $body = (& $BinPath @InitArgs | Out-String)
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($body)) {
                [IO.File]::WriteAllText($tmpFile, $sig + [Environment]::NewLine + $body, [Text.UTF8Encoding]::new($true))
                Move-Item -LiteralPath $tmpFile -Destination $cacheFile -Force
            }
            else {
                Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue
                return
            }
        }
        catch {
            Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue
            return
        }
    }

    if (Test-Path -LiteralPath $cacheFile) {
        . $cacheFile
    }
}

# 3. Native PSReadLine ergonomics (DO NOT call Import-Module PSReadLine; use already-loaded module!)
if (Get-Module -Name PSReadLine) {
    try {
        Set-PSReadLineOption -HistoryNoDuplicates -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward -ErrorAction SilentlyContinue
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ErrorAction SilentlyContinue

        # Inline predictive suggestions require PowerShell 7+ / PSReadLine 2.1+
        if ($PSVersionTable.PSVersion.Major -ge 7) {
            Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView -ErrorAction SilentlyContinue
        }

        # Lightweight 0ms Ctrl+R fuzzy history via fzf.exe (skipped if user already loaded PSFzf)
        $fzfBin = _TermKit-FindBin "fzf.exe"
        if ($fzfBin -and -not (Get-Module -Name PSFzf)) {
            $script:_TermKitFzfBin = $fzfBin
            Set-PSReadLineKeyHandler -Chord 'Ctrl+r' -BriefDescription 'TermKitFzfHistory' -ScriptBlock {
                $histPath = (Get-PSReadLineOption).HistorySavePath
                if (-not (Test-Path -LiteralPath $histPath)) { return }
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

# 4. Modern CLI integrations (zoxide, delta, yazi)
if (-not $env:GIT_PAGER -and (_TermKit-FindBin "delta.exe")) {
    $env:GIT_PAGER = "delta"
}
if (-not $env:YAZI_FILE_ONE) {
    $fileExtra = @()
    $gitCmd = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($gitCmd -and $gitCmd.Source) {
        $gitParent = Split-Path -Parent $gitCmd.Source
        $gitRoot = Split-Path -Parent $gitParent
        if ($gitRoot) { $fileExtra += Join-Path $gitRoot "usr\bin\file.exe" }
    }
    if ($env:ProgramFiles) { $fileExtra += Join-Path $env:ProgramFiles "Git\usr\bin\file.exe" }
    if (${env:ProgramFiles(x86)}) { $fileExtra += Join-Path ${env:ProgramFiles(x86)} "Git\usr\bin\file.exe" }
    if ($env:USERPROFILE) { $fileExtra += Join-Path $env:USERPROFILE "scoop\apps\git\current\usr\bin\file.exe" }
    if ($env:SCOOP) { $fileExtra += Join-Path $env:SCOOP "apps\git\current\usr\bin\file.exe" }
    if ($env:SCOOP_GLOBAL) { $fileExtra += Join-Path $env:SCOOP_GLOBAL "apps\git\current\usr\bin\file.exe" }
    $fileBin = _TermKit-FindBin "file.exe" $fileExtra
    if ($fileBin) { $env:YAZI_FILE_ONE = $fileBin }
}
$zoxBin = _TermKit-FindBin "zoxide.exe"
if ($zoxBin) {
    _TermKit-InvokeCached -Name "zoxide" -BinPath $zoxBin -InitArgs @("init", "powershell")
}

# 5. Curated aliases & helpers
$aliasFile = Join-Path $HOME ".config\termkit\aliases.ps1"
if (Test-Path -LiteralPath $aliasFile) {
    . $aliasFile
}

# 6. Starship prompt (full init cached)
$stExtra = @()
if ($env:USERPROFILE) { $stExtra += Join-Path $env:USERPROFILE "scoop\apps\starship\current\starship.exe" }
if ($env:SCOOP) { $stExtra += Join-Path $env:SCOOP "apps\starship\current\starship.exe" }
if ($env:SCOOP_GLOBAL) { $stExtra += Join-Path $env:SCOOP_GLOBAL "apps\starship\current\starship.exe" }
if ($env:ProgramFiles) { $stExtra += Join-Path $env:ProgramFiles "starship\bin\starship.exe" }

$starshipBin = _TermKit-FindBin "starship.exe" $stExtra
if ($starshipBin) {
    _TermKit-InvokeCached -Name "starship" -BinPath $starshipBin -InitArgs @("init", "powershell", "--print-full-init")
}
