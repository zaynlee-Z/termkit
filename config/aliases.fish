# TermKit curated aliases & helpers for Fish (3.x / 4.x).
# Rule: NEVER override system primitives (ls, cat, cd, rm, grep, find) or Fish builtins (path).

function _termkit_eza_icon_flag
    set -l cfg_home "$HOME/.config"
    if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
        set cfg_home "$XDG_CONFIG_HOME"
    end
    if test "$TERMKIT_PLAIN" = "1"; or test "$TERM_PROGRAM" = "Apple_Terminal"; or test "$TERM" = "linux"; or test "$STARSHIP_CONFIG" = "$cfg_home/starship.plain.toml"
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

function lt --description "Shallow 2-level tree (eza -> tree -> find)"
    if type -q eza
        _termkit_eza --tree --level=2 --group-directories-first -I .git $argv
    else if type -q tree
        tree -L 2 -I .git $argv
    else
        set -l target "."
        if test (count $argv) -gt 0
            set target $argv[1]
        end
        command find $target -maxdepth 2 -not -path '*/.*'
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

# --- Navigation (.., ...) ---
function .. --description "Go up 1 directory"
    cd ..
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

function ff --description "Fast filename search (rg -> find)"
    if test (count $argv) -eq 0
        echo "Usage: ff <name-pattern>" >&2
        return 1
    end
    if type -q rg
        rg --files --hidden -g '!.git' | rg -i -- $argv[1]
    else
        command find . -not -path '*/.git/*' -iname "*$argv[1]*" 2>/dev/null
    end
end

function ports --description "List listening TCP ports"
    if test (uname -s) = "Darwin"
        lsof -iTCP -sTCP:LISTEN -P -n
    else if type -q ss
        ss -tulpn
    else if type -q netstat
        netstat -tulpn
    else
        echo "ports: neither ss, lsof, nor netstat is available" >&2
        return 1
    end
end

# --- Read-Only Git Inspection (gst, gd, gds, glog) ---
function gst --wraps="git status" --description "git status -sb"
    git status -sb $argv
end

function gd --wraps="git diff" --description "git diff"
    git diff $argv
end

function gds --wraps="git diff" --description "git diff --staged"
    git diff --staged $argv
end

function glog --wraps="git log" --description "Compact 20-commit graph log"
    git log --oneline --graph --decorate -n 20 $argv
end

# --- Standard TermKit CLI (termkit --help | status | refresh | --version) ---
function termkit --description "TermKit CLI help, status, and cache management"
    set -l cmd "help"
    if test (count $argv) -gt 0
        set cmd $argv[1]
    end
    switch $cmd
        case "" -h --help help
            echo "TermKit v2.0 — Cross-platform terminal toolkit (ls/cat/cd/rm/grep/find are untouched)"
            echo ""
            echo "Usage:"
            echo "  termkit --help       Show this quick reference"
            echo "  termkit status       Show terminal mode, active Starship config & tool status"
            echo "  termkit refresh      Clear cached shell init scripts (rebuilds on next shell open)"
            echo "  termkit --version    Show TermKit version"
            echo ""
            echo "Shortcuts:"
            echo "  View & List"
            echo "    l  [path]          Compact horizontal grid list      (eza -> ls -C)"
            echo "    ll [path]          Long list with sizes & git status (eza -> ls)"
            echo "    la [path]          Long list including hidden files  (eza -> ls -A)"
            echo "    lt [path]          2-level directory tree            (eza -> tree -> find)"
            echo "    bcat <file>        Syntax-highlighted copy-safe view (bat/batcat -> cat)"
            echo ""
            echo "  Navigation & Search"
            echo "    .. / ...           Up 1 / 2 directories"
            echo "    z / zi             Smart directory jump / interactive picker (zoxide)"
            echo "    Ctrl+R / Ctrl+T    Fuzzy command history / file finder       (fzf)"
            echo "    mkcd <dir>         Create directory and cd into it"
            echo "    ff <pattern>       Fast filename search (rg -> find)"
            echo "    ports              List listening TCP ports (lsof / ss / netstat)"
            echo ""
            echo "  Git (read-only)"
            echo "    gst                git status -sb"
            echo "    gd / gds           git diff / git diff --staged"
            echo "    glog               Compact 20-commit graph log"
            echo ""
            echo "Uninstall / Restore:"
            echo "  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall"
        case -v --version version
            echo "termkit 2.0.0"
        case status
            set -l cfg_home "$HOME/.config"
            if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
                set cfg_home "$XDG_CONFIG_HOME"
            end
            set -l active_cfg "$cfg_home/starship.toml"
            if set -q STARSHIP_CONFIG; and test -n "$STARSHIP_CONFIG"
                set active_cfg "$STARSHIP_CONFIG"
            end
            set -l mode "icons"
            if test (_termkit_eza_icon_flag) = "--icons=never"
                set mode "plain-ascii"
            end
            echo "TermKit Status"
            echo "  Terminal : $TERM_PROGRAM (TERM=$TERM)"
            echo "  Mode     : $mode"
            echo "  Config   : $active_cfg"
            set -l line ""
            for t in starship fzf zoxide eza bat rg
                if type -q $t
                    set line "$line $t:ok"
                else if test "$t" = "bat"; and type -q batcat
                    set line "$line bat:ok(batcat)"
                else
                    set line "$line $t:fallback"
                end
            end
            echo "  Tools    :$line"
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
