# TermKit curated aliases & helpers for Fish (3.x / 4.x).
# Rule: NEVER override system primitives (ls, cat, cd, rm, grep, find) or Fish builtins (path).

function _termkit_eza_icon_flag
    set -l cfg_home "$HOME/.config"
    if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
        set cfg_home "$XDG_CONFIG_HOME"
    end
    if test "$TERMKIT_PLAIN" = "1"; or test "$TERMKIT_AUTO_PLAIN" = "1"; or test "$TERM_PROGRAM" = "Apple_Terminal"; or test "$TERM" = "linux"; or test "$STARSHIP_CONFIG" = "$cfg_home/starship.plain.toml"
        echo "--icons=never"
    else
        echo "--icons=auto"
    end
end

function _termkit_eza
    if test (_termkit_eza_icon_flag) = "--icons=never"
        env -u EZA_ICONS_AUTO eza --icons=never $argv
    else
        eza --icons=auto $argv
    end
end

# --- Listing & Viewing (l, ll, la, lt, bcat) ---
function l --description "Compact horizontal grid list (eza -> ls -C)"
    if type -q eza
        _termkit_eza --group-directories-first $argv
    else if test (uname -s) = "Darwin"
        command ls -CG $argv
    else
        command ls -CF --color=auto $argv
    end
end

function ll --description "Long directory list (eza -> ls)"
    if type -q eza
        _termkit_eza -lh --group-directories-first --git $argv
    else if test (uname -s) = "Darwin"
        command ls -lhG $argv
    else
        command ls -lh --color=auto $argv
    end
end

function la --description "Long directory list with hidden files (eza -> ls -A)"
    if type -q eza
        _termkit_eza -lah --group-directories-first --git $argv
    else if test (uname -s) = "Darwin"
        command ls -lAhG $argv
    else
        command ls -lAh --color=auto $argv
    end
end

function lt --description "Directory tree (default 2 levels; supports lt -3 / lt 3)"
    set -l level 2
    set -l rest $argv
    if test (count $rest) -gt 0
        if string match -qr '^-[1-9][0-9]*$' -- $rest[1]
            set level (string sub -s 2 -- $rest[1])
            set rest $rest[2..-1]
        else if string match -qr '^[1-9][0-9]*$' -- $rest[1]
            set level $rest[1]
            set rest $rest[2..-1]
        else if test "$rest[1]" = "-L"; and test (count $rest) -ge 2
            set level $rest[2]
            set rest $rest[3..-1]
        end
    end
    if type -q eza
        _termkit_eza --tree --level=$level --group-directories-first -I .git $rest
    else if type -q tree
        tree -L $level -I .git $rest
    else
        set -l target "."
        if test (count $rest) -gt 0
            set target $rest[1]
        end
        command find $target -maxdepth $level -not -path '*/.*'
    end
end

function bcat --description "Syntax-highlighted copy-safe file viewer (bat/batcat -> cat)"
    if type -q bat
        bat --paging=auto --style=changes,header $argv
    else if type -q batcat
        batcat --paging=auto --style=changes,header $argv
    else
        command cat $argv
    end
end

if not type -q bat; and type -q batcat
    function bat --wraps=batcat --description "Shim bat -> batcat"
        batcat $argv
    end
end

# --- Interactive File Manager with Image Preview (y -> yazi, cd on quit) ---
function y --description "Interactive file & image manager (yazi, cd on quit)"
    if not type -q yazi
        echo "yazi is not installed. Run 'termkit update --full' or install yazi." >&2
        return 1
    end
    set -l tmp_dir "/tmp"
    if set -q TMPDIR; and test -n "$TMPDIR"
        set tmp_dir "$TMPDIR"
    end
    set -l tmp (mktemp "$tmp_dir/yazi-cwd.XXXXXX")
    yazi $argv --cwd-file="$tmp"
    if set -l cwd (command cat -- "$tmp" 2>/dev/null); and test -n "$cwd"; and test "$cwd" != "$PWD"
        builtin cd -- "$cwd"
    end
    rm -f -- "$tmp"
end

# --- Open in System File Manager / Default App (fm [path]) ---
function fm --description "Open path in system file manager (Finder / Explorer / xdg-open)"
    set -l target "."
    if test (count $argv) -gt 0
        set target $argv[1]
    end
    set -l os_name (uname -s 2>/dev/null)
    if test "$os_name" = "Darwin"
        open "$target"
    else if test "$os_name" = "Linux"; and grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; and type -q explorer.exe; and type -q wslpath
        explorer.exe (wslpath -w "$target") >/dev/null 2>&1; or true
    else if type -q xdg-open
        nohup xdg-open "$target" >/dev/null 2>&1 &
    else
        echo "fm: no GUI file manager available in this session." >&2
        return 1
    end
end

# --- Navigation (.. [N], ...) ---
function .. --description "Go up 1 or N directories (e.g. .. 3)"
    set -l n 1
    if test (count $argv) -gt 0
        if string match -qr '^-[1-9][0-9]*$' -- $argv[1]
            set n (string sub -s 2 -- $argv[1])
        else if string match -qr '^[1-9][0-9]*$' -- $argv[1]
            set n $argv[1]
        else
            echo "Usage: .. [levels]" >&2
            return 1
        end
    end
    set -l target ".."
    set -l i 1
    while test $i -lt $n
        set target "$target/.."
        set i (math $i + 1)
    end
    cd "$target"
end

function ... --description "Go up 2 directories"
    cd ../..
end

# --- Quick Utilities (mkcd, ff, ports) ---
function mkcd --description "Create directory and cd into it"
    if test (count $argv) -eq 0
        echo "Usage: mkcd <dir>" >&2
        return 1
    end
    mkdir -p -- $argv[1]; and cd -- $argv[1]
end

function ff --description "Fast filename search (ff <pattern> [dir])"
    if test (count $argv) -eq 0
        echo "Usage: ff <name-pattern> [dir]" >&2
        return 1
    end
    set -l pattern $argv[1]
    set -l dir "."
    if test (count $argv) -gt 1
        set dir $argv[2]
    end
    if type -q rg
        rg --files --hidden -g '!.git' -- "$dir" | rg -i -- "$pattern"
    else
        command find "$dir" -not -path '*/.git/*' -iname "*$pattern*" 2>/dev/null
    end
end

function ports --description "List listening TCP ports (optional filter)"
    set -l out ""
    if test (uname -s) = "Darwin"
        set out (lsof -iTCP -sTCP:LISTEN -P -n | string collect)
    else if type -q ss
        set out (ss -tulpn | string collect)
    else if type -q netstat
        set out (netstat -tulpn | string collect)
    else
        echo "ports: neither ss, lsof, nor netstat is available" >&2
        return 1
    end
    if test (count $argv) -eq 0
        printf '%s\n' "$out"
    else
        set -l q (string lower -- $argv[1])
        printf '%s\n' "$out" | awk -v q="$q" 'NR == 1 || index(tolower($0), q) > 0'
    end
end

# --- Git Inspection & TUI (gst, gd, gds, glog, lg) ---
function gst --wraps="git status" --description "git status -sb"
    git status -sb $argv
end

function gd --wraps="git diff" --description "git diff"
    git diff $argv
end

function gds --wraps="git diff" --description "git diff --staged"
    git diff --staged $argv
end

function glog --wraps="git log" --description "Compact graph log (default 20, e.g. glog -5)"
    set -l n 20
    set -l rest $argv
    if test (count $rest) -gt 0
        if string match -qr '^-[1-9][0-9]*$' -- $rest[1]
            set n (string sub -s 2 -- $rest[1])
            set rest $rest[2..-1]
        else if string match -qr '^[1-9][0-9]*$' -- $rest[1]
            set n $rest[1]
            set rest $rest[2..-1]
        else if test "$rest[1]" = "-n"; and test (count $rest) -ge 2
            set n $rest[2]
            set rest $rest[3..-1]
        end
    end
    git log --oneline --graph --decorate -n $n $rest
end

function lg --wraps="lazygit" --description "Interactive Git TUI (lazygit)"
    if not type -q lazygit
        echo "lazygit is not installed. Run 'termkit update --full' or install lazygit." >&2
        return 1
    end
    lazygit $argv
end

# --- Standard TermKit CLI (termkit --help [-cn] | status | mode | refresh | --version) ---
function _termkit_help_cn
    echo "TermKit v2.0 — 轻量跨平台终端提效工具箱（系统原语 ls/cat/cd/rm/grep/find 未改动）"
    echo ""
    echo "用法:"
    echo "  termkit --help [-cn]              查看速查表（加 -cn 显示中文说明）"
    echo "  termkit status                    查看当前终端、模式、生效配置及工具状态"
    echo "  termkit bench [次数]              全方位启动与提示符延迟体检（默认测 3 次）"
    echo "  termkit clean [backups|restore]   交互式清理旧 rc 钩子；加 backups [all] 清理多余备份文件"
    echo "  termkit mode <auto|plain|nf2|nf3> 切换当前终端窗口图标模式（auto 无字体自动切 ASCII）"
    echo "  termkit font [list|nf3|nf2|reset] 按需安装 Nerd Font v3/v2（默认不装，免 root）"
    echo "  termkit theme [list|<主题>|install-all|reset] 切换/导入/还原 Ghostty 配色主题"
    echo "  termkit update [--full]           手动拉取最新配置（默认仅更配置，加 --full 同步工具）"
    echo "  termkit refresh                   清理缓存的 Shell 初始化脚本（下次开壳自动重建）"
    echo "  termkit --version                 查看版本"
    echo ""
    echo "快捷命令:"
    echo "  查看与列表"
    echo "    l  [路径]          紧凑横向多列网格              (eza -> ls -C)"
    echo "    ll [路径]          详情列表（不含隐藏文件）      (eza -> ls -lh)"
    echo "    la [路径]          详情列表（包含隐藏文件）      (eza -> ls -lAh)"
    echo "    lt [-N] [路径]     目录树（默认 2 层，如 lt -3） (eza -> tree -> find)"
    echo "    bcat <文件>        语法高亮查看（无边框易复制）  (bat/batcat -> cat)"
    echo "    y  [路径]          交互式文件管理器（支持看图）  (yazi，按 q 退出并切目录)"
    echo "    fm [路径]          用系统文件管理器打开当前目录  (Finder / Explorer / xdg-open)"
    echo ""
    echo "  导航与搜索"
    echo "    .. [N] / ...       向上跳 1 或 N 级 / 上 2 级    (如 .. 3)"
    echo "    z / zi             智能目录跳转 / 交互选择目录   (zoxide)"
    echo "    Ctrl+R / Ctrl+T    模糊搜索历史命令 / 模糊选文件 (fzf)"
    echo "    mkcd <目录>        创建目录并立即进入"
    echo "    ff <词> [目录]     按文件名递归查找              (rg -> find)"
    echo "    ports [过滤词]     查监听 TCP 端口（如 ports 3000）(lsof / ss / netstat)"
    echo "    btm / jq           系统性能监控 TUI / JSON 处理  (bottom / jq)"
    echo "    fastfetch          系统软硬件信息概览（按需手动）(0 登录刷屏开销)"
    echo ""
    echo "  Git（只读查询 + TUI）"
    echo "    gst                git status -sb"
    echo "    gd / gds           git diff / --staged（装 delta 后自动高亮）"
    echo "    glog [-N]          紧凑提交图（默认 20 条，如 glog -5）"
    echo "    lg                 交互式 Git TUI                (lazygit)"
    echo ""
    echo "终端配色主题（Ghostty，按需手动，不改默认安装）:"
    echo "  termkit theme list                列出全部内置主题"
    echo "  termkit theme <主题ID>            一键应用主题（如 termkit theme tokyo-night）"
    echo "  termkit theme install-all         写入全部 9 套主题文件供自由切换"
    echo "  termkit theme reset               一键还原回应用主题前的配置"
    echo "  内置主题: tokyo-night | termius-dark | aura | one-dark | one-light"
    echo "            github-dark | github-light | catppuccin-mocha | kanagawa | macos-glass(macOS原生玻璃)"
    echo ""
    echo "字体管理（按需手动，无字体时 auto 自动降级为纯 ASCII）:"
    echo "  termkit font list                 查看本机字体检测状态与可选版本"
    echo "  termkit font nf3                  安装 JetBrainsMono Nerd Font v3（推荐，~9.5 MB）"
    echo "  termkit font nf2                  安装 JetBrainsMono Nerd Font v2（经典 BMP，~9.3 MB）"
    echo "  termkit font reset                卸载 TermKit 管理的字体并还原配置"
    echo ""
    echo "卸载与一键还原:"
    echo "  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall"
end

function termkit --description "TermKit CLI help, status, mode switching, and cache management"
    set -l cfg_home "$HOME/.config"
    if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
        set cfg_home "$XDG_CONFIG_HOME"
    end
    set -l cmd "help"
    if test (count $argv) -gt 0
        set cmd $argv[1]
    end
    switch $cmd
        case -cn --cn --help-cn help-cn
            _termkit_help_cn
        case "" -h --help help
            if test (count $argv) -gt 1; and contains -- $argv[2] -cn --cn cn
                _termkit_help_cn
                return 0
            end
            echo "TermKit v2.0 — Cross-platform terminal toolkit (ls/cat/cd/rm/grep/find are untouched)"
            echo ""
            echo "Usage:"
            echo "  termkit --help [-cn]              Show this quick reference (add -cn for Chinese)"
            echo "  termkit status                    Show terminal mode, active config & tool status"
            echo "  termkit bench [N]                 Benchmark shell startup, prompt render & slow rc hooks"
            echo "  termkit clean [backups|restore]   Interactive rc cleaner; 'clean backups [all]' prunes *.bak-*"
            echo "  termkit mode <auto|plain|nf2|nf3> Switch icon mode (auto falls back to ASCII if no NF)"
            echo "  termkit font [list|nf3|nf2|reset] Opt-in Nerd Font v3/v2 installer (user-local)"
            echo "  termkit theme [list|<id>|install-all|reset]   Apply/install/reset Ghostty theme"
            echo "  termkit update [--full]           Manually pull latest TermKit configs (--full checks tools)"
            echo "  termkit refresh                   Clear cached shell init scripts"
            echo "  termkit --version                 Show TermKit version"
            echo ""
            echo "Shortcuts:"
            echo "  View & List"
            echo "    l  [path]          Compact horizontal grid list      (eza -> ls -C)"
            echo "    ll [path]          Long list with sizes & git status (eza -> ls)"
            echo "    la [path]          Long list including hidden files  (eza -> ls -A)"
            echo "    lt [-N] [path]     Directory tree (default 2, e.g. lt -3) (eza -> tree -> find)"
            echo "    bcat <file>        Syntax-highlighted copy-safe view (bat/batcat -> cat)"
            echo "    y  [path]          Interactive file & image manager  (yazi, cd on quit)"
            echo "    fm [path]          Open path in system file manager  (Finder / Explorer / xdg-open)"
            echo ""
            echo "  Navigation & Search"
            echo "    .. [N] / ...       Up 1 or N dirs / up 2 dirs    (e.g. .. 3)"
            echo "    z / zi             Smart directory jump / interactive picker (zoxide)"
            echo "    Ctrl+R / Ctrl+T    Fuzzy command history / file finder       (fzf)"
            echo "    mkcd <dir>         Create directory and cd into it"
            echo "    ff <pat> [dir]     Fast filename search (rg -> find)"
            echo "    ports [filter]     List listening TCP ports (e.g. ports 3000)"
            echo "    btm / jq           System monitor TUI / JSON processor (bottom / jq)"
            echo "    fastfetch          System hardware/OS summary (on-demand, never on login)"
            echo ""
            echo "  Git (read-only + TUI)"
            echo "    gst                git status -sb"
            echo "    gd / gds           git diff / --staged (auto-highlighted by delta)"
            echo "    glog [-N]          Compact graph log (default 20, e.g. glog -5)"
            echo "    lg                 Interactive Git TUI (lazygit)"
            echo ""
            echo "Terminal Themes (Ghostty, opt-in):"
            echo "  termkit theme list                List all built-in themes"
            echo "  termkit theme <id>                Apply theme now (e.g. termkit theme tokyo-night)"
            echo "  termkit theme install-all         Install all 9 theme files for switching"
            echo "  termkit theme reset               Restore previous Ghostty config"
            echo "  Themes: tokyo-night | termius-dark | aura | one-dark | one-light"
            echo "          github-dark | github-light | catppuccin-mocha | kanagawa | macos-glass(macOS)"
            echo ""
            echo "Nerd Font Manager (opt-in; auto falls back to ASCII when no Nerd Font found):"
            echo "  termkit font list                 Check detected Nerd Font status & options"
            echo "  termkit font nf3                  Install JetBrainsMono Nerd Font v3 (~9.5 MB)"
            echo "  termkit font nf2                  Install JetBrainsMono Nerd Font v2 (~9.3 MB)"
            echo "  termkit font reset                Remove TermKit-managed fonts & restore config"
            echo ""
            echo "Uninstall / Restore:"
            echo "  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall"
        case -v --version version
            echo "termkit 2.0.0"
        case status
            set -l active_cfg "$cfg_home/starship.toml"
            if set -q STARSHIP_CONFIG; and test -n "$STARSHIP_CONFIG"
                set active_cfg "$STARSHIP_CONFIG"
            end
            set -l mode "nf3 (native)"
            if test "$TERMKIT_AUTO_PLAIN" = "1"
                set mode "plain-ascii (auto: no Nerd Font; run 'termkit font nf3')"
            else if test (_termkit_eza_icon_flag) = "--icons=never"
                set mode "plain-ascii"
            else if test "$EZA_CONFIG_DIR" = "$cfg_home/termkit/eza"
                set mode "nf2 (universal)"
            end
            echo "TermKit Status"
            echo "  Terminal : $TERM_PROGRAM (TERM=$TERM)"
            echo "  Mode     : $mode"
            echo "  Config   : $active_cfg"
            set -l line ""
            for t in starship fzf zoxide eza bat rg yazi lazygit delta btm jq fastfetch
                if type -q $t
                    set line "$line $t:ok"
                else if test "$t" = "bat"; and type -q batcat
                    set line "$line bat:ok(batcat)"
                else
                    set line "$line $t:fallback"
                end
            end
            echo "  Tools    :$line"
        case mode
            set -l target ""
            if test (count $argv) -gt 1
                set target $argv[2]
            end
            switch $target
                case ""
                    echo "Usage: termkit mode <auto|plain|nf2|nf3>"
                    echo "  auto   Auto-route by terminal & installed Nerd Font (falls back to ASCII if none)"
                    echo "  plain  Pure ASCII (no icons) for current window"
                    echo "  nf2    Universal Nerd Font v2/v3 BMP icons for current window"
                    echo "  nf3    Native eza Nerd Font v3 icons for current window"
                case auto
                    set -e TERMKIT_PLAIN TERMKIT_AUTO_PLAIN STARSHIP_CONFIG EZA_CONFIG_DIR
                    if test "$TERM_PROGRAM" = "Apple_Terminal"; or test "$TERM" = "linux"
                        set -e EZA_ICONS_AUTO
                        if test -f "$cfg_home/starship.plain.toml"
                            set -gx STARSHIP_CONFIG "$cfg_home/starship.plain.toml"
                        end
                        echo "TermKit mode -> auto (plain-ascii)"
                    else if test "$TERM_PROGRAM" = "ghostty"; or test "$TERM_PROGRAM" = "WezTerm"
                        echo "TermKit mode -> auto (nf3 native for $TERM_PROGRAM)"
                    else if test "$TERM_PROGRAM" = "Termius"; or set -q SSH_CONNECTION; or set -q SSH_TTY
                        if not test -f "$cfg_home/eza/theme.yml"; and test -f "$cfg_home/termkit/eza/theme.yml"
                            set -gx EZA_CONFIG_DIR "$cfg_home/termkit/eza"
                        end
                        echo "TermKit mode -> auto (nf2 universal)"
                    else
                        set -l detected "nf2"
                        if test -r "$cfg_home/termkit/font.sh"
                            set detected (bash "$cfg_home/termkit/font.sh" detect 2>/dev/null; or echo nf2)
                        end
                        set -l saved ""
                        if test -r "$cfg_home/termkit/font.state"
                            read -l saved < "$cfg_home/termkit/font.state"
                        end
                        if test "$detected" = "none"
                            set -gx TERMKIT_AUTO_PLAIN 1
                            set -e EZA_ICONS_AUTO
                            if test -f "$cfg_home/starship.plain.toml"
                                set -gx STARSHIP_CONFIG "$cfg_home/starship.plain.toml"
                            end
                            echo "TermKit mode -> auto (plain-ascii: no Nerd Font detected; run 'termkit font nf3' or 'termkit font nf2')"
                        else if test "$detected" = "nf3"; and test "$saved" = "nf3"
                            echo "TermKit mode -> auto (nf3 native)"
                        else
                            if not test -f "$cfg_home/eza/theme.yml"; and test -f "$cfg_home/termkit/eza/theme.yml"
                                set -gx EZA_CONFIG_DIR "$cfg_home/termkit/eza"
                            end
                            echo "TermKit mode -> auto (nf2 universal)"
                        end
                    end
                case plain ascii
                    set -gx TERMKIT_PLAIN 1
                    set -e TERMKIT_AUTO_PLAIN EZA_ICONS_AUTO
                    if test -f "$cfg_home/starship.plain.toml"
                        set -gx STARSHIP_CONFIG "$cfg_home/starship.plain.toml"
                    end
                    echo "TermKit mode -> plain-ascii (current window)"
                case nf2 v2
                    set -e TERMKIT_PLAIN TERMKIT_AUTO_PLAIN
                    set -gx STARSHIP_CONFIG "$cfg_home/starship.toml"
                    if test -f "$cfg_home/termkit/eza/theme.yml"
                        set -gx EZA_CONFIG_DIR "$cfg_home/termkit/eza"
                    end
                    echo "TermKit mode -> nf2 universal (current window)"
                    echo "  Sample(v2):  shell   key   docker   dir"
                    if test "$TERM_PROGRAM" = "Apple_Terminal"; or test "$TERM" = "linux"
                        echo "  Note: Current terminal usually lacks Nerd Font. If icons look broken, run 'termkit mode auto'."
                    end
                case nf3 v3
                    set -e TERMKIT_PLAIN TERMKIT_AUTO_PLAIN EZA_CONFIG_DIR
                    set -gx STARSHIP_CONFIG "$cfg_home/starship.toml"
                    echo "TermKit mode -> nf3 native (current window)"
                    echo "  Sample(v3): 󱆃 bash  󰉌 contacts  󰡯 file"
                    if test "$TERM_PROGRAM" != "ghostty"; and test "$TERM_PROGRAM" != "WezTerm"
                        echo "  Note: If icons above show as diamonds/boxes, run 'termkit mode nf2' or 'termkit mode auto'."
                    end
                case '*'
                    echo "termkit mode: unknown mode '$target' (expected: auto|plain|nf2|nf3)" >&2
                    return 1
            end
        case font
            set -l target "list"
            if test (count $argv) -gt 1
                set target $argv[2]
            end
            if test -r "$cfg_home/termkit/font.sh"
                bash "$cfg_home/termkit/font.sh" "$target"; or return 1
                switch $target
                    case nf3 v3 3 jetbrains-nf3
                        termkit mode nf3
                    case nf2 v2 2 jetbrains-nf2
                        termkit mode nf2
                    case reset restore uninstall remove
                        termkit mode auto
                end
            else
                echo "termkit font: font.sh not found. Run 'termkit update'." >&2
                return 1
            end
        case theme
            set -l target "list"
            if test (count $argv) -gt 1
                set target $argv[2]
            end
            if test -r "$cfg_home/termkit/theme.sh"
                bash "$cfg_home/termkit/theme.sh" "$target"
            else
                echo "termkit theme: theme.sh not found. Run 'termkit update'." >&2
                return 1
            end
        case update
            set -l repo "zaynlee-Z/termkit"
            if set -q TERMKIT_REPO; and test -n "$TERMKIT_REPO"
                set repo "$TERMKIT_REPO"
            end
            set -l branch "main"
            if set -q TERMKIT_BRANCH; and test -n "$TERMKIT_BRANCH"
                set branch "$TERMKIT_BRANCH"
            end
            set -l update_url "https://raw.githubusercontent.com/$repo/$branch/install.sh"
            if test (count $argv) -gt 1
                curl -fsSL --retry 3 "$update_url" | bash -s -- $argv[2..-1]; or return 1
            else
                curl -fsSL --retry 3 "$update_url" | bash -s -- --no-install; or return 1
            end
            if test -r "$cfg_home/termkit/aliases.fish"
                source "$cfg_home/termkit/aliases.fish"
            end
            echo "Reloaded aliases in current window (reopen terminal if prompt/init changed)."
        case clean
            set -l sub ""
            set -l sub2 ""
            if test (count $argv) -gt 1
                set sub $argv[2]
            end
            if test (count $argv) -gt 2
                set sub2 $argv[3]
            end
            if test -r "$cfg_home/termkit/clean.sh"
                TERMKIT_CLEAN_SHELL=fish bash "$cfg_home/termkit/clean.sh" "$sub" "$sub2"
            else
                echo "termkit clean: clean.sh not found. Run 'termkit update'." >&2
                return 1
            end
        case bench
            set -l runs "3"
            if test (count $argv) -gt 1
                set runs $argv[2]
            end
            if test -r "$cfg_home/termkit/bench.sh"
                TERMKIT_BENCH_SHELL=fish bash "$cfg_home/termkit/bench.sh" "$runs"
            else
                echo "termkit bench: bench.sh not found. Run 'termkit update'." >&2
                return 1
            end
        case refresh
            set -l cache_home "$HOME/.cache"
            if set -q XDG_CACHE_HOME; and test -n "$XDG_CACHE_HOME"
                set cache_home "$XDG_CACHE_HOME"
            end
            rm -rf "$cache_home/termkit"
            echo "Cleared TermKit init cache ($cache_home/termkit). Reopen terminal to rebuild."
        case '*'
            echo "termkit: unknown subcommand '$cmd'. Run 'termkit --help'." >&2
            return 1
    end
end
