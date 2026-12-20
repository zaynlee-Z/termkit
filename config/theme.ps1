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
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($env:USERPROFILE) { $candidates.Add((Join-Path $env:USERPROFILE "scoop\persist\windows-terminal\settings\settings.json")) }
    if ($env:SCOOP) { $candidates.Add((Join-Path $env:SCOOP "persist\windows-terminal\settings\settings.json")) }
    if ($env:SCOOP_GLOBAL) { $candidates.Add((Join-Path $env:SCOOP_GLOBAL "persist\windows-terminal\settings\settings.json")) }
    if ($env:LOCALAPPDATA) {
        $pkgDir = Join-Path $env:LOCALAPPDATA "Packages"
        if (Test-Path -LiteralPath $pkgDir) {
            Get-ChildItem -LiteralPath $pkgDir -Filter "Microsoft.WindowsTerminal*" -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                $candidates.Add((Join-Path $_.FullName "LocalState\settings.json"))
            }
        }
        $candidates.Add((Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json"))
    }
    $wtCmd = Get-Command wt.exe -ErrorAction SilentlyContinue
    if ($wtCmd -and $wtCmd.Source) {
        $wtDir = Split-Path -Parent $wtCmd.Source
        if ($wtDir) {
            $candidates.Add((Join-Path $wtDir "settings\settings.json"))
            $scoopRoot = Split-Path -Parent $wtDir
            if ($scoopRoot) { $candidates.Add((Join-Path $scoopRoot "persist\windows-terminal\settings\settings.json")) }
        }
    }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
    return $null
}

$themes = Load-TermKitThemes
$req = $Action.Trim().ToLowerInvariant()

if ($req -in @("", "list", "-l", "--list", "-h", "--help", "help")) {
    Write-Host "TermKit Curated Themes (Windows Terminal & Ghostty):"
    Write-Host ""
    $idx = 0
    foreach ($t in $themes) {
        $idx++
        Write-Host ("  {0,2}. {1,-18} {2,-18} bg:{3} fg:{4}" -f $idx, $t.id, $t.scheme.name, $t.scheme.background, $t.scheme.foreground)
    }
    $idx++
    Write-Host ("  {0,2}. {1,-18} {2,-18} [Windows Acrylic Frosted Glass: opacity=78 + blur]" -f $idx, "glass", "Frosted Glass")
    Write-Host ""
    Write-Host "Usage:"
    Write-Host "  termkit theme <id|1-10>    Apply theme to Windows Terminal (e.g. termkit theme 10 or glass)"
    Write-Host "  termkit theme install-all  Add all 9 themes to Windows Terminal settings"
    Write-Host "  termkit theme reset        Reset default colorScheme & glass settings in WT"
    return
}

$wtSettings = Find-WtSettings
if (-not $wtSettings) {
    $extraHint = if (-not $env:WT_SESSION) { " (Note: current window is not Windows Terminal; 'termkit theme' applies to Windows Terminal only.)" } else { "" }
    throw "Windows Terminal settings.json not found. Launch Windows Terminal once, then rerun.$extraHint"
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
Copy-Item -LiteralPath $wtSettings -Destination "$wtSettings.bak-$stamp" -Force
$wtDir = Split-Path -Parent $wtSettings
$wtLeaf = Split-Path -Leaf $wtSettings
$oldBaks = @(Get-ChildItem -LiteralPath $wtDir -Filter "$wtLeaf.bak-20*" -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
if ($oldBaks.Count -gt 2) { $oldBaks | Select-Object -Skip 2 | Remove-Item -Force -ErrorAction SilentlyContinue }
$json = Get-Content -LiteralPath $wtSettings -Raw | ConvertFrom-Json

if ($req -in @("reset", "restore", "unset")) {
    if ($json.profiles -and $json.profiles.defaults) {
        foreach ($propName in @("colorScheme", "useAcrylic", "opacity")) {
            if ($json.profiles.defaults.PSObject.Properties.Name -contains $propName) {
                $json.profiles.defaults.PSObject.Properties.Remove($propName)
            }
        }
    }
    if ($json.PSObject.Properties.Name -contains "useAcrylicInTabRow") {
        $json.PSObject.Properties.Remove("useAcrylicInTabRow")
    }
    [IO.File]::WriteAllText($wtSettings, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    Write-Host "Reset Windows Terminal colorScheme & Acrylic glass: $wtSettings (backup stamped $stamp)"
    return
}

if ($req -in @("glass", "macos-glass", "win-glass", "acrylic", "mac26", "tahoe", "10")) {
    $glassScheme = $themes | Where-Object { $_.id -eq "github-dark" } | Select-Object -First 1
    if ($glassScheme) {
        $existingSchemes = @()
        if ($json.schemes) {
            $existingSchemes = @($json.schemes | Where-Object { $_.name -ne $glassScheme.scheme.name })
        }
        $existingSchemes += $glassScheme.scheme
        $json | Add-Member -NotePropertyName schemes -NotePropertyValue $existingSchemes -Force
    }
    if (-not $json.profiles) {
        $json | Add-Member -NotePropertyName profiles -NotePropertyValue ([PSCustomObject]@{}) -Force
    }
    if (-not $json.profiles.defaults) {
        $json.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([PSCustomObject]@{}) -Force
    }
    if ($glassScheme) {
        $json.profiles.defaults | Add-Member -NotePropertyName colorScheme -NotePropertyValue $glassScheme.scheme.name -Force
    }
    $json.profiles.defaults | Add-Member -NotePropertyName useAcrylic -NotePropertyValue $true -Force
    $json.profiles.defaults | Add-Member -NotePropertyName opacity -NotePropertyValue 78 -Force
    $json | Add-Member -NotePropertyName useAcrylicInTabRow -NotePropertyValue $true -Force

    [IO.File]::WriteAllText($wtSettings, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    Write-Host "Applied Windows Terminal Frosted Glass (GitHub Dark + Acrylic opacity=78 + titlebar blur)"
    Write-Host "  Config : $wtSettings (reloads live!)"
    Write-Host "  Reset  : termkit theme reset"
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

$match = $null
if ($req -match '^[1-9][0-9]*$') {
    $num = [int]$req
    if ($num -ge 1 -and $num -le $themes.Count) {
        $match = $themes[$num - 1]
    }
}
if (-not $match) {
    $match = $themes | Where-Object { $_.id -eq $req -or $_.scheme.name.ToLowerInvariant() -eq $req } | Select-Object -First 1
}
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
