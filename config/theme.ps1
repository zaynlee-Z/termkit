# TermKit Theme Manager for Windows Terminal (PowerShell 5.1 & 7, Pure ASCII)
# Never runs automatically during default install; invoked via 'termkit theme' or '-Theme'.

param(
    [string]$Action = "list"
)

$ErrorActionPreference = "Stop"

$cfgHome = Join-Path $HOME ".config"
$themesFile = Join-Path $cfgHome "termkit\themes.conf"
if (-not (Test-Path -LiteralPath $themesFile) -and $PSScriptRoot) {
    $localThemes = Join-Path $PSScriptRoot "themes.conf"
    if (Test-Path -LiteralPath $localThemes) { $themesFile = $localThemes }
}

if (-not (Test-Path -LiteralPath $themesFile)) {
    throw "themes.conf not found at $themesFile"
}

function Load-TermKitThemes {
    $list = @()
    foreach ($line in [IO.File]::ReadAllLines($themesFile)) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) { continue }
        $p = $line.Split("|")
        if ($p.Count -lt 22) { continue }
        $list += [PSCustomObject]@{
            id     = $p[0]
            scheme = [PSCustomObject]@{
                name                = $p[1]
                background          = $p[2]
                foreground          = $p[3]
                cursorColor         = $p[4]
                selectionBackground = $p[5]
                black               = $p[6]
                red                 = $p[7]
                green               = $p[8]
                yellow              = $p[9]
                blue                = $p[10]
                purple              = $p[11]
                cyan                = $p[12]
                white               = $p[13]
                brightBlack         = $p[14]
                brightRed           = $p[15]
                brightGreen         = $p[16]
                brightYellow        = $p[17]
                brightBlue          = $p[18]
                brightPurple        = $p[19]
                brightCyan          = $p[20]
                brightWhite         = $p[21]
            }
        }
    }
    return $list
}

function Find-WtSettings {
    $candidates = @()
    if ($env:USERPROFILE) { $candidates += Join-Path $env:USERPROFILE "scoop\persist\windows-terminal\settings\settings.json" }
    if ($env:SCOOP) { $candidates += Join-Path $env:SCOOP "persist\windows-terminal\settings\settings.json" }
    if ($env:SCOOP_GLOBAL) { $candidates += Join-Path $env:SCOOP_GLOBAL "persist\windows-terminal\settings\settings.json" }
    if ($env:LOCALAPPDATA) {
        $candidates += Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
        $candidates += Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"
        $candidates += Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json"
    }
    return ($candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1)
}

$themes = Load-TermKitThemes
$req = $Action.Trim().ToLowerInvariant()

if ($req -in @("", "list", "-l", "--list", "-h", "--help", "help")) {
    Write-Host "TermKit Curated Themes (Windows Terminal & Ghostty):"
    Write-Host ""
    foreach ($t in $themes) {
        Write-Host ("  {0,-18} {1,-18} bg:{2} fg:{3}" -f $t.id, $t.scheme.name, $t.scheme.background, $t.scheme.foreground)
    }
    Write-Host ""
    Write-Host "Usage:"
    Write-Host "  termkit theme <id>         Apply theme to Windows Terminal (live reload)"
    Write-Host "  termkit theme install-all  Add all 9 themes to Windows Terminal settings"
    Write-Host "  termkit theme reset        Reset default colorScheme in Windows Terminal"
    return
}

$wtSettings = Find-WtSettings
if (-not $wtSettings) {
    throw "Windows Terminal settings.json not found. Launch Windows Terminal once, then rerun."
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
Copy-Item -LiteralPath $wtSettings -Destination "$wtSettings.bak-$stamp" -Force
$json = Get-Content -LiteralPath $wtSettings -Raw | ConvertFrom-Json

if ($req -in @("reset", "restore", "unset")) {
    if ($json.profiles -and $json.profiles.defaults -and ($json.profiles.defaults.PSObject.Properties.Name -contains "colorScheme")) {
        $json.profiles.defaults.PSObject.Properties.Remove("colorScheme")
    }
    [IO.File]::WriteAllText($wtSettings, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    Write-Host "Reset Windows Terminal default colorScheme: $wtSettings (backup stamped $stamp)"
    return
}

if ($req -in @("install-all", "all")) {
    $names = @($themes | ForEach-Object { $_.scheme.name })
    $existing = @()
    if ($json.schemes) {
        $existing = @($json.schemes | Where-Object { $names -notcontains $_.name })
    }
    foreach ($t in $themes) { $existing += $t.scheme }
    $json | Add-Member -NotePropertyName schemes -NotePropertyValue $existing -Force
    [IO.File]::WriteAllText($wtSettings, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    Write-Host "Added $($themes.Count) TermKit themes to: $wtSettings"
    Write-Host "Pick any theme in WT Settings or run 'termkit theme <id>'."
    return
}

$match = $themes | Where-Object { $_.id -eq $req -or $_.scheme.name.ToLowerInvariant() -eq $req } | Select-Object -First 1
if (-not $match) {
    throw "Unknown theme '$Action'. Run 'termkit theme list' to see available themes."
}

$existingSchemes = @()
if ($json.schemes) {
    $existingSchemes = @($json.schemes | Where-Object { $_.name -ne $match.scheme.name })
}
$existingSchemes += $match.scheme
$json | Add-Member -NotePropertyName schemes -NotePropertyValue $existingSchemes -Force

if (-not $json.profiles) {
    $json | Add-Member -NotePropertyName profiles -NotePropertyValue ([PSCustomObject]@{}) -Force
}
if (-not $json.profiles.defaults) {
    $json.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([PSCustomObject]@{}) -Force
}
$json.profiles.defaults | Add-Member -NotePropertyName colorScheme -NotePropertyValue $match.scheme.name -Force

[IO.File]::WriteAllText($wtSettings, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
Write-Host "Applied Windows Terminal theme: $($match.scheme.name)"
Write-Host "  Config : $wtSettings"
Write-Host "  Backup : *.bak-$stamp"
