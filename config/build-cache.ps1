# TermKit PowerShell Cache Builder (~/.config/termkit/build-cache.ps1)
# Pure ASCII for PowerShell 5.1 & 7. Runs ONLY during install/update/font-change/refresh
# (NEVER loaded on normal shell startup) and outputs one self-contained bundle.ps1.

$ErrorActionPreference = "SilentlyContinue"

$cfgHome = [IO.Path]::Combine($HOME, ".config")
$tkDir = [IO.Path]::Combine($cfgHome, "termkit")
$cacheDir = if ($env:LOCALAPPDATA) { [IO.Path]::Combine($env:LOCALAPPDATA, "termkit\cache") } else { [IO.Path]::Combine($HOME, ".cache\termkit\init") }
$bundleFile = [IO.Path]::Combine($cacheDir, "bundle.ps1")

function _Build-FindBin {
    param([string]$ExeName, [string[]]$ExtraPaths)
    $dirs = New-Object System.Collections.Generic.List[string]
    if ($env:PATH) {
        foreach ($d in ($env:PATH -split ';')) {
            $c = $d.Trim().Trim('"')
            if ($c) { $dirs.Add($c) }
        }
    }
    if ($env:LOCALAPPDATA) { $dirs.Add([IO.Path]::Combine($env:LOCALAPPDATA, "Microsoft\WinGet\Links")) }
    if ($env:USERPROFILE) {
        $dirs.Add([IO.Path]::Combine($env:USERPROFILE, ".cargo\bin"))
        $dirs.Add([IO.Path]::Combine($env:USERPROFILE, "scoop\shims"))
    }
    if ($env:SCOOP) { $dirs.Add([IO.Path]::Combine($env:SCOOP, "shims")) }
    if ($env:SCOOP_GLOBAL) { $dirs.Add([IO.Path]::Combine($env:SCOOP_GLOBAL, "shims")) }
    if ($env:ChocolateyInstall) { $dirs.Add([IO.Path]::Combine($env:ChocolateyInstall, "bin")) }

    foreach ($d in $dirs) {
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

function _Build-CaptureUtf8 {
    param([string]$FilePath, [string[]]$Arguments)
    $proc = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $FilePath
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $utf8 = [System.Text.UTF8Encoding]::new($false)
        $psi.StandardOutputEncoding = $utf8
        $psi.StandardErrorEncoding = $utf8
        if ($Arguments) {
            if ($psi.PSObject.Properties.Name -contains "ArgumentList") {
                foreach ($arg in $Arguments) { [void]$psi.ArgumentList.Add($arg) }
            }
            else {
                $quotedArgs = foreach ($arg in $Arguments) {
                    if ($null -eq $arg) { '""' } else { '"' + ($arg -replace '"', '\\"') + '"' }
                }
                $psi.Arguments = $quotedArgs -join " "
            }
        }
        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $psi
        if (-not $proc.Start()) { return $null }
        $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
        $stderrTask = $proc.StandardError.ReadToEndAsync()
        $proc.WaitForExit()
        $stdout = $stdoutTask.Result
        $stderr = $stderrTask.Result
        $exitCode = $proc.ExitCode
        $proc.Dispose()
        $proc = $null
        return @{ ExitCode = $exitCode; Output = $stdout }
    }
    catch {
        if ($proc) { try { $proc.Dispose() } catch {} }
        return $null
    }
}

function _Build-QuotePs([string]$s) {
    if ($null -eq $s) { return "''" }
    return "'" + ($s -replace "'", "''") + "'"
}

# 1. Detect default font mode once (via font.ps1 detect-mode)
$defaultFontMode = "nf2"
$fontScript = [IO.Path]::Combine($tkDir, "font.ps1")
if ([IO.File]::Exists($fontScript)) {
    try {
        $det = (& $fontScript -Action "detect-mode" 2>$null | Select-Object -First 1)
        if ($det -in @("auto-plain", "nf2", "nf3")) { $defaultFontMode = $det }
    }
    catch {}
}

# 2. Locate optional binaries once
$deltaBin = _Build-FindBin "delta.exe"
$fzfBin = _Build-FindBin "fzf.exe"
$zoxBin = _Build-FindBin "zoxide.exe"

$stExtra = @()
if ($env:USERPROFILE) { $stExtra += [IO.Path]::Combine($env:USERPROFILE, "scoop\apps\starship\current\starship.exe") }
if ($env:SCOOP) { $stExtra += [IO.Path]::Combine($env:SCOOP, "apps\starship\current\starship.exe") }
if ($env:SCOOP_GLOBAL) { $stExtra += [IO.Path]::Combine($env:SCOOP_GLOBAL, "apps\starship\current\starship.exe") }
if ($env:ProgramFiles) { $stExtra += [IO.Path]::Combine($env:ProgramFiles, "starship\bin\starship.exe") }
$starshipBin = _Build-FindBin "starship.exe" $stExtra

$userEzaTheme = [IO.Path]::Combine($cfgHome, "eza\theme.yml")
$tkEzaDir = [IO.Path]::Combine($tkDir, "eza")
$cachedEzaDir = if ((-not [IO.File]::Exists($userEzaTheme)) -and [IO.File]::Exists([IO.Path]::Combine($tkEzaDir, "theme.yml"))) { $tkEzaDir } else { "" }

$plainToml = [IO.Path]::Combine($cfgHome, "starship.plain.toml")
$cachedPlainCfg = if ([IO.File]::Exists($plainToml)) { $plainToml } else { [IO.Path]::Combine($cfgHome, "starship.toml") }

# 3. Assemble single self-contained bundle.ps1
$sbOut = New-Object System.Text.StringBuilder
[void]$sbOut.AppendLine("# TermKit precompiled PowerShell bundle (auto-generated by build-cache.ps1)")
[void]$sbOut.AppendLine('$script:_tkCachedFontMode = ' + (_Build-QuotePs $defaultFontMode))
[void]$sbOut.AppendLine('$script:_tkCachedEzaDir = ' + (_Build-QuotePs $cachedEzaDir))
[void]$sbOut.AppendLine('$script:_tkCachedPlainCfg = ' + (_Build-QuotePs $cachedPlainCfg))

if ($deltaBin) {
    [void]$sbOut.AppendLine('if (-not $env:GIT_PAGER) { $env:GIT_PAGER = "delta" }')
}

# PSReadLine ergonomics
[void]$sbOut.AppendLine(@'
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
'@)

if ($fzfBin) {
    [void]$sbOut.AppendLine('        if (-not (Get-Module -Name PSFzf)) {')
    [void]$sbOut.AppendLine('            $script:_TermKitFzfBin = ' + (_Build-QuotePs $fzfBin))
    [void]$sbOut.AppendLine(@'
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
'@)
}

[void]$sbOut.AppendLine(@'
    }
    catch {}
}
'@)

# Inline aliases.ps1 (avoids extra file open + extra AMSI scan on startup)
$aliasFile = [IO.Path]::Combine($tkDir, "aliases.ps1")
if ([IO.File]::Exists($aliasFile)) {
    [void]$sbOut.AppendLine("")
    [void]$sbOut.AppendLine([IO.File]::ReadAllText($aliasFile, [Text.UTF8Encoding]::new($true)))
}

# Inline zoxide init
if ($zoxBin) {
    $zoxResult = _Build-CaptureUtf8 $zoxBin @("init", "powershell")
    $zb = if ($zoxResult) { $zoxResult.Output } else { $null }
    if ($zoxResult -and $zoxResult.ExitCode -eq 0 -and -not [string]::IsNullOrWhiteSpace($zb)) {
        [void]$sbOut.AppendLine("")
        [void]$sbOut.AppendLine($zb)
    }
}

# Inline starship full init (with --continuation subprocess patched out -> saves ~120-180ms per launch)
if ($starshipBin) {
    $starshipResult = _Build-CaptureUtf8 $starshipBin @("init", "powershell", "--print-full-init")
    $sb = if ($starshipResult) { $starshipResult.Output } else { $null }
    if ($starshipResult -and $starshipResult.ExitCode -eq 0 -and -not [string]::IsNullOrWhiteSpace($sb)) {
        $sb = [Regex]::Replace($sb, '(?s)Set-PSReadLineOption -ContinuationPrompt \(\s*Invoke-Native\b.*?"--continuation"\s*\)\s*\)', 'Set-PSReadLineOption -ContinuationPrompt ">> "')
        [void]$sbOut.AppendLine("")
        [void]$sbOut.AppendLine($sb)
    }
}

[void][IO.Directory]::CreateDirectory($cacheDir)
$tmpFile = "$bundleFile.tmp.$PID"
[IO.File]::WriteAllText($tmpFile, $sbOut.ToString(), [Text.UTF8Encoding]::new($true))
Move-Item -LiteralPath $tmpFile -Destination $bundleFile -Force
