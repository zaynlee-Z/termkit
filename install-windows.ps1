[CmdletBinding()]
param(
    [ValidateSet("Full", "Standard", "Minimal")]
    [string]$Tier = "Full",
    [string]$WslDistro,
    [switch]$AllWsl,
    [switch]$SkipWsl,
    [switch]$InitWsl,
    [switch]$Plain,
    [string[]]$Skip,
    [string]$Theme,
    [string]$Font,
    [switch]$Clean,
    [switch]$NoTools,
    [switch]$NoPkgMgr,
    [switch]$NoInstall,
    [switch]$ConfigureGitBash,
    [switch]$Uninstall
)

$ErrorActionPreference = "Stop"

$defaultRepo = if ($env:TERMKIT_REPO) { $env:TERMKIT_REPO } else { "zaynlee-Z/termkit" }
$defaultBranch = if ($env:TERMKIT_BRANCH) { $env:TERMKIT_BRANCH } else { "main" }
if ($env:TERMKIT_PLAIN -eq "1") { $Plain = $true }
if ($env:TERMKIT_TIER -in @("Full", "Standard", "Minimal")) { $Tier = $env:TERMKIT_TIER }
if (-not $Theme -and $env:TERMKIT_THEME) { $Theme = $env:TERMKIT_THEME }
if (-not $Font -and $env:TERMKIT_FONT) { $Font = $env:TERMKIT_FONT }

$skipSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$rawSkip = @()
if ($Skip) { $rawSkip += $Skip }
if ($env:TERMKIT_SKIP) { $rawSkip += ($env:TERMKIT_SKIP -split ',') }
foreach ($s in $rawSkip) {
    foreach ($part in ($s -split ',')) {
        $norm = $part.Trim().ToLowerInvariant()
        if (-not $norm) { continue }
        switch ($norm) {
            "rg"        { $norm = "ripgrep" }
            "btm"       { $norm = "bottom" }
            "git-delta" { $norm = "delta" }
            "lg"        { $norm = "lazygit" }
        }
        [void]$skipSet.Add($norm)
    }
}

$markerStart = "# >>> termkit-starship >>>"
$markerEnd = "# <<< termkit-starship <<<"
$disabledTag = "# [termkit-disabled] "
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

$configName = if ($Plain) { "starship.plain.toml" } else { "starship.toml" }
$configDir = Join-Path $HOME ".config"
$configPath = Join-Path $configDir "starship.toml"
$plainPath = Join-Path $configDir "starship.plain.toml"
$termkitCfgDir = Join-Path $configDir "termkit"
$termkitCacheDir = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "termkit\cache" } else { Join-Path $HOME ".cache\termkit\init" }

$disabledTotal = 0
$tempRoot = $null
$scoopUpdated = $false

function Ensure-TempRoot {
    if (-not $script:tempRoot) {
        $script:tempRoot = Join-Path ([IO.Path]::GetTempPath()) "termkit-$stamp-$PID"
        New-Item -ItemType Directory -Path $script:tempRoot -Force | Out-Null
    }
}

function Invoke-TermKitDownload([string]$Uri, [string]$OutFile) {
    if ($PSVersionTable.PSVersion.Major -lt 7) {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    }
    $part = "$OutFile.part"
    $lastErr = $null
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $part -TimeoutSec 20
            Move-Item -LiteralPath $part -Destination $OutFile -Force
            return
        }
        catch {
            $lastErr = $_
            Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
            if ($attempt -lt 3) {
                Write-Warning "Download retry $attempt/3 failed for ${Uri}: $($_.Exception.Message)"
                Start-Sleep -Seconds $attempt
            }
        }
    }
    throw $lastErr
}

function Resolve-RepoFile([string]$RelPath) {
    $winRel = $RelPath -replace '/', '\'
    if ($PSScriptRoot) {
        $local = Join-Path $PSScriptRoot $winRel
        if (Test-Path -LiteralPath $local) { return $local }
    }
    Ensure-TempRoot
    $rawBase = if ($env:TERMKIT_RAW_BASE) { $env:TERMKIT_RAW_BASE } else { "https://raw.githubusercontent.com/$defaultRepo/$defaultBranch" }
    $dest = Join-Path $script:tempRoot $winRel
    New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
    Invoke-TermKitDownload -Uri "$rawBase/$RelPath" -OutFile $dest
    return $dest
}

function Read-TextWithEncoding([string]$Path) {
    $sr = [IO.StreamReader]::new($Path, [Text.UTF8Encoding]::new($false), $true)
    try {
        $content = $sr.ReadToEnd()
        $encoding = $sr.CurrentEncoding
    }
    finally {
        $sr.Dispose()
    }
    return @{ Content = $content; Encoding = $encoding }
}

function Backup-TermKitFile([string]$Path, [int]$Keep = 2) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    Copy-Item -LiteralPath $Path -Destination "$Path.bak-$stamp" -Force
    $dir = Split-Path -Parent $Path
    $leaf = Split-Path -Leaf $Path
    $olds = @(Get-ChildItem -LiteralPath $dir -Filter "$leaf.bak-20*" -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if ($olds.Count -gt $Keep) {
        $olds | Select-Object -Skip $Keep | Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

function Test-FilesEqual([string]$PathA, [string]$PathB) {
    if (-not (Test-Path -LiteralPath $PathA) -or -not (Test-Path -LiteralPath $PathB)) { return $false }
    $a = [IO.File]::ReadAllBytes($PathA)
    $b = [IO.File]::ReadAllBytes($PathB)
    if ($a.Length -ne $b.Length) { return $false }
    for ($i = 0; $i -lt $a.Length; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }
    return $true
}

function Strip-MarkerBlock([string]$Text, [string]$StartMarker, [string]$EndMarker) {
    $pattern = "(?ms)\r?\n?" + [Regex]::Escape($StartMarker) + ".*?" + [Regex]::Escape($EndMarker) + "\r?\n?"
    return [Regex]::Replace($Text, $pattern, "")
}

# Syntax-safe reversible neutralizer for conflicting PowerShell prompt hooks
function Disable-ConflictingPrompts([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $info = Read-TextWithEncoding $Path
    $lines = $info.Content -split "\r?\n"
    $out = New-Object System.Collections.Generic.List[string]
    $inTk = $false
    $changed = 0

    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -eq $markerStart) { $inTk = $true; $out.Add($line); continue }
        if ($line -eq $markerEnd) { $inTk = $false; $out.Add($line); continue }
        if ($inTk) { $out.Add($line); continue }

        if ($line -match '^\s*#' -or $line.Contains("[termkit-disabled]")) {
            $out.Add($line)
            continue
        }

        if ($line -match '(oh-my-posh\s+init|Set-PoshPrompt|starship(\.exe)?[''"]?\s+init\s+powershell|\$starship\w*\s+init\s+powershell)') {
            # Skip multi-line continuations or inline brace blocks to avoid syntax errors
            if ($line -match '(`|\|)\s*$' -or ($line -match '\{' -and $line -notmatch '\}') -or ($line -match '\}' -and $line -notmatch '\{')) {
                Write-Warning "Skipped complex prompt line $($i + 1) in ${Path}: $line"
                $out.Add($line)
                continue
            }
            $indent = ""
            if ($line -match '^(\s*)') { $indent = $Matches[1] }
            $body = $line.Substring($indent.Length)
            $out.Add($indent + $disabledTag + $body)
            $changed++
        }
        else {
            $out.Add($line)
        }
    }

    if ($changed -gt 0) {
        Backup-TermKitFile $Path
        [IO.File]::WriteAllText($Path, ($out -join [Environment]::NewLine), $info.Encoding)
        $script:disabledTotal += $changed
        Write-Host "Disabled $changed conflicting prompt line(s) in: $Path (reversible via -Uninstall)"
    }
}

function Restore-DisabledPrompts([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $info = Read-TextWithEncoding $Path
    if (-not $info.Content.Contains("[termkit-disabled]")) { return }

    $lines = $info.Content -split "\r?\n"
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in $lines) {
        $indent = ""
        if ($line -match '^(\s*)') { $indent = $Matches[1] }
        $rest = $line.Substring($indent.Length)
        if ($rest.StartsWith($disabledTag)) {
            $out.Add($indent + $rest.Substring($disabledTag.Length))
        }
        else {
            $out.Add($line)
        }
    }
    [IO.File]::WriteAllText($Path, ($out -join [Environment]::NewLine), $info.Encoding)
}

$plainLine = if ($Plain) { '$env:TERMKIT_PLAIN = "1"' + [Environment]::NewLine } else { "" }
$profileBody = $plainLine + '$_tkInit = Join-Path $HOME ".config\termkit\init.ps1"; if (Test-Path -LiteralPath $_tkInit) { . $_tkInit }'
$profileBlock = $markerStart + [Environment]::NewLine + $profileBody + [Environment]::NewLine + $markerEnd

function Ensure-Profile([string]$Path) {
    $dir = Split-Path -Parent $Path
    New-Item -ItemType Directory -Path $dir -Force | Out-Null

    if (-not (Test-Path -LiteralPath $Path)) {
        [IO.File]::WriteAllText($Path, $profileBlock + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
        Write-Host "Created profile: $Path"
        return
    }

    Disable-ConflictingPrompts $Path
    $info = Read-TextWithEncoding $Path
    $text = $info.Content
    $encoding = $info.Encoding

    if ($text.Contains($markerStart)) {
        $cleaned = (Strip-MarkerBlock $text $markerStart $markerEnd).TrimEnd()
        $updated = if ($cleaned) { $cleaned + [Environment]::NewLine + [Environment]::NewLine + $profileBlock + [Environment]::NewLine } else { $profileBlock + [Environment]::NewLine }
        if ($updated -eq $text) {
            Write-Host "TermKit block up-to-date: $Path"
            return
        }
        Backup-TermKitFile $Path
        [IO.File]::WriteAllText($Path, $updated, $encoding)
        Write-Host "Updated TermKit block in: $Path"
        return
    }

    Backup-TermKitFile $Path
    $sep = if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { [Environment]::NewLine + [Environment]::NewLine } elseif ($text.Length -gt 0) { [Environment]::NewLine } else { "" }
    [IO.File]::WriteAllText($Path, $text + $sep + $profileBlock + [Environment]::NewLine, $encoding)
    Write-Host "Configured: $Path"
}

function Remove-ProfileBlock([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $info = Read-TextWithEncoding $Path
    $hasM = $info.Content.Contains($markerStart)
    $hasD = $info.Content.Contains("[termkit-disabled]")
    if (-not $hasM -and -not $hasD) { return }

    Backup-TermKitFile $Path
    if ($hasM) {
        $cleaned = (Strip-MarkerBlock $info.Content $markerStart $markerEnd).TrimEnd()
        if ($cleaned) { $cleaned += [Environment]::NewLine }
        [IO.File]::WriteAllText($Path, $cleaned, $info.Encoding)
    }
    if ($hasD) {
        Restore-DisabledPrompts $Path
    }
    Write-Host "Restored & cleaned: $Path"
}

function Ensure-WindowsPackageManager {
    if ($NoPkgMgr) { return }
    if (Get-Command winget.exe -ErrorAction SilentlyContinue) { return }
    if (Get-Command scoop -ErrorAction SilentlyContinue) { return }

    # Check common Scoop shims path in case Scoop is installed but not yet in current process PATH
    $scoopShims = if ($env:SCOOP) { Join-Path $env:SCOOP "shims" } elseif ($env:USERPROFILE) { Join-Path $env:USERPROFILE "scoop\shims" } else { $null }
    if ($scoopShims -and (Test-Path -LiteralPath (Join-Path $scoopShims "scoop.cmd"))) {
        $env:PATH = "$scoopShims;$env:PATH"
        return
    }

    Write-Host "Neither winget nor scoop was found; bootstrapping Scoop (user-local, no admin required)..."
    try {
        if ($PSVersionTable.PSVersion.Major -lt 7) {
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
        }
        try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction SilentlyContinue } catch {}

        $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        $scoopScript = Invoke-RestMethod -UseBasicParsing -Uri "https://get.scoop.sh"
        if ($isAdmin) {
            Invoke-Expression "& { $scoopScript } -RunAsAdmin"
        }
        else {
            Invoke-Expression $scoopScript
        }
        if ($scoopShims -and (Test-Path -LiteralPath $scoopShims) -and ($env:PATH -notlike "*$scoopShims*")) {
            $env:PATH = "$scoopShims;$env:PATH"
        }
        if (Get-Command scoop.cmd -ErrorAction SilentlyContinue) {
            Write-Host "Scoop installed successfully."
        }
    }
    catch {
        Write-Warning "Failed to auto-install Scoop: $($_.Exception.Message). Continuing with graceful fallbacks."
    }
}

function Test-WinToolPresent([string]$ExeName) {
    if (Get-Command $ExeName -ErrorAction SilentlyContinue) { return $true }
    if ($env:LOCALAPPDATA -and (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\$ExeName"))) { return $true }
    if ($env:USERPROFILE -and (Test-Path -LiteralPath (Join-Path $env:USERPROFILE "scoop\shims\$ExeName"))) { return $true }
    if ($env:SCOOP -and (Test-Path -LiteralPath (Join-Path $env:SCOOP "shims\$ExeName"))) { return $true }
    return $false
}

function Write-CommandTail([object[]]$Lines, [int]$MaxLines = 10) {
    $clean = @($Lines | ForEach-Object { "$_" } | Where-Object { $_.Trim() })
    if ($clean.Count -eq 0) { return }
    $clean | Select-Object -Last $MaxLines | ForEach-Object { Write-Host "  $_" }
}

function Install-WinPackage([string]$ToolKey, [string]$ExeName, [string]$WingetId, [string]$ScoopPkg, [string]$ScoopBucket = "") {
    if ($ToolKey -and $skipSet.Contains($ToolKey)) {
        Write-Host "Skipped (via -Skip): $ToolKey"
        return
    }
    if (Test-WinToolPresent $ExeName) { return }

    $installed = $false
    $prevEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"

        if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
            Write-Host "Installing $WingetId via winget..."
            $global:LASTEXITCODE = 0
            & winget.exe install --id $WingetId -e --accept-source-agreements --accept-package-agreements
            if ($LASTEXITCODE -eq 0 -or (Test-WinToolPresent $ExeName)) { $installed = $true }
            else { Write-Warning "winget install $WingetId exited with code $LASTEXITCODE." }
        }

        if (-not $installed -and (Get-Command scoop -ErrorAction SilentlyContinue)) {
            if ($ScoopBucket) {
                $global:LASTEXITCODE = 0
                $bucketOut = & scoop bucket add $ScoopBucket 2>&1
                $bucketText = ($bucketOut | ForEach-Object { "$_" }) -join "`n"
                if ($LASTEXITCODE -ne 0 -and $bucketText -notmatch "already exists") {
                    Write-Warning "scoop bucket add $ScoopBucket failed (exit $LASTEXITCODE):"
                    Write-CommandTail $bucketOut 6
                }
            }
            Write-Host "Installing $ScoopPkg via scoop..."
            $global:LASTEXITCODE = 0
            $scoopOut = & scoop install --no-update-scoop $ScoopPkg 2>&1
            $scoopExit = $LASTEXITCODE
            if (-not (Test-WinToolPresent $ExeName) -and -not $script:scoopUpdated) {
                $script:scoopUpdated = $true
                Write-Host "Refreshing Scoop buckets (quiet)..."
                $global:LASTEXITCODE = 0
                $updOut = & scoop update 2>&1
                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "scoop update failed (exit $LASTEXITCODE):"
                    Write-CommandTail $updOut 8
                }
                $global:LASTEXITCODE = 0
                $scoopOut = & scoop install --no-update-scoop $ScoopPkg 2>&1
                $scoopExit = $LASTEXITCODE
            }
            if (Test-WinToolPresent $ExeName) {
                $installed = $true
            }
            else {
                Write-Warning "scoop install $ScoopPkg failed (exit $scoopExit):"
                Write-CommandTail $scoopOut 10
            }
        }
    }
    finally {
        $ErrorActionPreference = $prevEap
    }

    if (-not $installed) {
        Write-Warning "Skipped $ExeName (graceful fallback active)."
    }
}

$documents = [Environment]::GetFolderPath("MyDocuments")
if ([string]::IsNullOrWhiteSpace($documents)) { $documents = Join-Path $HOME "Documents" }

$profileTargets = @(
    (Join-Path $documents "PowerShell\Microsoft.PowerShell_profile.ps1"),
    (Join-Path $documents "WindowsPowerShell\Microsoft.PowerShell_profile.ps1")
)
$vscodeProfile = Join-Path $documents "PowerShell\Microsoft.VSCode_profile.ps1"
if (Test-Path -LiteralPath $vscodeProfile) {
    $profileTargets += $vscodeProfile
}

if ($Uninstall) {
    foreach ($p in $profileTargets) { Remove-ProfileBlock $p }
    if (Test-Path -LiteralPath $termkitCfgDir) {
        Remove-Item -LiteralPath $termkitCfgDir -Recurse -Force
        Write-Host "Removed: $termkitCfgDir"
    }
    if (Test-Path -LiteralPath $termkitCacheDir) {
        Remove-Item -LiteralPath $termkitCacheDir -Recurse -Force
        Write-Host "Removed: $termkitCacheDir"
    }
    Write-Host ""
    Write-Host "Uninstall complete (backups stamped $stamp). Config left at: $configPath"
    return
}

try {
    # 1. Ensure package manager & install Starship + optional CLI tools by tier
    if (-not $NoInstall) {
        Ensure-WindowsPackageManager
        Install-WinPackage "" "starship.exe" "Starship.Starship" "starship"
        if (-not $NoTools) {
            if ($Tier -in @("Full", "Standard")) {
                Install-WinPackage "fzf" "fzf.exe" "junegunn.fzf" "fzf"
                Install-WinPackage "zoxide" "zoxide.exe" "ajeetdsouza.zoxide" "zoxide"
            }
            if ($Tier -eq "Full") {
                Install-WinPackage "eza" "eza.exe" "eza-community.eza" "eza"
                Install-WinPackage "bat" "bat.exe" "sharkdp.bat" "bat"
                Install-WinPackage "ripgrep" "rg.exe" "BurntSushi.ripgrep.MSVC" "ripgrep"
                Install-WinPackage "yazi" "yazi.exe" "sxyazi.yazi" "yazi"
                Install-WinPackage "lazygit" "lazygit.exe" "JesseDuffield.lazygit" "extras/lazygit" "extras"
                Install-WinPackage "delta" "delta.exe" "dandavison.delta" "delta"
                Install-WinPackage "bottom" "btm.exe" "Clement.bottom" "bottom"
                Install-WinPackage "jq" "jq.exe" "jqlang.jq" "jq"
                Install-WinPackage "fastfetch" "fastfetch.exe" "Fastfetch-cli.Fastfetch" "fastfetch"
            }
        }
    }

    # 2. Deploy Starship & TermKit modular configs
    $sourceConfig = Resolve-RepoFile $configName
    New-Item -ItemType Directory -Path $configDir, $termkitCfgDir -Force | Out-Null

    if (-not (Test-FilesEqual $sourceConfig $configPath)) {
        if (Test-Path -LiteralPath $configPath) {
            Backup-TermKitFile $configPath
        }
        Copy-Item -LiteralPath $sourceConfig -Destination $configPath -Force
    }

    if (-not $Plain) {
        $sourcePlain = Resolve-RepoFile "starship.plain.toml"
        Copy-Item -LiteralPath $sourcePlain -Destination $plainPath -Force
    }

    foreach ($rel in @("config/init.ps1", "config/build-cache.ps1", "config/aliases.ps1", "config/themes.conf", "config/theme.ps1", "config/font.ps1", "config/bench.ps1", "config/clean.ps1")) {
        $src = Resolve-RepoFile $rel
        $dest = Join-Path $termkitCfgDir (Split-Path -Leaf $rel)
        Copy-Item -LiteralPath $src -Destination $dest -Force
    }

    $ezaThemeDir = Join-Path $termkitCfgDir "eza"
    New-Item -ItemType Directory -Path $ezaThemeDir -Force | Out-Null
    Copy-Item -LiteralPath (Resolve-RepoFile "config/eza-theme.yml") -Destination (Join-Path $ezaThemeDir "theme.yml") -Force

    # 3. Configure PowerShell profiles
    foreach ($p in $profileTargets) {
        Ensure-Profile $p
    }

    # Optional: apply Windows Terminal theme ONLY when explicitly requested via -Theme
    if ($Theme) {
        $themeScript = Join-Path $termkitCfgDir "theme.ps1"
        if (Test-Path -LiteralPath $themeScript) {
            try { & $themeScript -Action $Theme } catch { Write-Warning "Theme apply skipped: $($_.Exception.Message)" }
        }
    }

    # Optional: install Nerd Font v3/v2 ONLY when explicitly requested via -Font
    if ($Font) {
        $fontScript = Join-Path $termkitCfgDir "font.ps1"
        if (Test-Path -LiteralPath $fontScript) {
            try { & $fontScript -Action $Font } catch { Write-Warning "Font install skipped: $($_.Exception.Message)" }
        }
    }

    # Optional: clean duplicate legacy hooks ONLY when explicitly requested via -Clean
    if ($Clean) {
        $cleanScript = Join-Path $termkitCfgDir "clean.ps1"
        if (Test-Path -LiteralPath $cleanScript) {
            foreach ($p in $profileTargets) {
                try { & $cleanScript -Action "auto" -ProfilePath $p } catch { Write-Warning "Clean skipped for ${p}: $($_.Exception.Message)" }
            }
        }
    }

    # Clear stale init cache and pre-build bundle.ps1 so even the very first launch is warm
    if (Test-Path -LiteralPath $termkitCacheDir) {
        Remove-Item -LiteralPath $termkitCacheDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    $cacheBuilder = Join-Path $termkitCfgDir "build-cache.ps1"
    if (Test-Path -LiteralPath $cacheBuilder) {
        try { & $cacheBuilder } catch {}
    }

    # 4. Optional Git Bash configuration
    if ($ConfigureGitBash) {
        foreach ($rel in @("config/init.bash", "config/aliases.sh")) {
            $src = Resolve-RepoFile $rel
            $dest = Join-Path $termkitCfgDir (Split-Path -Leaf $rel)
            Copy-Item -LiteralPath $src -Destination $dest -Force
        }
        $gitBashRc = Join-Path $HOME ".bashrc"
        $gbBody = '[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/termkit/init.bash" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/termkit/init.bash"'
        $gbBlockLf = ($markerStart + "`n" + $gbBody + "`n" + $markerEnd) + "`n"
        if (Test-Path -LiteralPath $gitBashRc) {
            $rcText = [IO.File]::ReadAllText($gitBashRc)
            $cleaned = (Strip-MarkerBlock $rcText $markerStart $markerEnd).TrimEnd() -replace "`r`n", "`n"
            $newContent = if ($cleaned) { $cleaned + "`n`n" + $gbBlockLf } else { $gbBlockLf }
            if ($newContent -ne ($rcText -replace "`r`n", "`n")) {
                Backup-TermKitFile $gitBashRc
                [IO.File]::WriteAllText($gitBashRc, $newContent, [Text.UTF8Encoding]::new($false))
                Write-Host "Configured Git Bash: $gitBashRc"
            }
        }
        else {
            [IO.File]::WriteAllText($gitBashRc, $gbBlockLf, [Text.UTF8Encoding]::new($false))
            Write-Host "Created Git Bash config: $gitBashRc"
        }
    }

    # 5. Sync WSL (copies both starship.toml and starship.plain.toml with backup; filters docker-desktop)
    if (-not $SkipWsl -and (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
        $ignoredDistros = @("docker-desktop", "docker-desktop-data", "rancher-desktop", "rancher-desktop-data", "podman-machine-default")
        $prevWslEap = $ErrorActionPreference
        $wslListOut = @()
        $wslListExit = 1
        try {
            $ErrorActionPreference = "Continue"
            $global:LASTEXITCODE = 0
            $wslListOut = @(& wsl.exe -l -q 2>$null)
            $wslListExit = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $prevWslEap
        }
        $rawDistros = @()
        if ($wslListExit -eq 0) {
            $rawDistros = @($wslListOut |
                ForEach-Object { ($_ -replace "`0", "").Trim() } |
                Where-Object { $_ -and ($_ -notmatch '(?i)(copyright|usage:|wsl\.exe|windows subsystem|^--)') -and ($_ -match '^[A-Za-z0-9._-]+$') })
        }
        $validDistros = @($rawDistros | Where-Object { $ignoredDistros -notcontains $_ })

        $targets = @()
        if ($WslDistro) {
            if ($rawDistros -contains $WslDistro) { $targets = @($WslDistro) }
            else { Write-Warning "WSL distro '$WslDistro' not found. Available: $($validDistros -join ', ')" }
        }
        elseif ($AllWsl) { $targets = $validDistros }
        elseif ($validDistros.Count -gt 0) { $targets = @($validDistros[0]) }

        if ($targets.Count -gt 0) {
            $b64Main = [Convert]::ToBase64String([IO.File]::ReadAllBytes($sourceConfig))
            $b64Plain = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-RepoFile "starship.plain.toml")))

            foreach ($distro in $targets) {
                $wslCmd = @"
cfg_dir="`${XDG_CONFIG_HOME:-`$HOME/.config}"
cfg_file="`$cfg_dir/starship.toml"
mkdir -p "`$cfg_dir"
tmp_main="`$cfg_dir/.starship.toml.tmp"
printf '%s' '$b64Main' | base64 -d > "`$tmp_main"
if [ ! -f "`$cfg_file" ] || ! cmp -s "`$tmp_main" "`$cfg_file"; then
  if [ -f "`$cfg_file" ]; then
    cp -f "`$cfg_file" "`$cfg_file.bak-$stamp"
    ls -1t "`$cfg_file.bak-20"* 2>/dev/null | sed -n '3,999p' | xargs -r rm -f 2>/dev/null || true
  fi
  mv -f "`$tmp_main" "`$cfg_file"
else
  rm -f "`$tmp_main"
fi
printf '%s' '$b64Plain' | base64 -d > "`$cfg_dir/starship.plain.toml"
chmod 644 "`$cfg_file" "`$cfg_dir/starship.plain.toml"
command -v starship >/dev/null 2>&1 || [ -x "`$HOME/.local/bin/starship" ] || echo "__STARSHIP_MISSING__"
"@
                $wslCmd = $wslCmd -replace "`r`n", "`n"
                $wslOut = & wsl.exe -d $distro -e /bin/sh -c $wslCmd 2>&1
                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "Failed to update WSL distro '$distro': $wslOut"
                }
                else {
                    Write-Host "Updated WSL prompt config (with backup): $distro"
                    if ($InitWsl) {
                        $tierFlag = "--" + $Tier.ToLower()
                        $plainArg = if ($Plain) { "--plain" } else { "" }
                        Write-Host "Running TermKit installer inside WSL '$distro'..."
                        if ($PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot "install.sh"))) {
                            $wslRepoDir = (& wsl.exe -d $distro -e wslpath -a ($PSScriptRoot -replace '\\', '/')).Trim()
                            & wsl.exe -d $distro -e /bin/bash -lc "cd '$wslRepoDir' && bash ./install.sh $tierFlag $plainArg"
                        }
                        else {
                            & wsl.exe -d $distro -e /bin/bash -lc "curl -fsSL --retry 3 --retry-delay 1 --connect-timeout 10 https://raw.githubusercontent.com/$defaultRepo/$defaultBranch/install.sh | bash -s -- $tierFlag $plainArg"
                        }
                    }
                    elseif ($wslOut -match "__STARSHIP_MISSING__") {
                        Write-Warning "Starship is not yet installed in WSL '$distro'. Run './install.sh' inside WSL (or rerun with -InitWsl)."
                    }
                }
            }
        }
    }

    Write-Host ""
    Write-Host "TermKit installed! (Tier: $Tier, Prompt: $configName)"
    Write-Host "  Config : $configPath & $termkitCfgDir\"
    Write-Host "  Backup : *.bak-$stamp"
    if ($disabledTotal -gt 0) {
        Write-Host "  Notice : Safely disabled $disabledTotal conflicting prompt line(s)."
    }
    Write-Host "  Restore: .\install-windows.ps1 -Uninstall"
    Write-Host "  Help   : Reopen pwsh / VS Code / Termius and run 'termkit --help' (or 'termkit status')."
}
finally {
    if ($tempRoot -and (Test-Path -LiteralPath $tempRoot)) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
