# TermKit curated aliases & helpers for PowerShell 7 and Windows PowerShell 5.1.
# Pure ASCII encoding for full PowerShell 5.1 compatibility.
# Rule: NEVER override PowerShell built-ins (ls, cat, cd, rm, gc, gp, gl, gm, h, r).

function _TermKit-EzaIconFlag {
    if ($env:TERMKIT_PLAIN -eq "1") { return "--icons=never" }
    return "--icons=auto"
}

# --- Listing & Viewing (l, ll, la, lt, bcat) ---
function l {
    if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
        & eza.exe --group-directories-first (_TermKit-EzaIconFlag) @args
    }
    else {
        Get-ChildItem @args | Format-Wide -AutoSize
    }
}

function ll {
    if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
        & eza.exe -lh --group-directories-first --git (_TermKit-EzaIconFlag) @args
    }
    else {
        Get-ChildItem @args
    }
}

function la {
    if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
        & eza.exe -lah --group-directories-first --git (_TermKit-EzaIconFlag) @args
    }
    else {
        Get-ChildItem -Force @args
    }
}

function lt {
    if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
        & eza.exe --tree --level=2 --group-directories-first -I .git (_TermKit-EzaIconFlag) @args
    }
    else {
        $target = if ($args.Count -gt 0) { $args[0] } else { "." }
        Get-ChildItem -LiteralPath $target -Depth 1
    }
}

function bcat {
    if (Get-Command bat.exe -ErrorAction SilentlyContinue) {
        & bat.exe --paging=auto --style=changes,header @args
    }
    else {
        Get-Content @args
    }
}

# --- Navigation (.., ...) ---
function .. { Set-Location .. }
function ... { Set-Location ..\.. }

# --- Quick Utilities (mkcd, ff, ports) ---
function mkcd {
    param([Parameter(Mandatory = $true)][string]$Path)
    New-Item -ItemType Directory -Force -Path $Path | Out-Null
    Set-Location -LiteralPath $Path
}

function ff {
    param([Parameter(Mandatory = $true)][string]$Pattern)
    if (Get-Command rg.exe -ErrorAction SilentlyContinue) {
        & rg.exe --files --hidden -g '!.git' | & rg.exe -i -- $Pattern
    }
    else {
        Get-ChildItem -Recurse -Force -Filter "*$Pattern*" -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '[\\/]\.git([\\/]|$)' } |
            ForEach-Object { $_.FullName }
    }
}

function ports {
    if (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue) {
        Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
            Sort-Object LocalPort |
            Select-Object LocalAddress, LocalPort, OwningProcess, @{
                Name       = 'Process'
                Expression = { (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName }
            } | Format-Table -AutoSize
    }
    else {
        & netstat.exe -ano | Select-String "LISTENING"
    }
}

# --- Read-Only Git Inspection (gst, gd, gds, glog) ---
function gst { & git status -sb @args }
function gd { & git diff @args }
function gds { & git diff --staged @args }
function glog { & git log --oneline --graph --decorate -n 20 @args }

# --- Standard TermKit CLI (termkit --help | status | mode | refresh | --version) ---
function termkit {
    $cfgHome = Join-Path $HOME ".config"
    $tkEzaDir = Join-Path $cfgHome "termkit\eza"
    $cmd = if ($args.Count -gt 0) { [string]$args[0] } else { "help" }
    switch ($cmd) {
        { $_ -in @("", "-h", "--help", "help") } {
            @'
TermKit v2.0 - Cross-platform terminal toolkit (ls/cat/cd/rm/gc/gp/gl are untouched)

Usage:
  termkit --help                    Show this quick reference
  termkit status                    Show active config & tool status
  termkit mode <auto|plain|nf2|nf3> Switch icon mode for current terminal window
  termkit refresh                   Clear cached shell init scripts
  termkit --version                 Show TermKit version

Shortcuts:
  View & List
    l  [path]          Compact horizontal grid list      (eza -> Format-Wide)
    ll [path]          Long list with sizes & git status (eza -> Get-ChildItem)
    la [path]          Long list including hidden files  (eza -> Get-ChildItem -Force)
    lt [path]          2-level directory tree            (eza -> Get-ChildItem -Depth 1)
    bcat <file>        Syntax-highlighted copy-safe view (bat -> Get-Content)

  Navigation & Search
    .. / ...           Up 1 / 2 directories
    z / zi             Smart directory jump / interactive picker (zoxide)
    Ctrl+R             Fuzzy command history search              (fzf)
    mkcd <dir>         Create directory and cd into it
    ff <pattern>       Fast filename search (rg -> Get-ChildItem -Recurse)
    ports              List listening TCP ports (Get-NetTCPConnection / netstat)

  Git (read-only)
    gst                git status -sb
    gd / gds           git diff / git diff --staged
    glog               Compact 20-commit graph log

Uninstall / Restore:
  .\install-windows.ps1 -Uninstall
'@
        }
        { $_ -in @("-v", "--version", "version") } {
            Write-Output "termkit 2.0.0"
        }
        "status" {
            $activeCfg = if ($env:STARSHIP_CONFIG) { $env:STARSHIP_CONFIG } else { Join-Path $cfgHome "starship.toml" }
            $mode = if ($env:TERMKIT_PLAIN -eq "1") { "plain-ascii" } elseif ($env:EZA_CONFIG_DIR -eq $tkEzaDir) { "nf2 (universal)" } else { "nf3 (native)" }
            Write-Output "TermKit Status"
            Write-Output "  Host     : $($Host.Name) (PS $($PSVersionTable.PSVersion))"
            Write-Output "  Mode     : $mode"
            Write-Output "  Config   : $activeCfg"
            $parts = @()
            foreach ($pair in @(
                    @("starship", "starship.exe"),
                    @("fzf", "fzf.exe"),
                    @("zoxide", "zoxide.exe"),
                    @("eza", "eza.exe"),
                    @("bat", "bat.exe"),
                    @("rg", "rg.exe")
                )) {
                $ok = if (Get-Command $pair[1] -ErrorAction SilentlyContinue) { "ok" } else { "fallback" }
                $parts += "$($pair[0]):$ok"
            }
            Write-Output ("  Tools    : " + ($parts -join " "))
        }
        "mode" {
            $target = if ($args.Count -gt 1) { [string]$args[1] } else { "" }
            switch ($target) {
                "" {
                    Write-Output "Usage: termkit mode <auto|plain|nf2|nf3>"
                    Write-Output "  auto   Default auto-routing (nf2 universal; nf3 on WezTerm/ghostty)"
                    Write-Output "  plain  Pure ASCII (no icons) for current window"
                    Write-Output "  nf2    Universal Nerd Font v2/v3 BMP icons for current window"
                    Write-Output "  nf3    Native eza Nerd Font v3 icons for current window"
                }
                "auto" {
                    Remove-Item Env:TERMKIT_PLAIN, Env:EZA_CONFIG_DIR -ErrorAction SilentlyContinue
                    $env:STARSHIP_CONFIG = Join-Path $cfgHome "starship.toml"
                    if ($env:TERM_PROGRAM -in @("ghostty", "WezTerm")) {
                        Write-Output "TermKit mode -> auto (nf3 native)"
                    }
                    else {
                        $userTheme = Join-Path $cfgHome "eza\theme.yml"
                        if (-not (Test-Path -LiteralPath $userTheme) -and (Test-Path -LiteralPath (Join-Path $tkEzaDir "theme.yml"))) {
                            $env:EZA_CONFIG_DIR = $tkEzaDir
                        }
                        Write-Output "TermKit mode -> auto (nf2 universal)"
                    }
                }
                { $_ -in @("plain", "ascii") } {
                    $env:TERMKIT_PLAIN = "1"
                    Remove-Item Env:EZA_ICONS_AUTO -ErrorAction SilentlyContinue
                    $plainCfg = Join-Path $cfgHome "starship.plain.toml"
                    if (Test-Path -LiteralPath $plainCfg) { $env:STARSHIP_CONFIG = $plainCfg }
                    Write-Output "TermKit mode -> plain-ascii (current window)"
                }
                { $_ -in @("nf2", "v2") } {
                    Remove-Item Env:TERMKIT_PLAIN -ErrorAction SilentlyContinue
                    $env:STARSHIP_CONFIG = Join-Path $cfgHome "starship.toml"
                    if (Test-Path -LiteralPath (Join-Path $tkEzaDir "theme.yml")) { $env:EZA_CONFIG_DIR = $tkEzaDir }
                    Write-Output "TermKit mode -> nf2 universal (current window)"
                    $s2 = "  Sample(v2): $([char]0xE795) shell  $([char]0xF084) key  $([char]0xF308) docker  $([char]0xF07B) dir"
                    Write-Output $s2
                }
                { $_ -in @("nf3", "v3") } {
                    Remove-Item Env:TERMKIT_PLAIN, Env:EZA_CONFIG_DIR -ErrorAction SilentlyContinue
                    $env:STARSHIP_CONFIG = Join-Path $cfgHome "starship.toml"
                    Write-Output "TermKit mode -> nf3 native (current window)"
                    $b1 = [char]::ConvertFromUtf32(0xF1183)
                    $b2 = [char]::ConvertFromUtf32(0xF024C)
                    $b3 = [char]::ConvertFromUtf32(0xF086F)
                    Write-Output "  Sample(v3): $b1 bash  $b2 contacts  $b3 file"
                    Write-Output "  Note: If icons above show as diamonds/boxes, run 'termkit mode nf2' or 'termkit mode auto'."
                }
                default {
                    Write-Error "termkit mode: unknown mode '$target' (expected: auto|plain|nf2|nf3)"
                }
            }
        }
        "refresh" {
            $cacheDir = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "termkit\cache" } else { Join-Path $HOME ".cache\termkit\init" }
            if (Test-Path -LiteralPath $cacheDir) {
                Remove-Item -LiteralPath $cacheDir -Recurse -Force
            }
            Write-Output "Cleared TermKit init cache ($cacheDir). Reopen terminal to rebuild."
        }
        default {
            Write-Error "termkit: unknown subcommand '$cmd'. Run 'termkit --help'."
        }
    }
}
