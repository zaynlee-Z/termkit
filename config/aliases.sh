# TermKit curated aliases & helpers for Bash (3.2+) and Zsh.
# Rule: NEVER override system primitives (ls, cat, cd, rm, grep, find) so scripts & AI tools stay safe.

# Clear any pre-existing aliases (e.g. Ubuntu/Debian default `alias ll='ls -alF'` or OMZ `gst`)
# before defining functions, otherwise Bash/Zsh expands the alias and throws a syntax error on `name() {`.
for _tk_fn in l ll la lt bcat mkcd ff ports gst gd gds glog termkit; do
  unalias "$_tk_fn" 2>/dev/null || true
done
unset _tk_fn

_termkit_is_plain() {
  [ "${TERMKIT_PLAIN:-0}" = "1" ] \
    || [ "${TERM_PROGRAM:-}" = "Apple_Terminal" ] \
    || [ "${TERM:-}" = "linux" ] \
    || [ "${STARSHIP_CONFIG:-}" = "${XDG_CONFIG_HOME:-$HOME/.config}/starship.plain.toml" ]
}

_termkit_eza_icon_flag() {
  if _termkit_is_plain; then
    printf '%s' "--icons=never"
  else
    printf '%s' "--icons=auto"
  fi
}

_termkit_eza() {
  if _termkit_is_plain; then
    env -u EZA_ICONS_AUTO eza --icons=never "$@"
  else
    eza --icons=auto "$@"
  fi
}

# --- Listing & Viewing (l, ll, la, lt, bcat) ---
l() {
  if command -v eza >/dev/null 2>&1; then
    _termkit_eza --group-directories-first "$@"
  elif [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
    command ls -CG "$@"
  else
    command ls -CF --color=auto "$@"
  fi
}

ll() {
  if command -v eza >/dev/null 2>&1; then
    _termkit_eza -lh --group-directories-first --git "$@"
  elif [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
    command ls -lhG "$@"
  else
    command ls -lh --color=auto "$@"
  fi
}

la() {
  if command -v eza >/dev/null 2>&1; then
    _termkit_eza -lah --group-directories-first --git "$@"
  elif [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
    command ls -lAhG "$@"
  else
    command ls -lAh --color=auto "$@"
  fi
}

lt() {
  if command -v eza >/dev/null 2>&1; then
    _termkit_eza --tree --level=2 --group-directories-first -I .git "$@"
  elif command -v tree >/dev/null 2>&1; then
    tree -L 2 -I .git "$@"
  else
    command find "${1:-.}" -maxdepth 2 -not -path '*/.*'
  fi
}

bcat() {
  if command -v bat >/dev/null 2>&1; then
    bat --paging=auto --style=changes,header "$@"
  elif command -v batcat >/dev/null 2>&1; then
    batcat --paging=auto --style=changes,header "$@"
  else
    command cat "$@"
  fi
}

# Debian/Ubuntu installs bat as batcat; provide a clean shim if bat is absent.
if ! command -v bat >/dev/null 2>&1 && command -v batcat >/dev/null 2>&1; then
  alias bat='batcat'
fi

# --- Navigation (.., ...) ---
alias ..='cd ..'
alias ...='cd ../..'

# --- Quick Utilities (mkcd, ff, ports) ---
mkcd() {
  if [ $# -eq 0 ]; then
    echo "Usage: mkcd <dir>" >&2
    return 1
  fi
  mkdir -p -- "$1" && cd -- "$1"
}

ff() {
  if [ $# -eq 0 ]; then
    echo "Usage: ff <name-pattern>" >&2
    return 1
  fi
  if command -v rg >/dev/null 2>&1; then
    rg --files --hidden -g '!.git' | rg -i -- "$1"
  else
    command find . -not -path '*/.git/*' -iname "*$1*" 2>/dev/null
  fi
}

ports() {
  if [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
    lsof -iTCP -sTCP:LISTEN -P -n
  elif command -v ss >/dev/null 2>&1; then
    ss -tulpn
  elif command -v netstat >/dev/null 2>&1; then
    netstat -tulpn
  else
    echo "ports: neither ss, lsof, nor netstat is available" >&2
    return 1
  fi
}

# --- Read-Only Git Inspection (gst, gd, gds, glog) ---
gst() { git status -sb "$@"; }
gd() { git diff "$@"; }
gds() { git diff --staged "$@"; }
glog() { git log --oneline --graph --decorate -n 20 "$@"; }

# --- Standard TermKit CLI (termkit --help | status | refresh | --version) ---
termkit() {
  case "${1:-help}" in
    ""|-h|--help|help)
      cat <<'EOF'
TermKit v2.0 — Cross-platform terminal toolkit (ls/cat/cd/rm/grep/find are untouched)

Usage:
  termkit --help       Show this quick reference
  termkit status       Show terminal mode, active Starship config & tool status
  termkit refresh      Clear cached shell init scripts (rebuilds on next shell open)
  termkit --version    Show TermKit version

Shortcuts:
  View & List
    l  [path]          Compact horizontal grid list      (eza -> ls -C)
    ll [path]          Long list with sizes & git status (eza -> ls)
    la [path]          Long list including hidden files  (eza -> ls -A)
    lt [path]          2-level directory tree            (eza -> tree -> find)
    bcat <file>        Syntax-highlighted copy-safe view (bat/batcat -> cat)

  Navigation & Search
    .. / ...           Up 1 / 2 directories
    z / zi             Smart directory jump / interactive picker (zoxide)
    Ctrl+R / Ctrl+T    Fuzzy command history / file finder       (fzf)
    mkcd <dir>         Create directory and cd into it
    ff <pattern>       Fast filename search (rg -> find)
    ports              List listening TCP ports (lsof / ss / netstat)

  Git (read-only)
    gst                git status -sb
    gd / gds           git diff / git diff --staged
    glog               Compact 20-commit graph log

Uninstall / Restore:
  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
EOF
      ;;
    -v|--version|version)
      echo "termkit 2.0.0"
      ;;
    status)
      local cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
      local active_cfg="${STARSHIP_CONFIG:-$cfg_home/starship.toml}"
      local mode="icons"
      _termkit_is_plain && mode="plain-ascii"
      echo "TermKit Status"
      echo "  Terminal : ${TERM_PROGRAM:-unset} (TERM=${TERM:-unset})"
      echo "  Mode     : $mode"
      echo "  Config   : $active_cfg"
      local t line=""
      for t in starship fzf zoxide eza bat rg; do
        if command -v "$t" >/dev/null 2>&1; then
          line="${line} ${t}:ok"
        elif [ "$t" = "bat" ] && command -v batcat >/dev/null 2>&1; then
          line="${line} bat:ok(batcat)"
        else
          line="${line} ${t}:fallback"
        fi
      done
      echo "  Tools    :${line}"
      ;;
    refresh)
      local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/termkit"
      rm -rf "$cache_dir"
      echo "Cleared TermKit init cache ($cache_dir). Reopen terminal to rebuild."
      ;;
    *)
      echo "termkit: unknown subcommand '$1'. Run 'termkit --help'." >&2
      return 1
      ;;
  esac
}
