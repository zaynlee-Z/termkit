[CmdletBinding()]
param(
    [string]$WslDistro,
    [switch]$AllWsl,
    [switch]$SkipWsl,
    [switch]$InitWsl,
    [switch]$InstallStarship,
    [switch]$Plain,
    [switch]$ConfigureGitBash,
    [switch]$Uninstall
)

$ErrorActionPreference = "Stop"

$defaultRepo = if ($env:TERMKIT_REPO) { $env:TERMKIT_REPO } else { "YOUR_GITHUB_USER/termkit" }
$defaultBranch = if ($env:TERMKIT_BRANCH) { $env:TERMKIT_BRANCH } else { "master" }
if ($env:TERMKIT_PLAIN -eq "1") { $Plain = $true }

$markerStart = "# >>> termkit-starship >>>"
$markerEnd = "# <<< termkit-starship <<<"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

$configName = if ($Plain) { "starship.plain.toml" } else { "starship.toml" }
$configPath = Join-Path $HOME ".config\starship.toml"
$configDir = Split-Path -Parent $configPath

$profileBody = @'
if ($Host.Name -ne 'Windows PowerShell ISE Host') {
    $env:STARSHIP_CONFIG = Join-Path $HOME ".config\starship.toml"
    if ($PSVersionTable.PSVersion.Major -lt 7) {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
    }
    $starshipPath = (Get-Command starship.exe -ErrorAction SilentlyContinue).Source
    if (-not $starshipPath) {
        $candidates = @()
        if ($env:LOCALAPPDATA) { $candidates += Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\starship.exe" }
        if ($env:USERPROFILE) {
            $candidates += Join-Path $env:USERPROFILE "scoop\apps\starship\current\starship.exe"
            $candidates += Join-Path $env:USERPROFILE ".cargo\bin\starship.exe"
        }
        if ($env:SCOOP) { $candidates += Join-Path $env:SCOOP "apps\starship\current\starship.exe" }
        if ($env:SCOOP_GLOBAL) { $candidates += Join-Path $env:SCOOP_GLOBAL "apps\starship\current\starship.exe" }
        if ($env:ProgramFiles) { $candidates += Join-Path $env:ProgramFiles "starship\bin\starship.exe" }
        if ($env:ChocolateyInstall) { $candidates += Join-Path $env:ChocolateyInstall "bin\starship.exe" }
        $starshipPath = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    }
    if ($starshipPath) {
        Invoke-Expression (& $starshipPath init powershell --print-full-init | Out-String)
    }
}
'@
$profileBlock = $markerStart + [Environment]::NewLine + $profileBody + [Environment]::NewLine + $markerEnd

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

function Strip-MarkerBlock([string]$Text, [string]$StartMarker, [string]$EndMarker) {
    $pattern = "(?ms)\r?\n?" + [Regex]::Escape($StartMarker) + ".*?" + [Regex]::Escape($EndMarker) + "\r?\n?"
    return [Regex]::Replace($Text, $pattern, "")
}

function Ensure-Profile([string]$Path) {
    $dir = Split-Path -Parent $Path
    New-Item -ItemType Directory -Path $dir -Force | Out-Null

    if (-not (Test-Path -LiteralPath $Path)) {
        [IO.File]::WriteAllText($Path, $profileBlock + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
        Write-Host "Created profile: $Path"
        return
    }

    $info = Read-TextWithEncoding $Path
    $text = $info.Content
    $encoding = $info.Encoding

    if ($text.Contains($markerStart)) {
        Copy-Item -LiteralPath $Path -Destination "$Path.bak-$stamp" -Force
        $cleaned = (Strip-MarkerBlock $text $markerStart $markerEnd).TrimEnd()
        $updated = if ($cleaned) { $cleaned + [Environment]::NewLine + [Environment]::NewLine + $profileBlock + [Environment]::NewLine } else { $profileBlock + [Environment]::NewLine }
        [IO.File]::WriteAllText($Path, $updated, $encoding)
        Write-Host "Updated Starship block in: $Path"
        return
    }

    if ($text -match "starship init powershell") {
        Write-Host "Existing manual Starship init found in $Path; skipped to avoid duplicates."
        return
    }

    Copy-Item -LiteralPath $Path -Destination "$Path.bak-$stamp" -Force
    $sep = if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { [Environment]::NewLine + [Environment]::NewLine } elseif ($text.Length -gt 0) { [Environment]::NewLine } else { "" }
    [IO.File]::WriteAllText($Path, $text + $sep + $profileBlock + [Environment]::NewLine, $encoding)
    Write-Host "Added Starship to: $Path"
}

function Remove-ProfileBlock([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $info = Read-TextWithEncoding $Path
    if (-not $info.Content.Contains($markerStart)) { return }

    Copy-Item -LiteralPath $Path -Destination "$Path.bak-$stamp" -Force
    $cleaned = (Strip-MarkerBlock $info.Content $markerStart $markerEnd).TrimEnd()
    if ($cleaned) { $cleaned += [Environment]::NewLine }
    [IO.File]::WriteAllText($Path, $cleaned, $info.Encoding)
    Write-Host "Removed Starship block from: $Path"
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
    foreach ($p in $profileTargets) {
        Remove-ProfileBlock $p
    }
    Write-Host "Uninstall complete (backups stamped $stamp). Config left at: $configPath"
    return
}

# 1. Resolve source config (local repo or remote download for irm | iex)
$tempFile = $null
$sourceConfig = $null
if ($PSScriptRoot) {
    $candidate = Join-Path $PSScriptRoot $configName
    if (Test-Path -LiteralPath $candidate) {
        $sourceConfig = $candidate
    }
}

if (-not $sourceConfig) {
    if ($defaultRepo -eq "YOUR_GITHUB_USER/termkit" -and -not $env:TERMKIT_RAW_BASE) {
        throw "Missing $configName beside this script and TERMKIT_REPO is not configured. Set `$env:TERMKIT_REPO='<owner>/<repo>' or run from a cloned repo."
    }
    $rawBase = if ($env:TERMKIT_RAW_BASE) { $env:TERMKIT_RAW_BASE } else { "https://raw.githubusercontent.com/$defaultRepo/$defaultBranch" }
    $tempFile = Join-Path ([IO.Path]::GetTempPath()) "termkit-$stamp-$configName"
    Write-Host "Downloading $configName from $rawBase..."
    if ($PSVersionTable.PSVersion.Major -lt 7) {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    }
    Invoke-WebRequest -UseBasicParsing -Uri "$rawBase/$configName" -OutFile $tempFile
    $sourceConfig = $tempFile
}

try {
    # 2. Optional Starship installation
    if ($InstallStarship -and -not (Get-Command starship.exe -ErrorAction SilentlyContinue)) {
        if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
            winget install --id Starship.Starship -e --accept-source-agreements --accept-package-agreements
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "winget exited with code $LASTEXITCODE. If Starship is already installed, you can ignore this."
            }
        }
        elseif (Get-Command scoop.exe -ErrorAction SilentlyContinue) {
            scoop install starship
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "scoop exited with code $LASTEXITCODE."
            }
        }
        else {
            Write-Warning "Starship is not installed and neither winget nor scoop was found. Install Starship manually, then reopen your terminal."
        }
    }

    # 3. Deploy starship.toml with backup
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
    if (Test-Path -LiteralPath $configPath) {
        Copy-Item -LiteralPath $configPath -Destination "$configPath.bak-$stamp" -Force
    }
    Copy-Item -LiteralPath $sourceConfig -Destination $configPath -Force

    # 4. Configure PowerShell profiles
    foreach ($p in $profileTargets) {
        Ensure-Profile $p
    }

    # 5. Optional Git Bash configuration
    if ($ConfigureGitBash) {
        $gitBashRc = Join-Path $HOME ".bashrc"
        $gitBashBody = @'
case $- in
  *i*)
    if [ "${TERM:-}" != "dumb" ] && command -v starship >/dev/null 2>&1; then
      eval "$(starship init bash)"
    fi
    ;;
esac
'@
        $gitBashBlockLf = (($markerStart + "`n" + $gitBashBody + "`n" + $markerEnd) -replace "`r`n", "`n") + "`n"
        if (Test-Path -LiteralPath $gitBashRc) {
            $rcText = [IO.File]::ReadAllText($gitBashRc)
            if ($rcText.Contains($markerStart)) {
                Copy-Item -LiteralPath $gitBashRc -Destination "$gitBashRc.bak-$stamp" -Force
                $cleaned = (Strip-MarkerBlock $rcText $markerStart $markerEnd).TrimEnd() -replace "`r`n", "`n"
                $newContent = if ($cleaned) { $cleaned + "`n`n" + $gitBashBlockLf } else { $gitBashBlockLf }
                [IO.File]::WriteAllText($gitBashRc, $newContent, [Text.UTF8Encoding]::new($false))
                Write-Host "Updated Git Bash config: $gitBashRc"
            }
            elseif ($rcText -notmatch "starship init bash") {
                Copy-Item -LiteralPath $gitBashRc -Destination "$gitBashRc.bak-$stamp" -Force
                $base = ($rcText.TrimEnd() -replace "`r`n", "`n")
                [IO.File]::WriteAllText($gitBashRc, $base + "`n`n" + $gitBashBlockLf, [Text.UTF8Encoding]::new($false))
                Write-Host "Configured Git Bash: $gitBashRc"
            }
        }
        else {
            [IO.File]::WriteAllText($gitBashRc, $gitBashBlockLf, [Text.UTF8Encoding]::new($false))
            Write-Host "Created Git Bash config: $gitBashRc"
        }
    }

    # 6. Sync WSL (filtering out Docker/Rancher/Podman helper distros)
    if (-not $SkipWsl -and (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
        $ignoredDistros = @("docker-desktop", "docker-desktop-data", "rancher-desktop", "rancher-desktop-data", "podman-machine-default")
        $rawDistros = @(wsl.exe -l -q 2>$null | ForEach-Object { ($_ -replace "`0", "").Trim() } | Where-Object { $_ })
        $validDistros = @($rawDistros | Where-Object { $ignoredDistros -notcontains $_ })

        $targets = @()
        if ($WslDistro) {
            if ($rawDistros -contains $WslDistro) {
                $targets = @($WslDistro)
            }
            else {
                Write-Warning "WSL distro '$WslDistro' was not found. Available: $($validDistros -join ', ')"
            }
        }
        elseif ($AllWsl) {
            $targets = $validDistros
        }
        elseif ($validDistros.Count -gt 0) {
            $targets = @($validDistros[0])
        }

        if ($targets.Count -gt 0) {
            $bytes = [IO.File]::ReadAllBytes($sourceConfig)
            $b64 = [Convert]::ToBase64String($bytes)

            foreach ($distro in $targets) {
                $wslCmd = @"
cfg_dir="`${XDG_CONFIG_HOME:-`$HOME/.config}"
cfg_file="`$cfg_dir/starship.toml"
mkdir -p "`$cfg_dir"
if [ -f "`$cfg_file" ]; then cp -f "`$cfg_file" "`$cfg_file.bak-$stamp"; fi
printf '%s' '$b64' | base64 -d > "`$cfg_file"
chmod 644 "`$cfg_file"
command -v starship >/dev/null 2>&1 || [ -x "`$HOME/.local/bin/starship" ] || echo "__STARSHIP_MISSING__"
"@
                $wslCmd = $wslCmd -replace "`r`n", "`n"
                $wslOut = & wsl.exe -d $distro -- sh -c $wslCmd 2>&1
                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "Failed to update WSL distro '$distro': $wslOut"
                }
                else {
                    Write-Host "Updated WSL config (with backup): $distro"
                    if ($wslOut -match "__STARSHIP_MISSING__") {
                        if ($InitWsl -and $PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot "install.sh"))) {
                            $wslRepoDir = (& wsl.exe -d $distro -- wslpath -a ($PSScriptRoot -replace '\\', '/')).Trim()
                            $plainArg = if ($Plain) { "--plain" } else { "" }
                            Write-Host "Initializing Starship inside WSL '$distro'..."
                            & wsl.exe -d $distro -- bash -lc "cd '$wslRepoDir' && bash ./install.sh $plainArg"
                        }
                        else {
                            Write-Warning "Starship is not yet installed in WSL '$distro'. Run './install.sh' inside WSL (or rerun with -InitWsl)."
                        }
                    }
                }
            }
        }
    }

    Write-Host ""
    Write-Host "Starship config installed ($configName): $configPath"
    Write-Host "Backup stamp: $stamp"
    Write-Host "Reopen pwsh / WSL / VS Code / Termius tabs to apply."
}
finally {
    if ($tempFile -and (Test-Path -LiteralPath $tempFile)) {
        Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
    }
}
