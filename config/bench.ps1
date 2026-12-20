# TermKit Startup & Prompt Latency Benchmark for Windows (PowerShell 5.1 & 7, Pure ASCII)
# Standalone on-demand script (0 ms shell startup overhead).

param(
    [int]$Runs = 3
)

if ($Runs -lt 1) { $Runs = 1 }
if ($Runs -gt 10) { $Runs = 10 }

$shellExe = if ($PSVersionTable.PSVersion.Major -ge 7) {
    $c = Get-Command pwsh.exe -ErrorAction SilentlyContinue
    if ($c) { $c.Source } else { "pwsh.exe" }
}
else {
    "powershell.exe"
}
$shellLabel = if ($PSVersionTable.PSVersion.Major -ge 7) { "pwsh $($PSVersionTable.PSVersion)" } else { "powershell $($PSVersionTable.PSVersion)" }

function Measure-Proc([string]$Exe, [string[]]$ProcArgs, [int]$Count) {
    $vals = @()
    for ($i = 0; $i -lt $Count; $i++) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        & $Exe @ProcArgs *> $null
        $sw.Stop()
        $vals += [double]$sw.ElapsedMilliseconds
    }
    $avg = ($vals | Measure-Object -Average).Average
    $min = ($vals | Measure-Object -Minimum).Minimum
    $max = ($vals | Measure-Object -Maximum).Maximum
    return [PSCustomObject]@{ Avg = $avg; Min = $min; Max = $max }
}

Write-Host "=== TermKit Latency Benchmark ($shellLabel, $Runs runs) ==="
Write-Host "  Host     : $($Host.Name) | WT=$($null -ne $env:WT_SESSION) | TERM_PROGRAM=$($env:TERM_PROGRAM)"

$initPath = [IO.Path]::Combine($HOME, ".config\termkit\init.ps1")
$cacheDir = if ($env:LOCALAPPDATA) { [IO.Path]::Combine($env:LOCALAPPDATA, "termkit\cache") } else { [IO.Path]::Combine($HOME, ".cache\termkit\init") }
$bundlePath = [IO.Path]::Combine($cacheDir, "bundle.ps1")

# Warm up cache once before measuring
& $shellExe -NoLogo -Command "exit" *> $null

$bare = Measure-Proc $shellExe @("-NoLogo", "-NoProfile", "-Command", "exit") $Runs
$tkOnly = Measure-Proc $shellExe @("-NoLogo", "-NoProfile", "-Command", ". '$initPath'") $Runs
$full = Measure-Proc $shellExe @("-NoLogo", "-Command", "exit") $Runs

$tkDelta = [Math]::Max(0, $tkOnly.Avg - $bare.Avg)
$fullDelta = [Math]::Max(0, $full.Avg - $bare.Avg)
$otherDelta = [Math]::Max(0, $full.Avg - $tkOnly.Avg)

Write-Host ""
Write-Host "1. Shell Startup Breakdown:"
Write-Host ("  Bare (no profile)       : avg {0,6:N0} ms  (min {1:N0} / max {2:N0})" -f $bare.Avg, $bare.Min, $bare.Max)
Write-Host ("  TermKit only (init.ps1) : avg {0,6:N0} ms  (min {1:N0} / max {2:N0})  [+{3:N0} ms]" -f $tkOnly.Avg, $tkOnly.Min, $tkOnly.Max, $tkDelta)
Write-Host ("  Full (all profiles)     : avg {0,6:N0} ms  (min {1:N0} / max {2:N0})  [+{3:N0} ms]" -f $full.Avg, $full.Min, $full.Max, $fullDelta)
if ($otherDelta -gt 40) {
    Write-Host ("  Non-TermKit profile     : ~+{0:N0} ms  (other lines in `$PROFILE or AllUsers profiles)" -f $otherDelta)
}

Write-Host ""
Write-Host "2. In-Session & Prompt Render (per Enter key):"
if ([IO.File]::Exists($bundlePath)) {
    $swB = [Diagnostics.Stopwatch]::StartNew()
    . $bundlePath
    $swB.Stop()
    $szKb = [Math]::Round(([IO.FileInfo]::new($bundlePath)).Length / 1024.0, 1)
    Write-Host ("  bundle.ps1 warm reload  : {0,6:N0} ms  ({1} KB, precompiled)" -f $swB.ElapsedMilliseconds, $szKb)
}
else {
    Write-Host "  bundle.ps1              : MISSING (run 'termkit refresh')"
}

$stExe = $null
$stCmd = Get-Command starship.exe -ErrorAction SilentlyContinue
if ($stCmd -and $stCmd.Source) {
    $stExe = $stCmd.Source
}
else {
    foreach ($cand in @(
            $(if ($env:SCOOP) { [IO.Path]::Combine($env:SCOOP, "shims\starship.exe") }),
            $(if ($env:SCOOP) { [IO.Path]::Combine($env:SCOOP, "apps\starship\current\starship.exe") }),
            $(if ($env:USERPROFILE) { [IO.Path]::Combine($env:USERPROFILE, "scoop\shims\starship.exe") }),
            $(if ($env:USERPROFILE) { [IO.Path]::Combine($env:USERPROFILE, "scoop\apps\starship\current\starship.exe") }),
            $(if ($env:SCOOP_GLOBAL) { [IO.Path]::Combine($env:SCOOP_GLOBAL, "shims\starship.exe") }),
            $(if ($env:ProgramFiles) { [IO.Path]::Combine($env:ProgramFiles, "starship\bin\starship.exe") })
        )) {
        if ($cand -and [IO.File]::Exists($cand)) { $stExe = $cand; break }
    }
}
if ($stExe) {
    $pr = Measure-Proc $stExe @("prompt", "--status=0", "--cmd-duration=0") $Runs
    Write-Host ("  starship prompt         : avg {0,6:N0} ms  (min {1:N0} / max {2:N0})" -f $pr.Avg, $pr.Min, $pr.Max)
}
else {
    Write-Host "  starship.exe            : not installed"
}

Write-Host ""
Write-Host "3. Active Profile Files & Heavy Hooks Check:"
$heavyHits = New-Object System.Collections.Generic.List[string]
foreach ($prop in $PROFILE.PSObject.Properties) {
    if ($prop.Value -is [string] -and [IO.File]::Exists($prop.Value)) {
        $fi = [IO.FileInfo]::new($prop.Value)
        Write-Host ("  {0,-22} : {1} ({2} B)" -f $prop.Name, $prop.Value, $fi.Length)
        $inTk = $false
        $ln = 0
        foreach ($line in [IO.File]::ReadAllLines($prop.Value)) {
            $ln++
            $s = $line.Trim()
            if ($s -eq "# >>> termkit-starship >>>") { $inTk = $true; continue }
            if ($s -eq "# <<< termkit-starship <<<") { $inTk = $false; continue }
            if ($inTk -or -not $s -or $s.StartsWith("#")) { continue }
            if ($s -match '(?i)(fnm\s+env|conda|oh-my-posh|starship|zoxide|nvm|Import-Module|Invoke-Expression|\biex\b)') {
                $short = if ($s.Length -gt 72) { $s.Substring(0, 72) + "..." } else { $s }
                $heavyHits.Add("    $($prop.Name) L${ln}: $short")
            }
        }
    }
}
if ($heavyHits.Count -gt 0) {
    Write-Host "  Potential slow lines outside TermKit:"
    foreach ($h in $heavyHits) { Write-Host $h }
}
else {
    Write-Host "  Clean: no heavy third-party hooks detected outside TermKit."
}

Write-Host ""
$verdict = if ($fullDelta -lt 350) { "Excellent (near PowerShell CLR/PSReadLine floor)" } elseif ($fullDelta -lt 600) { "Normal for Windows PowerShell + Defender AMSI" } else { "Slow - inspect non-TermKit profile lines or Defender AMSI" }
Write-Host ("Verdict: {0} (profile overhead +{1:N0} ms)" -f $verdict, $fullDelta)
