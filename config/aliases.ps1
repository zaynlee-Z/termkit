# TermKit curated aliases & helpers for PowerShell 7 and Windows PowerShell 5.1.
# Pure ASCII encoding for full PowerShell 5.1 compatibility.
# Rule: NEVER override PowerShell built-ins (ls, cat, cd, rm, gc, gp, gl, gm, h, r).

function _TermKit-EzaIconFlag {
    if ($env:TERMKIT_PLAIN -eq "1") { return "--icons=never" }
    return "--icons=auto"
}

# --- Listing & Viewing (ll, la, lt, bcat) ---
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

# --- Built-in Quick Reference ---
function tkhelp {
    @'
TermKit Quick Reference (system primitives ls/cat/cd/rm/gc/gp/gl are untouched)

  View & List
    ll [path]     Long list with sizes & git status (eza -> Get-ChildItem)
    la [path]     Long list including hidden files  (eza -> Get-ChildItem -Force)
    lt [path]     2-level directory tree            (eza -> Get-ChildItem -Depth 1)
    bcat <file>   Syntax-highlighted copy-safe view (bat -> Get-Content)

  Navigation & Search
    .. / ...      Up 1 / 2 directories
    z / zi        Smart directory jump / interactive picker (zoxide)
    Ctrl+R        Fuzzy command history search              (fzf)
    mkcd <dir>    Create directory and cd into it
    ff <pattern>  Fast filename search (rg -> Get-ChildItem -Recurse)
    ports         List listening TCP ports (Get-NetTCPConnection / netstat)

  Git (read-only)
    gst           git status -sb
    gd / gds      git diff / git diff --staged
    glog          Compact 20-commit graph log

  Maintenance
    Uninstall / restore: .\install-windows.ps1 -Uninstall
'@
}
