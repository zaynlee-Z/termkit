# TermKit Nerd Font Manager for Windows (PowerShell 5.1 & 7, Pure ASCII)
# Opt-in only: NEVER runs automatically during default install.
# Downloads only the 4 core weights (~9.5 MB) directly from official Nerd Fonts tags.
# User-local install (%LOCALAPPDATA%\Microsoft\Windows\Fonts + HKCU) -> zero admin required.

param(
    [string]$Action = "list"
)

$ErrorActionPreference = "Stop"

$cfgHome = Join-Path $HOME ".config"
$tkDir = Join-Path $cfgHome "termkit"
$stateFile = Join-Path $tkDir "font.state"
$manifestFile = Join-Path $tkDir "font-manifest.txt"
$fontDir = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts" } else { Join-Path $HOME "AppData\Local\Microsoft\Windows\Fonts" }
$regPath = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts"
$regMachinePath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts"

$nf3Ver = "v3.4.0"
$nf2Ver = "v2.3.3"
$nfRawBase = "https://raw.githubusercontent.com/ryanoasis/nerd-fonts"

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

function Get-WtFontFace {
    $wt = Find-WtSettings
    if (-not $wt) { return "" }
    try {
        $raw = [IO.File]::ReadAllText($wt)
        $m = [Regex]::Match($raw, '"face"\s*:\s*"([^"]+)"')
        if ($m.Success) { return $m.Groups[1].Value }
    }
    catch {}
    return ""
}

function Test-NameIsNerdFont([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    return ($Name -match '(?i)(nerd|\bnf\b|\bnfm\b|\bnfp\b|nerdfont|caskaydia)')
}

function Get-SystemFontStatus {
    # Returns: nf3 | nf2 | none
    if (Test-Path -LiteralPath $stateFile) {
        $saved = ([IO.File]::ReadAllText($stateFile)).Trim()
        if ($saved -in @("nf3", "nf2") -and (Test-Path -LiteralPath $manifestFile)) {
            $first = Get-Content -LiteralPath $manifestFile -TotalCount 1 -ErrorAction SilentlyContinue
            if ($first) {
                $parts = $first.Split("|")
                if ($parts.Count -ge 1 -and (Test-Path -LiteralPath $parts[0])) {
                    return $saved
                }
            }
        }
    }

    $foundV3 = $false
    $foundAny = $false
    foreach ($rp in @($regPath, $regMachinePath)) {
        if (-not (Test-Path -LiteralPath $rp)) { continue }
        try {
            $item = Get-ItemProperty -LiteralPath $rp -ErrorAction SilentlyContinue
            if (-not $item) { continue }
            foreach ($prop in $item.PSObject.Properties) {
                if ($prop.Name -like "PS*") { continue }
                $val = [string]$prop.Value
                if ((Test-NameIsNerdFont $prop.Name) -or (Test-NameIsNerdFont $val)) {
                    $foundAny = $true
                    if ($val -match 'NerdFont-' -or $prop.Name -match '(?i)Nerd Font(?! Complete)') {
                        $foundV3 = $true
                    }
                }
            }
        }
        catch {}
    }

    if (-not $foundAny) { return "none" }
    if ($foundV3) { return "nf3" }
    return "nf2"
}

function Invoke-FontDownload([string]$Uri, [string]$OutFile) {
    if ($PSVersionTable.PSVersion.Major -lt 7) {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    }
    $part = "$OutFile.part"
    $lastErr = $null
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $part -TimeoutSec 30
            Move-Item -LiteralPath $part -Destination $OutFile -Force
            return
        }
        catch {
            $lastErr = $_
            Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
            if ($attempt -lt 3) {
                Write-Warning "Download retry $attempt/3 failed: $($_.Exception.Message)"
                Start-Sleep -Seconds $attempt
            }
        }
    }
    throw $lastErr
}

function Register-FontLive([string]$TtfPath) {
    try {
        if (-not ("TermKitFontApi" -as [type])) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class TermKitFontApi {
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)]
    public static extern int AddFontResourceW(string lpFileName);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)]
    public static extern bool RemoveFontResourceW(string lpFileName);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, IntPtr lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
"@ -ErrorAction SilentlyContinue
        }
        [void][TermKitFontApi]::AddFontResourceW($TtfPath)
    }
    catch {}
}

function Notify-FontChange {
    try {
        if ("TermKitFontApi" -as [type]) {
            $res = [UIntPtr]::Zero
            [void][TermKitFontApi]::SendMessageTimeout([IntPtr]0xFFFF, 0x001D, [UIntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$res)
        }
    }
    catch {}
}

function Cleanup-ManagedFonts {
    if (-not (Test-Path -LiteralPath $manifestFile)) { return }
    foreach ($line in [IO.File]::ReadAllLines($manifestFile)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $p = $line.Split("|")
        $fpath = $p[0]
        $rname = if ($p.Count -ge 2) { $p[1] } else { "" }
        if ($rname -and (Test-Path -LiteralPath $regPath)) {
            Remove-ItemProperty -LiteralPath $regPath -Name $rname -ErrorAction SilentlyContinue
        }
        if ($fpath -and (Test-Path -LiteralPath $fpath)) {
            try {
                if ("TermKitFontApi" -as [type]) { [void][TermKitFontApi]::RemoveFontResourceW($fpath) }
            }
            catch {}
            Remove-Item -LiteralPath $fpath -Force -ErrorAction SilentlyContinue
        }
    }
    Remove-Item -LiteralPath $manifestFile -Force -ErrorAction SilentlyContinue
}

function Set-WtFontFace([string]$Face) {
    $wt = Find-WtSettings
    if (-not $wt) { return }
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    Copy-Item -LiteralPath $wt -Destination "$wt.bak-$stamp" -Force
    $wtDir = Split-Path -Parent $wt
    $wtLeaf = Split-Path -Leaf $wt
    $oldBaks = @(Get-ChildItem -LiteralPath $wtDir -Filter "$wtLeaf.bak-20*" -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if ($oldBaks.Count -gt 2) { $oldBaks | Select-Object -Skip 2 | Remove-Item -Force -ErrorAction SilentlyContinue }
    $json = Get-Content -LiteralPath $wt -Raw | ConvertFrom-Json
    if (-not $json.profiles) {
        $json | Add-Member -NotePropertyName profiles -NotePropertyValue ([PSCustomObject]@{}) -Force
    }
    if (-not $json.profiles.defaults) {
        $json.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([PSCustomObject]@{}) -Force
    }
    if (-not $json.profiles.defaults.font) {
        $json.profiles.defaults | Add-Member -NotePropertyName font -NotePropertyValue ([PSCustomObject]@{}) -Force
    }
    $json.profiles.defaults.font | Add-Member -NotePropertyName face -NotePropertyValue $Face -Force
    [IO.File]::WriteAllText($wt, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    Write-Host "  WT     : Set profiles.defaults.font.face = '$Face' ($wt)"
    Write-Host "  Backup : *.bak-$stamp"
}

function Reset-WtFontFace {
    $wt = Find-WtSettings
    if (-not $wt) { return }
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    Copy-Item -LiteralPath $wt -Destination "$wt.bak-$stamp" -Force
    $wtDir = Split-Path -Parent $wt
    $wtLeaf = Split-Path -Leaf $wt
    $oldBaks = @(Get-ChildItem -LiteralPath $wtDir -Filter "$wtLeaf.bak-20*" -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if ($oldBaks.Count -gt 2) { $oldBaks | Select-Object -Skip 2 | Remove-Item -Force -ErrorAction SilentlyContinue }
    $json = Get-Content -LiteralPath $wt -Raw | ConvertFrom-Json
    if ($json.profiles -and $json.profiles.defaults -and $json.profiles.defaults.font) {
        if ($json.profiles.defaults.font.PSObject.Properties.Name -contains "face") {
            $json.profiles.defaults.font.PSObject.Properties.Remove("face")
        }
        if (@($json.profiles.defaults.font.PSObject.Properties).Count -eq 0) {
            $json.profiles.defaults.PSObject.Properties.Remove("font")
        }
        [IO.File]::WriteAllText($wt, ($json | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
        Write-Host "  WT     : Reset default font.face ($wt, backup stamped $stamp)"
    }
}

function Resolve-TtfFamilyName([string]$TtfPath, [string]$Fallback) {
    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        $pfc = New-Object System.Drawing.Text.PrivateFontCollection
        $pfc.AddFontFile($TtfPath)
        if ($pfc.Families.Count -gt 0 -and $pfc.Families[0].Name) {
            $name = $pfc.Families[0].Name
            $pfc.Dispose()
            return $name
        }
        $pfc.Dispose()
    }
    catch {}
    return $Fallback
}

function Get-EffectiveAutoMode {
    if ($env:TERMKIT_PLAIN -eq "1") { return "plain" }
    if ($env:TERM_PROGRAM -in @("ghostty", "WezTerm")) { return "nf3" }
    if ($env:TERM_PROGRAM -eq "Termius") { return "nf2" }

    $wt = Find-WtSettings
    if ($env:WT_SESSION -and $wt) {
        try {
            $wtText = [IO.File]::ReadAllText($wt)
            if ($wtText -notmatch '(?i)"face"\s*:\s*"[^"]*(nerd|\bnf\b|\bnfm\b|\bnfp\b|nerdfont|caskaydia)') {
                return "auto-plain"
            }
        }
        catch {}
    }

    if (Test-Path -LiteralPath $stateFile) {
        $saved = ([IO.File]::ReadAllText($stateFile)).Trim()
        if ($saved -in @("nf3", "nf2") -and (Test-Path -LiteralPath $manifestFile)) {
            $first = Get-Content -LiteralPath $manifestFile -TotalCount 1 -ErrorAction SilentlyContinue
            if ($first) {
                $fp = ($first.Split("|"))[0]
                if ($fp -and (Test-Path -LiteralPath $fp)) { return $saved }
            }
        }
    }

    $sys = Get-SystemFontStatus
    if ($sys -eq "none") { return "auto-plain" }
    return "nf2"
}

function Rebuild-TermKitBundle {
    $builder = Join-Path $tkDir "build-cache.ps1"
    if (Test-Path -LiteralPath $builder) {
        try { & $builder } catch {}
    }
}

$req = $Action.Trim().ToLowerInvariant()

if ($req -eq "detect") {
    Write-Output (Get-SystemFontStatus)
    return
}

if ($req -eq "detect-mode") {
    Write-Output (Get-EffectiveAutoMode)
    return
}

if ($req -in @("", "list", "status", "-l", "--list", "-h", "--help", "help")) {
    $detected = Get-SystemFontStatus
    $managed = if (Test-Path -LiteralPath $stateFile) { ([IO.File]::ReadAllText($stateFile)).Trim() } else { "none" }
    $wtFace = Get-WtFontFace
    $wtDisplay = if ($wtFace) { $wtFace } else { "(default / no Nerd Font set)" }
    Write-Host "TermKit Nerd Font Manager (opt-in, user-local, no admin required):"
    Write-Host ""
    Write-Host "  Detected : $detected"
    Write-Host "  Managed  : $managed"
    Write-Host "  WT Font  : $wtDisplay"
    Write-Host "  Font Dir : $fontDir"
    Write-Host ""
    Write-Host "Available Fonts:"
    Write-Host "  nf3        JetBrainsMono Nerd Font v3 ($nf3Ver, ~9.5 MB) - full v3 icons (recommended)"
    Write-Host "  nf2        JetBrainsMono Nerd Font v2 ($nf2Ver, ~9.3 MB) - classic v2 BMP icons"
    Write-Host ""
    Write-Host "Usage:"
    Write-Host "  termkit font nf3      Install Nerd Font v3 & configure Windows Terminal"
    Write-Host "  termkit font nf2      Install Nerd Font v2 & configure Windows Terminal"
    Write-Host "  termkit font reset    Uninstall TermKit-managed fonts & reset WT font"
    return
}

if ($req -in @("reset", "restore", "uninstall", "remove")) {
    Cleanup-ManagedFonts
    Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue
    Reset-WtFontFace
    Notify-FontChange
    Rebuild-TermKitBundle
    Write-Host "Removed TermKit-managed Nerd Font files & reset font state."
    return
}

if ($req -notin @("nf3", "v3", "3", "jetbrains-nf3", "nf2", "v2", "2", "jetbrains-nf2")) {
    throw "Unknown font option '$Action'. Expected: list | nf3 | nf2 | reset"
}

$mode = if ($req -in @("nf3", "v3", "3", "jetbrains-nf3")) { "nf3" } else { "nf2" }
$ver = if ($mode -eq "nf3") { $nf3Ver } else { $nf2Ver }
$tmpDir = Join-Path ([IO.Path]::GetTempPath()) ("termkit-font-" + (Get-Date -Format "yyyyMMdd-HHmmss") + "-$PID")
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $items = @()
    if ($mode -eq "nf3") {
        Write-Host "Downloading JetBrainsMono Nerd Font v3 ($ver, 4 core weights ~9.5 MB)..."
        $items = @(
            @{ File = "JetBrainsMonoNerdFont-Regular.ttf";    Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/Regular/JetBrainsMonoNerdFont-Regular.ttf";       Reg = "JetBrainsMono Nerd Font Regular (TrueType)" },
            @{ File = "JetBrainsMonoNerdFont-Bold.ttf";       Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/Bold/JetBrainsMonoNerdFont-Bold.ttf";             Reg = "JetBrainsMono Nerd Font Bold (TrueType)" },
            @{ File = "JetBrainsMonoNerdFont-Italic.ttf";     Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/Italic/JetBrainsMonoNerdFont-Italic.ttf";         Reg = "JetBrainsMono Nerd Font Italic (TrueType)" },
            @{ File = "JetBrainsMonoNerdFont-BoldItalic.ttf"; Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/BoldItalic/JetBrainsMonoNerdFont-BoldItalic.ttf"; Reg = "JetBrainsMono Nerd Font Bold Italic (TrueType)" }
        )
    }
    else {
        Write-Host "Downloading JetBrainsMono Nerd Font v2 ($ver, 4 core weights ~9.3 MB)..."
        $items = @(
            @{ File = "JetBrains Mono Regular Nerd Font Complete Windows Compatible.ttf";     Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/Regular/complete/JetBrains%20Mono%20Regular%20Nerd%20Font%20Complete%20Windows%20Compatible.ttf";         Reg = "JetBrainsMono NF Regular (TrueType)" },
            @{ File = "JetBrains Mono Bold Nerd Font Complete Windows Compatible.ttf";        Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/Bold/complete/JetBrains%20Mono%20Bold%20Nerd%20Font%20Complete%20Windows%20Compatible.ttf";               Reg = "JetBrainsMono NF Bold (TrueType)" },
            @{ File = "JetBrains Mono Italic Nerd Font Complete Windows Compatible.ttf";      Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/Italic/complete/JetBrains%20Mono%20Italic%20Nerd%20Font%20Complete%20Windows%20Compatible.ttf";           Reg = "JetBrainsMono NF Italic (TrueType)" },
            @{ File = "JetBrains Mono Bold Italic Nerd Font Complete Windows Compatible.ttf"; Url = "$nfRawBase/$ver/patched-fonts/JetBrainsMono/Ligatures/BoldItalic/complete/JetBrains%20Mono%20Bold%20Italic%20Nerd%20Font%20Complete%20Windows%20Compatible.ttf"; Reg = "JetBrainsMono NF Bold Italic (TrueType)" }
        )
    }

    foreach ($it in $items) {
        Write-Host "  -> $($it.File)"
        Invoke-FontDownload -Uri $it.Url -OutFile (Join-Path $tmpDir $it.File)
    }

    New-Item -ItemType Directory -Path $fontDir, $tkDir -Force | Out-Null
    if (-not (Test-Path -LiteralPath $regPath)) {
        New-Item -Path $regPath -Force | Out-Null
    }

    Cleanup-ManagedFonts

    $manifestLines = New-Object System.Collections.Generic.List[string]
    $regularDest = $null
    foreach ($it in $items) {
        $src = Join-Path $tmpDir $it.File
        $dest = Join-Path $fontDir $it.File
        Copy-Item -LiteralPath $src -Destination $dest -Force
        Set-ItemProperty -LiteralPath $regPath -Name $it.Reg -Value $dest
        Register-FontLive $dest
        $manifestLines.Add("$dest|$($it.Reg)")
        if (-not $regularDest) { $regularDest = $dest }
    }
    Notify-FontChange

    [IO.File]::WriteAllLines($manifestFile, $manifestLines, [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText($stateFile, $mode, [Text.UTF8Encoding]::new($false))

    $defaultFamily = if ($mode -eq "nf3") { "JetBrainsMono Nerd Font" } else { "JetBrainsMono NF" }
    $family = Resolve-TtfFamilyName $regularDest $defaultFamily

    Write-Host "Installed JetBrainsMono Nerd Font ($mode / $ver)"
    Write-Host "  Dir    : $fontDir"
    Write-Host "  Family : $family"
    Set-WtFontFace $family
    Rebuild-TermKitBundle
    Write-Host "  Tip    : Restart Windows Terminal once so Windows reloads the new font."
}
finally {
    Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
