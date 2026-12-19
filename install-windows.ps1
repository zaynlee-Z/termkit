[CmdletBinding()]
param(
    [string]$WslDistro,
    [switch]$SkipWsl,
    [switch]$InstallStarship
)

$ErrorActionPreference = "Stop"
$sourceConfig = Join-Path $PSScriptRoot "starship.toml"
if (-not (Test-Path -LiteralPath $sourceConfig)) {
    throw "Missing starship.toml beside this script: $sourceConfig"
}

if ($InstallStarship -and -not (Get-Command starship.exe -ErrorAction SilentlyContinue)) {
    if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
        winget install --id Starship.Starship -e --accept-source-agreements --accept-package-agreements
    }
    elseif (Get-Command scoop.exe -ErrorAction SilentlyContinue) {
        scoop install starship
    }
    else {
        Write-Warning "Starship is not installed and winget/scoop was not found. Install Starship, then rerun this script."
    }
}

$configPath = Join-Path $HOME ".config\starship.toml"
$configDir = Split-Path -Parent $configPath
New-Item -ItemType Directory -Path $configDir -Force | Out-Null

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
if (Test-Path -LiteralPath $configPath) {
    Copy-Item -LiteralPath $configPath -Destination "$configPath.bak-$stamp" -Force
}
Copy-Item -LiteralPath $sourceConfig -Destination $configPath -Force

$profileBlock = @'
# Starship prompt
$env:STARSHIP_CONFIG = Join-Path $HOME ".config\starship.toml"
$starshipPath = (Get-Command starship.exe -ErrorAction SilentlyContinue).Source
if (-not $starshipPath) {
    $candidates = @()
    if ($env:USERPROFILE) { $candidates += Join-Path $env:USERPROFILE "scoop\apps\starship\current\starship.exe" }
    if ($env:SCOOP) { $candidates += Join-Path $env:SCOOP "apps\starship\current\starship.exe" }
    if ($env:SCOOP_GLOBAL) { $candidates += Join-Path $env:SCOOP_GLOBAL "apps\starship\current\starship.exe" }
    $starshipPath = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if ($starshipPath) {
    Invoke-Expression (& $starshipPath init powershell)
}
'@

function Ensure-Profile([string]$Path) {
    $dir = Split-Path -Parent $Path
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    if (-not (Test-Path -LiteralPath $Path)) {
        [IO.File]::WriteAllText($Path, $profileBlock, [Text.UTF8Encoding]::new($false))
        Write-Host "Created profile: $Path"
        return
    }
    $text = [IO.File]::ReadAllText($Path)
    if ($text -notmatch "starship init powershell") {
        Copy-Item -LiteralPath $Path -Destination "$Path.bak-$stamp" -Force
        [IO.File]::AppendAllText($Path, [Environment]::NewLine + [Environment]::NewLine + $profileBlock, [Text.UTF8Encoding]::new($false))
        Write-Host "Added Starship to: $Path"
    }
}

$documents = [Environment]::GetFolderPath("MyDocuments")
if ([string]::IsNullOrWhiteSpace($documents)) { $documents = Join-Path $HOME "Documents" }
Ensure-Profile (Join-Path $documents "PowerShell\Microsoft.PowerShell_profile.ps1")
Ensure-Profile (Join-Path $documents "WindowsPowerShell\Microsoft.PowerShell_profile.ps1")

if (-not $SkipWsl -and (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    $distros = @(wsl.exe -l -q 2>$null | ForEach-Object { ($_ -replace "`0", "").Trim() } | Where-Object { $_ })
    if (-not $WslDistro) { $WslDistro = $distros | Select-Object -First 1 }
    if ($WslDistro -and ($distros -contains $WslDistro)) {
        $bytes = [IO.File]::ReadAllBytes($sourceConfig)
        $b64 = [Convert]::ToBase64String($bytes)
        $wslCommand = "mkdir -p ~/.config; printf '%s' '$b64' | base64 -d > ~/.config/starship.toml; chmod 644 ~/.config/starship.toml"
        & wsl.exe -d $WslDistro -- bash -lc $wslCommand
        Write-Host "Updated WSL config: $WslDistro"
    }
    elseif ($WslDistro) {
        Write-Warning "WSL distro '$WslDistro' was not found. Available: $($distros -join ', ')"
    }
}

Write-Host "Starship config installed: $configPath"
Write-Host "Backup stamp: $stamp"
Write-Host "Reopen pwsh / powershell / WSL / Termius tabs."
