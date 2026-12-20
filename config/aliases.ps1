# TermKit curated aliases & helpers for PowerShell 7 and Windows PowerShell 5.1.
# Pure ASCII encoding for full PowerShell 5.1 compatibility.
# Rule: NEVER override PowerShell built-ins (ls, cat, cd, rm, gc, gp, gl, gm, h, r).

function _TermKit-EzaIconFlag {
    if ($env:TERMKIT_PLAIN -eq "1" -or $env:TERMKIT_AUTO_PLAIN -eq "1") { return "--icons=never" }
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
    $level = 2
    $rest = @($args)
    if ($rest.Count -gt 0) {
        $first = [string]$rest[0]
        if ($first -match '^-([1-9][0-9]*)$') {
            $level = [int]$Matches[1]
            $rest = if ($rest.Count -gt 1) { @($rest[1..($rest.Count - 1)]) } else { @() }
        }
        elseif ($first -match '^([1-9][0-9]*)$') {
            $level = [int]$Matches[1]
            $rest = if ($rest.Count -gt 1) { @($rest[1..($rest.Count - 1)]) } else { @() }
        }
        elseif ($first -eq '-L' -and $rest.Count -ge 2 -and ([string]$rest[1]) -match '^([1-9][0-9]*)$') {
            $level = [int]$Matches[1]
            $rest = if ($rest.Count -gt 2) { @($rest[2..($rest.Count - 1)]) } else { @() }
        }
    }
    if (Get-Command eza.exe -ErrorAction SilentlyContinue) {
        & eza.exe --tree --level=$level --group-directories-first -I .git (_TermKit-EzaIconFlag) @rest
    }
    else {
        $target = if ($rest.Count -gt 0) { $rest[0] } else { "." }
        $depth = [Math]::Max(0, $level - 1)
        Get-ChildItem -LiteralPath $target -Depth $depth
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

# --- Interactive File Manager with Image Preview (y -> yazi, cd on quit) ---
function y {
    if (-not (Get-Command yazi.exe -ErrorAction SilentlyContinue)) {
        Write-Warning "yazi is not installed. Run 'termkit update -Full' or install yazi."
        return
    }
    if (-not $env:YAZI_FILE_ONE) {
        $fileExtra = @()
        $gitCmd = Get-Command git.exe -ErrorAction SilentlyContinue
        if ($gitCmd -and $gitCmd.Source) {
            $gitRoot = Split-Path -Parent (Split-Path -Parent $gitCmd.Source)
            if ($gitRoot) { $fileExtra += [IO.Path]::Combine($gitRoot, "usr\bin\file.exe") }
        }
        if ($env:ProgramFiles) { $fileExtra += [IO.Path]::Combine($env:ProgramFiles, "Git\usr\bin\file.exe") }
        if (${env:ProgramFiles(x86)}) { $fileExtra += [IO.Path]::Combine(${env:ProgramFiles(x86)}, "Git\usr\bin\file.exe") }
        if ($env:USERPROFILE) { $fileExtra += [IO.Path]::Combine($env:USERPROFILE, "scoop\apps\git\current\usr\bin\file.exe") }
        if ($env:SCOOP) { $fileExtra += [IO.Path]::Combine($env:SCOOP, "apps\git\current\usr\bin\file.exe") }
        if ($env:SCOOP_GLOBAL) { $fileExtra += [IO.Path]::Combine($env:SCOOP_GLOBAL, "apps\git\current\usr\bin\file.exe") }
        foreach ($cand in $fileExtra) {
            if ($cand -and [IO.File]::Exists($cand)) { $env:YAZI_FILE_ONE = $cand; break }
        }
        if (-not $env:YAZI_FILE_ONE) {
            $fc = Get-Command file.exe -ErrorAction SilentlyContinue
            if ($fc -and $fc.Source) { $env:YAZI_FILE_ONE = $fc.Source }
        }
    }
    $tmp = [System.IO.Path]::GetTempFileName()
    try {
        & yazi.exe @args --cwd-file="$tmp"
        $cwd = Get-Content -LiteralPath $tmp -Encoding UTF8 -Raw -ErrorAction SilentlyContinue
        if ($cwd) {
            $cwd = $cwd.Trim()
            if ($cwd -and $cwd -ne $PWD.Path) {
                Set-Location -LiteralPath ([System.IO.Path]::GetFullPath($cwd))
            }
        }
    }
    finally {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
}

# --- Open in System File Manager / Default App (fm [path]) ---
function fm {
    param([string]$Path = ".")
    Invoke-Item -LiteralPath $Path
}

# --- Navigation (.. [N], ...) ---
function .. {
    $n = 1
    if ($args.Count -gt 0) {
        $raw = [string]$args[0]
        if ($raw -match '^-?([1-9][0-9]*)$') { $n = [int]$Matches[1] }
        else { Write-Error "Usage: .. [levels]"; return }
    }
    $target = (@("..") * $n) -join "\"
    Set-Location $target
}
function ... { Set-Location ..\.. }

# --- Quick Utilities (mkcd, ff, ports) ---
function mkcd {
    param([Parameter(Mandatory = $true)][string]$Path)
    New-Item -ItemType Directory -Force -Path $Path | Out-Null
    Set-Location -LiteralPath $Path
}

function ff {
    param(
        [Parameter(Mandatory = $true)][string]$Pattern,
        [string]$Path = "."
    )
    if (Get-Command rg.exe -ErrorAction SilentlyContinue) {
        & rg.exe --files --hidden -g '!.git' -- $Path | & rg.exe -i -- $Pattern
    }
    else {
        Get-ChildItem -LiteralPath $Path -Recurse -Force -Filter "*$Pattern*" -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '[\\/]\.git([\\/]|$)' } |
            ForEach-Object { $_.FullName }
    }
}

function ports {
    param([string]$Filter)
    if (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue) {
        $rows = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
            Sort-Object LocalPort |
            Select-Object LocalAddress, LocalPort, OwningProcess, @{
                Name       = 'Process'
                Expression = { (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName }
            }
        if ($Filter) {
            $rows = $rows | Where-Object {
                ([string]$_.LocalPort -like "*$Filter*") -or
                ([string]$_.Process -like "*$Filter*") -or
                ([string]$_.LocalAddress -like "*$Filter*")
            }
        }
        $rows | Format-Table -AutoSize
    }
    else {
        $lines = & netstat.exe -ano | Select-String "LISTENING"
        if ($Filter) { $lines = $lines | Select-String -SimpleMatch $Filter }
        $lines
    }
}

# --- Git Inspection & TUI (gst, gd, gds, glog, lg) ---
function gst { & git status -sb @args }
function gd { & git diff @args }
function gds { & git diff --staged @args }
function glog {
    $n = 20
    $rest = @($args)
    if ($rest.Count -gt 0) {
        $first = [string]$rest[0]
        if ($first -match '^-?([1-9][0-9]*)$') {
            $n = [int]$Matches[1]
            $rest = if ($rest.Count -gt 1) { @($rest[1..($rest.Count - 1)]) } else { @() }
        }
        elseif ($first -eq '-n' -and $rest.Count -ge 2 -and ([string]$rest[1]) -match '^([1-9][0-9]*)$') {
            $n = [int]$Matches[1]
            $rest = if ($rest.Count -gt 2) { @($rest[2..($rest.Count - 1)]) } else { @() }
        }
    }
    & git log --oneline --graph --decorate -n $n @rest
}
function lg {
    if (-not (Get-Command lazygit.exe -ErrorAction SilentlyContinue)) {
        Write-Warning "lazygit is not installed. Run 'termkit update -Full' or install lazygit."
        return
    }
    & lazygit.exe @args
}

# --- Standard TermKit CLI (termkit --help [-cn] | status | mode | refresh | --version) ---
function _TermKit-HelpCn {
    @'
TermKit v2.0 - 轻量跨平台终端提效工具箱（系统原语 ls/cat/cd/rm/gc/gp/gl 未改动）

用法:
  termkit --help [-cn]              查看速查表（加 -cn 显示中文说明）
  termkit status                    查看当前终端、模式、生效配置及工具状态
  termkit bench [次数]              全方位启动与提示符延迟体检（默认测 3 次）
  termkit clean [backups|restore]   交互式清理旧 Profile 钩子；加 backups [all] 清理多余备份文件
  termkit mode <auto|plain|nf2|nf3> 切换当前终端窗口图标模式（auto 无字体自动切 ASCII）
  termkit font [list|nf3|nf2|reset] 按需安装 Nerd Font v3/v2（默认不装，免管理员）
  termkit theme [list|<主题>|install-all|reset] 切换/导入/还原 Windows Terminal 主题
  termkit update [-Full]            手动拉取最新配置（默认仅更配置，加 -Full 同步工具）
  termkit refresh                   清理缓存的 Shell 初始化脚本（下次开壳自动重建）
  termkit --version                 查看版本

快捷命令:
  查看与列表
    l  [路径]          紧凑横向多列网格              (eza -> Format-Wide)
    ll [路径]          详情列表（不含隐藏文件）      (eza -> Get-ChildItem)
    la [路径]          详情列表（包含隐藏文件）      (eza -> Get-ChildItem -Force)
    lt [-N] [路径]     目录树（默认 2 层，如 lt -3） (eza -> Get-ChildItem -Depth)
    bcat <文件>        语法高亮查看（无边框易复制）  (bat -> Get-Content)
    y  [路径]          交互式文件管理器（支持看图）  (yazi，按 q 退出并切目录)
    fm [路径]          用系统资源管理器打开当前目录  (Explorer / 默认程序)

  导航与搜索
    .. [N] / ...       向上跳 1 或 N 级 / 上 2 级    (如 .. 3)
    z / zi             智能目录跳转 / 交互选择目录   (zoxide)
    Ctrl+R             模糊搜索历史命令              (fzf)
    mkcd <目录>        创建目录并立即进入
    ff <词> [目录]     按文件名递归查找              (rg -> Get-ChildItem -Recurse)
    ports [过滤词]     查监听 TCP 端口（如 ports 3000）(Get-NetTCPConnection / netstat)
    btm / jq           系统性能监控 TUI / JSON 处理  (bottom / jq)
    fastfetch          系统软硬件信息概览（按需手动）(0 登录刷屏开销)

  Git（只读查询 + TUI）
    gst                git status -sb
    gd / gds           git diff / --staged（装 delta 后自动高亮）
    glog [-N]          紧凑提交图（默认 20 条，如 glog -5）
    lg                 交互式 Git TUI                (lazygit)

终端配色主题（Windows Terminal，按需手动，实时生效）:
  termkit theme list                列出全部内置主题
  termkit theme <主题ID>            一键应用主题（如 termkit theme tokyo-night）
  termkit theme install-all         写入全部 9 套主题到 WT 下拉列表自由切换
  termkit theme reset               一键还原回应用主题前的 WT 配置
  内置主题: tokyo-night | termius-dark | aura | one-dark | one-light
            github-dark | github-light | catppuccin-mocha | kanagawa | glass(毛玻璃)

字体管理（按需手动，无字体时 auto 自动降级为纯 ASCII）:
  termkit font list                 查看本机字体及 WT 字体配置状态
  termkit font nf3                  安装 JetBrainsMono Nerd Font v3 并自动写入 WT（推荐，~9.5 MB）
  termkit font nf2                  安装 JetBrainsMono Nerd Font v2 并自动写入 WT（经典 BMP，~9.3 MB）
  termkit font reset                卸载 TermKit 管理的字体并还原 WT 字体配置

卸载与一键还原:
  .\install-windows.ps1 -Uninstall
'@
}

function termkit {
    $cfgHome = Join-Path $HOME ".config"
    $tkEzaDir = Join-Path $cfgHome "termkit\eza"
    $cmd = if ($args.Count -gt 0) { [string]$args[0] } else { "help" }
    $arg2 = if ($args.Count -gt 1) { [string]$args[1] } else { "" }
    switch ($cmd) {
        { $_ -in @("-cn", "--cn", "--help-cn", "help-cn") } {
            _TermKit-HelpCn
        }
        { $_ -in @("", "-h", "--help", "help") } {
            if ($arg2 -in @("-cn", "--cn", "cn")) {
                _TermKit-HelpCn
                return
            }
            @'
TermKit v2.0 - Cross-platform terminal toolkit (ls/cat/cd/rm/gc/gp/gl are untouched)

Usage:
  termkit --help [-cn]              Show this quick reference (add -cn for Chinese)
  termkit status                    Show active config & tool status
  termkit bench [N]                 Benchmark shell startup, prompt render & slow profile lines
  termkit clean [backups|restore]   Interactive profile cleaner; 'clean backups [all]' prunes *.bak-*
  termkit mode <auto|plain|nf2|nf3> Switch icon mode (auto falls back to ASCII if no NF)
  termkit font [list|nf3|nf2|reset] Opt-in Nerd Font v3/v2 installer (user-local)
  termkit theme [list|<id>|install-all|reset]   Apply/install/reset Windows Terminal theme
  termkit update [-Full]            Manually pull latest TermKit configs (-Full checks tools)
  termkit refresh                   Clear cached shell init scripts
  termkit --version                 Show TermKit version

Shortcuts:
  View & List
    l  [path]          Compact horizontal grid list      (eza -> Format-Wide)
    ll [path]          Long list with sizes & git status (eza -> Get-ChildItem)
    la [path]          Long list including hidden files  (eza -> Get-ChildItem -Force)
    lt [-N] [path]     Directory tree (default 2, e.g. lt -3) (eza -> Get-ChildItem -Depth)
    bcat <file>        Syntax-highlighted copy-safe view (bat -> Get-Content)
    y  [path]          Interactive file & image manager  (yazi, cd on quit)
    fm [path]          Open path in Windows Explorer     (Invoke-Item)

  Navigation & Search
    .. [N] / ...       Up 1 or N dirs / up 2 dirs    (e.g. .. 3)
    z / zi             Smart directory jump / interactive picker (zoxide)
    Ctrl+R             Fuzzy command history search              (fzf)
    mkcd <dir>         Create directory and cd into it
    ff <pat> [dir]     Fast filename search (rg -> Get-ChildItem -Recurse)
    ports [filter]     List listening TCP ports (e.g. ports 3000)
    btm / jq           System monitor TUI / JSON processor (bottom / jq)
    fastfetch          System hardware/OS summary (on-demand, never on login)

  Git (read-only + TUI)
    gst                git status -sb
    gd / gds           git diff / --staged (auto-highlighted by delta)
    glog [-N]          Compact graph log (default 20, e.g. glog -5)
    lg                 Interactive Git TUI (lazygit)

Terminal Themes (Windows Terminal, opt-in, live reload):
  termkit theme list                List all built-in themes
  termkit theme <id>                Apply theme now (e.g. termkit theme tokyo-night)
  termkit theme install-all         Install all 9 schemes into WT appearance picker
  termkit theme reset               Restore previous WT settings.json
  Themes: tokyo-night | termius-dark | aura | one-dark | one-light
          github-dark | github-light | catppuccin-mocha | kanagawa | glass(Acrylic)

Nerd Font Manager (opt-in; auto falls back to ASCII when no Nerd Font found):
  termkit font list                 Check detected Nerd Font & WT font status
  termkit font nf3                  Install JetBrainsMono Nerd Font v3 & set WT font (~9.5 MB)
  termkit font nf2                  Install JetBrainsMono Nerd Font v2 & set WT font (~9.3 MB)
  termkit font reset                Remove TermKit-managed fonts & reset WT font

Uninstall / Restore:
  .\install-windows.ps1 -Uninstall
'@
        }
        { $_ -in @("-v", "--version", "version") } {
            Write-Output "termkit 2.0.0"
        }
        "status" {
            $activeCfg = if ($env:STARSHIP_CONFIG) { $env:STARSHIP_CONFIG } else { Join-Path $cfgHome "starship.toml" }
            $mode = if ($env:TERMKIT_AUTO_PLAIN -eq "1") { "plain-ascii (auto: no Nerd Font; run 'termkit font nf3')" } elseif ($env:TERMKIT_PLAIN -eq "1") { "plain-ascii" } elseif ($env:EZA_CONFIG_DIR -eq $tkEzaDir) { "nf2 (universal)" } else { "nf3 (native)" }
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
                    @("rg", "rg.exe"),
                    @("yazi", "yazi.exe"),
                    @("lazygit", "lazygit.exe"),
                    @("delta", "delta.exe"),
                    @("btm", "btm.exe"),
                    @("jq", "jq.exe"),
                    @("fastfetch", "fastfetch.exe")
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
                    Write-Output "  auto   Auto-route by terminal & installed Nerd Font (falls back to ASCII if none)"
                    Write-Output "  plain  Pure ASCII (no icons) for current window"
                    Write-Output "  nf2    Universal Nerd Font v2/v3 BMP icons for current window"
                    Write-Output "  nf3    Native eza Nerd Font v3 icons for current window"
                }
                "auto" {
                    Remove-Item Env:TERMKIT_PLAIN, Env:TERMKIT_AUTO_PLAIN, Env:EZA_CONFIG_DIR -ErrorAction SilentlyContinue
                    $detected = "nf2"
                    $fontScript = Join-Path $cfgHome "termkit\font.ps1"
                    if (Test-Path -LiteralPath $fontScript) {
                        $det = (& $fontScript -Action "detect-mode" 2>$null | Select-Object -First 1)
                        if ($det) { $detected = $det }
                    }
                    if ($detected -in @("plain", "auto-plain")) {
                        if ($detected -eq "auto-plain") { $env:TERMKIT_AUTO_PLAIN = "1" }
                        Remove-Item Env:EZA_ICONS_AUTO -ErrorAction SilentlyContinue
                        $plainCfg = Join-Path $cfgHome "starship.plain.toml"
                        if (Test-Path -LiteralPath $plainCfg) { $env:STARSHIP_CONFIG = $plainCfg }
                        Write-Output "TermKit mode -> auto (plain-ascii: no Nerd Font detected; run 'termkit font nf3' or 'termkit font nf2')"
                    }
                    elseif ($detected -eq "nf3") {
                        $env:STARSHIP_CONFIG = Join-Path $cfgHome "starship.toml"
                        Write-Output "TermKit mode -> auto (nf3 native)"
                    }
                    else {
                        $env:STARSHIP_CONFIG = Join-Path $cfgHome "starship.toml"
                        $userTheme = Join-Path $cfgHome "eza\theme.yml"
                        if (-not (Test-Path -LiteralPath $userTheme) -and (Test-Path -LiteralPath (Join-Path $tkEzaDir "theme.yml"))) {
                            $env:EZA_CONFIG_DIR = $tkEzaDir
                        }
                        Write-Output "TermKit mode -> auto (nf2 universal)"
                    }
                }
                { $_ -in @("plain", "ascii") } {
                    $env:TERMKIT_PLAIN = "1"
                    Remove-Item Env:TERMKIT_AUTO_PLAIN, Env:EZA_ICONS_AUTO -ErrorAction SilentlyContinue
                    $plainCfg = Join-Path $cfgHome "starship.plain.toml"
                    if (Test-Path -LiteralPath $plainCfg) { $env:STARSHIP_CONFIG = $plainCfg }
                    Write-Output "TermKit mode -> plain-ascii (current window)"
                }
                { $_ -in @("nf2", "v2") } {
                    Remove-Item Env:TERMKIT_PLAIN, Env:TERMKIT_AUTO_PLAIN -ErrorAction SilentlyContinue
                    $env:STARSHIP_CONFIG = Join-Path $cfgHome "starship.toml"
                    if (Test-Path -LiteralPath (Join-Path $tkEzaDir "theme.yml")) { $env:EZA_CONFIG_DIR = $tkEzaDir }
                    Write-Output "TermKit mode -> nf2 universal (current window)"
                    $s2 = "  Sample(v2): $([char]0xE795) shell  $([char]0xF084) key  $([char]0xF308) docker  $([char]0xF07B) dir"
                    Write-Output $s2
                }
                { $_ -in @("nf3", "v3") } {
                    Remove-Item Env:TERMKIT_PLAIN, Env:TERMKIT_AUTO_PLAIN, Env:EZA_CONFIG_DIR -ErrorAction SilentlyContinue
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
        "font" {
            $fontScript = Join-Path $cfgHome "termkit\font.ps1"
            if (Test-Path -LiteralPath $fontScript) {
                $target = if ($arg2) { $arg2 } else { "list" }
                & $fontScript -Action $target
                if ($target -in @("nf3", "v3", "3", "jetbrains-nf3")) { termkit mode nf3 }
                elseif ($target -in @("nf2", "v2", "2", "jetbrains-nf2")) { termkit mode nf2 }
                elseif ($target -in @("reset", "restore", "uninstall", "remove")) { termkit mode auto }
            }
            else {
                Write-Error "termkit font: font.ps1 not found. Run 'termkit update'."
            }
        }
        "theme" {
            $themeScript = Join-Path $cfgHome "termkit\theme.ps1"
            if (Test-Path -LiteralPath $themeScript) {
                $target = if ($arg2) { $arg2 } else { "list" }
                & $themeScript -Action $target
            }
            else {
                Write-Error "termkit theme: theme.ps1 not found. Run 'termkit update'."
            }
        }
        "update" {
            $repo = if ($env:TERMKIT_REPO) { $env:TERMKIT_REPO } else { "zaynlee-Z/termkit" }
            $branch = if ($env:TERMKIT_BRANCH) { $env:TERMKIT_BRANCH } else { "main" }
            $url = "https://raw.githubusercontent.com/$repo/$branch/install-windows.ps1"
            $tmpPs1 = Join-Path ([IO.Path]::GetTempPath()) "termkit-update-$PID.ps1"
            try {
                if ($PSVersionTable.PSVersion.Major -lt 7) {
                    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
                }
                $downloaded = $false
                $lastErr = $null
                for ($attempt = 1; $attempt -le 3; $attempt++) {
                    try {
                        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmpPs1 -TimeoutSec 20
                        $downloaded = $true
                        break
                    }
                    catch {
                        $lastErr = $_
                        Remove-Item -LiteralPath $tmpPs1 -Force -ErrorAction SilentlyContinue
                        if ($attempt -lt 3) {
                            Write-Warning "Download retry $attempt/3 failed: $($_.Exception.Message)"
                            Start-Sleep -Seconds $attempt
                        }
                    }
                }
                if (-not $downloaded) { throw $lastErr }
                if ($arg2 -in @("-Full", "--full", "full")) {
                    & $tmpPs1
                }
                else {
                    & $tmpPs1 -NoInstall
                }
            }
            finally {
                Remove-Item -LiteralPath $tmpPs1 -Force -ErrorAction SilentlyContinue
            }
            $aliasFile = Join-Path $cfgHome "termkit\aliases.ps1"
            if (Test-Path -LiteralPath $aliasFile) { . $aliasFile }
            Write-Output "Reloaded aliases in current window (reopen pwsh if prompt/init changed)."
        }
        "clean" {
            $cleanScript = Join-Path $cfgHome "termkit\clean.ps1"
            if (Test-Path -LiteralPath $cleanScript) {
                $arg3 = if ($args.Count -gt 2) { [string]$args[2] } else { "" }
                & $cleanScript -Action $arg2 -SubArg $arg3
            }
            else {
                Write-Error "termkit clean: clean.ps1 not found. Run 'termkit update'."
            }
        }
        "bench" {
            $benchScript = Join-Path $cfgHome "termkit\bench.ps1"
            if (Test-Path -LiteralPath $benchScript) {
                $runs = if ($arg2 -match '^[1-9][0-9]*$') { [int]$arg2 } else { 3 }
                & $benchScript -Runs $runs
            }
            else {
                Write-Error "termkit bench: bench.ps1 not found. Run 'termkit update'."
            }
        }
        "refresh" {
            $cacheDir = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "termkit\cache" } else { Join-Path $HOME ".cache\termkit\init" }
            if (Test-Path -LiteralPath $cacheDir) {
                Remove-Item -LiteralPath $cacheDir -Recurse -Force
            }
            $builder = Join-Path $cfgHome "termkit\build-cache.ps1"
            if (Test-Path -LiteralPath $builder) {
                & $builder
                Write-Output "Rebuilt TermKit PowerShell bundle ($cacheDir\bundle.ps1)."
            }
            else {
                Write-Output "Cleared TermKit init cache ($cacheDir). Reopen terminal to rebuild."
            }
        }
        default {
            Write-Error "termkit: unknown subcommand '$cmd'. Run 'termkit --help'."
        }
    }
}
