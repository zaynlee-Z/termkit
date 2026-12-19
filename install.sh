#!/usr/bin/env bash
set -euo pipefail

# Universal Starship installer for macOS, Linux, WSL, and Git Bash.
# Supports local repo execution and remote one-liner:
#   curl -fsSL https://raw.githubusercontent.com/<user>/<repo>/master/install.sh | bash

DEFAULT_REPO="${TERMKIT_REPO:-zaynlee-Z/termkit}"
DEFAULT_BRANCH="${TERMKIT_BRANCH:-master}"

MARKER_START="# >>> termkit-starship >>>"
MARKER_END="# <<< termkit-starship <<<"
BP_MARKER_START="# >>> termkit-bash-profile >>>"
BP_MARKER_END="# <<< termkit-bash-profile <<<"

PLAIN_MODE=0
UNINSTALL_MODE=0
NO_INSTALL=0
CHECK_MODE=0
TARGET_SHELL="auto"
STAMP="$(date +%Y%m%d-%H%M%S)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET_CONFIG="$CONFIG_HOME/starship.toml"
LOCAL_BIN="$HOME/.local/bin"

usage() {
  cat <<'EOF'
Usage: install.sh [options]

Options:
  --check, --preview      Read-only diagnostic & live prompt preview (changes nothing)
  --plain, --ascii        Install pure-ASCII config (no icons / no Nerd Font needed)
  --shell <target>        Shell to configure: auto (default), bash, zsh, fish, all
  --no-install            Skip installing the starship binary
  --uninstall             Remove termkit-starship blocks from shell rc files
  -h, --help              Show this help message

Environment variables:
  TERMKIT_REPO            GitHub repo (owner/name) when running via curl | bash
  TERMKIT_BRANCH          Git branch (default: master)
  TERMKIT_PLAIN=1         Same as --plain
EOF
}

if [[ "${TERMKIT_PLAIN:-0}" == "1" ]]; then
  PLAIN_MODE=1
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check|--preview|--doctor)
      CHECK_MODE=1
      shift
      ;;
    --plain|--ascii)
      PLAIN_MODE=1
      shift
      ;;
    --uninstall)
      UNINSTALL_MODE=1
      shift
      ;;
    --no-install)
      NO_INSTALL=1
      shift
      ;;
    --shell)
      if [[ $# -lt 2 ]]; then
        echo "Error: --shell requires an argument (auto|bash|zsh|fish|all)" >&2
        exit 1
      fi
      TARGET_SHELL="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

case "$TARGET_SHELL" in
  auto|bash|zsh|fish|all) ;;
  *)
    echo "Invalid --shell value: $TARGET_SHELL (expected: auto|bash|zsh|fish|all)" >&2
    exit 1
    ;;
esac

OS_NAME="$(uname -s 2>/dev/null || echo Unknown)"
IS_MACOS=0
IS_GITBASH=0
case "$OS_NAME" in
  Darwin) IS_MACOS=1 ;;
  MINGW*|MSYS*|CYGWIN*) IS_GITBASH=1 ;;
esac

# Make common binary directories visible during this run
for p in "$LOCAL_BIN" "/opt/homebrew/bin" "/usr/local/bin"; do
  if [[ -d "$p" ]] && [[ ":$PATH:" != *":$p:"* ]]; then
    PATH="$p:$PATH"
  fi
done
export PATH

# Resolve script directory when executed from a local file
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" ]] && [[ -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
fi

TEMP_DIR=""
cleanup() {
  if [[ -n "$TEMP_DIR" ]] && [[ -d "$TEMP_DIR" ]]; then
    rm -rf "$TEMP_DIR"
  fi
}
trap cleanup EXIT

download_to() {
  local url="$1"
  local dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest" "$url"
  else
    echo "Error: curl or wget is required." >&2
    return 1
  fi
}

backup_file() {
  local file="$1"
  if [[ -f "$file" ]]; then
    cp -f "$file" "${file}.bak-${STAMP}"
  fi
}

# Remove lines between start_marker and end_marker (inclusive), preserving permissions/symlinks
strip_marker_block() {
  local file="$1"
  local start_m="$2"
  local end_m="$3"
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit.XXXXXX")"
  awk -v s="$start_m" -v e="$end_m" '
    $0 == s { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip { lines[++n] = $0 }
    END {
      while (n > 0 && lines[n] == "") n--
      for (i = 1; i <= n; i++) print lines[i]
    }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

# Idempotently insert or update a marked block in a shell rc file
upsert_block() {
  local file="$1"
  local start_m="$2"
  local end_m="$3"
  local legacy_pattern="$4"
  local block_content="$5"

  mkdir -p "$(dirname -- "$file")"

  if [[ -f "$file" ]] && grep -Fq "$start_m" "$file"; then
    backup_file "$file"
    strip_marker_block "$file" "$start_m" "$end_m"
    printf '\n%s\n%s\n%s\n' "$start_m" "$block_content" "$end_m" >> "$file"
    echo "Updated block in: $file"
    return 0
  fi

  if [[ -n "$legacy_pattern" ]] && [[ -f "$file" ]] && grep -Fq "$legacy_pattern" "$file"; then
    echo "Existing manual Starship config found in $file; skipped to avoid duplicates."
    return 0
  fi

  if [[ -f "$file" ]]; then
    backup_file "$file"
  fi
  printf '\n%s\n%s\n%s\n' "$start_m" "$block_content" "$end_m" >> "$file"
  echo "Configured: $file"
}

uninstall_shell_blocks() {
  local zdot="${ZDOTDIR:-$HOME}"
  local f
  local removed=0

  for f in "$HOME/.bashrc" "$zdot/.zshrc" "$CONFIG_HOME/fish/config.fish"; do
    if [[ -f "$f" ]] && grep -Fq "$MARKER_START" "$f"; then
      backup_file "$f"
      strip_marker_block "$f" "$MARKER_START" "$MARKER_END"
      echo "Removed Starship block from: $f"
      removed=1
    fi
  done

  if [[ -f "$HOME/.bash_profile" ]] && grep -Fq "$BP_MARKER_START" "$HOME/.bash_profile"; then
    backup_file "$HOME/.bash_profile"
    strip_marker_block "$HOME/.bash_profile" "$BP_MARKER_START" "$BP_MARKER_END"
    echo "Removed profile hook from: $HOME/.bash_profile"
    removed=1
  fi

  if [[ "$removed" -eq 0 ]]; then
    echo "No managed termkit-starship blocks found."
  else
    echo "Uninstall complete (backups stamped $STAMP). Config left at: $TARGET_CONFIG"
  fi
}

if [[ "$UNINSTALL_MODE" -eq 1 ]]; then
  uninstall_shell_blocks
  exit 0
fi

resolve_config_file() {
  local name="$1"
  if [[ -n "$SCRIPT_DIR" ]] && [[ -f "$SCRIPT_DIR/$name" ]]; then
    printf '%s\n' "$SCRIPT_DIR/$name"
    return 0
  fi
  if [[ -z "$TEMP_DIR" ]]; then
    TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/termkit.XXXXXX")"
  fi
  local raw_base="${TERMKIT_RAW_BASE:-https://raw.githubusercontent.com/${DEFAULT_REPO}/${DEFAULT_BRANCH}}"
  local dest="$TEMP_DIR/$name"
  download_to "$raw_base/$name" "$dest"
  printf '%s\n' "$dest"
}

run_check_preview() {
  local zdot="${ZDOTDIR:-$HOME}"
  echo "=== TermKit Environment Diagnostic (Read-Only) ==="
  echo "OS / Arch     : $OS_NAME / $(uname -m 2>/dev/null || echo Unknown)"
  echo "SHELL         : ${SHELL:-unknown}"
  echo "TERM          : ${TERM:-unset}"
  echo "TERM_PROGRAM  : ${TERM_PROGRAM:-unset}"
  echo "LANG / LC_ALL : ${LANG:-unset} / ${LC_ALL:-unset}"
  if command -v starship >/dev/null 2>&1; then
    echo "Starship      : $(command -v starship) ($(starship --version 2>/dev/null | head -n 1 || echo unknown))"
  else
    echo "Starship      : NOT INSTALLED"
  fi
  if [[ -f "$TARGET_CONFIG" ]]; then
    echo "Existing toml : $TARGET_CONFIG (exists)"
  else
    echo "Existing toml : $TARGET_CONFIG (none)"
  fi

  echo ""
  echo "=== Existing Shell Prompt Hooks ==="
  local f hits found_any=0
  for f in "$zdot/.zshrc" "$zdot/.zprofile" "$zdot/.zshenv" "$zdot/.zlogin" "/etc/zshrc" "$HOME/.bashrc" "$HOME/.bash_profile" "$CONFIG_HOME/fish/config.fish"; do
    if [[ -f "$f" ]]; then
      hits="$(grep -En 'starship|oh-my-zsh|ZSH_THEME|powerlevel10k|p10k|PS1=|PROMPT=' "$f" 2>/dev/null | head -n 8 || true)"
      if [[ -n "$hits" ]]; then
        found_any=1
        echo "--- $f ---"
        printf '%s\n' "$hits"
      fi
    fi
  done
  if [[ "$found_any" -eq 0 ]]; then
    echo "(No direct prompt hooks found in standard rc files; may be loaded via sourced files or a plugin manager)"
  fi

  echo ""
  echo "=== Font / Glyph Compatibility Test ==="
  echo "If the icons below show as boxes (□) or '?', this terminal lacks a Nerd Font -> use --plain:"
  printf '  Nerd Font : \357\200\207 user  \357\204\225 dir  \356\234\245 git  \357\201\261 status  \357\200\227 12:00  \357\211\222 2s\n'
  printf '  Pure ASCII: user  dir  git:main  !?  12:00  2s\n'

  if command -v starship >/dev/null 2>&1; then
    local cfg_nf cfg_plain
    cfg_nf="$(resolve_config_file "starship.toml")"
    cfg_plain="$(resolve_config_file "starship.plain.toml")"
    echo ""
    echo "=== Live Preview: default (starship.toml) ==="
    env -u STARSHIP_SHELL STARSHIP_CONFIG="$cfg_nf" starship prompt --status=0 --cmd-duration=2500 || true
    echo ""
    echo "=== Live Preview: --plain (starship.plain.toml) ==="
    env -u STARSHIP_SHELL STARSHIP_CONFIG="$cfg_plain" starship prompt --status=0 --cmd-duration=2500 || true
    echo ""
  else
    echo ""
    echo "(Install starship or run ./install.sh to render a live prompt preview)"
  fi
}

if [[ "$CHECK_MODE" -eq 1 ]]; then
  run_check_preview
  exit 0
fi

# 1. Resolve and deploy Starship config
CONFIG_NAME="starship.toml"
if [[ "$PLAIN_MODE" -eq 1 ]]; then
  CONFIG_NAME="starship.plain.toml"
fi

SOURCE_CONFIG="$(resolve_config_file "$CONFIG_NAME")"

mkdir -p "$CONFIG_HOME"
if [[ ! -f "$TARGET_CONFIG" ]] || [[ ! "$SOURCE_CONFIG" -ef "$TARGET_CONFIG" ]]; then
  backup_file "$TARGET_CONFIG"
  cp -f "$SOURCE_CONFIG" "$TARGET_CONFIG"
  chmod 644 "$TARGET_CONFIG"
fi

# Also deploy starship.plain.toml alongside starship.toml so non-Nerd-Font terminals
# (e.g., macOS Apple_Terminal or Linux TTY) can automatically fall back to pure ASCII.
PLAIN_TARGET="$CONFIG_HOME/starship.plain.toml"
if [[ "$PLAIN_MODE" -eq 0 ]]; then
  SOURCE_PLAIN="$(resolve_config_file "starship.plain.toml")"
  if [[ ! -f "$PLAIN_TARGET" ]] || [[ ! "$SOURCE_PLAIN" -ef "$PLAIN_TARGET" ]]; then
    cp -f "$SOURCE_PLAIN" "$PLAIN_TARGET"
    chmod 644 "$PLAIN_TARGET"
  fi
fi

# 2. Install Starship binary (no root required)
install_starship() {
  if command -v starship >/dev/null 2>&1; then
    echo "Starship already installed: $(command -v starship)"
    return 0
  fi

  if [[ "$IS_GITBASH" -eq 1 ]]; then
    echo "Starship not found in Git Bash PATH." >&2
    echo "Install it on Windows via: winget install Starship.Starship (or run install-windows.ps1 -InstallStarship)." >&2
    return 0
  fi

  echo "Starship not found; installing..."

  if [[ "$IS_MACOS" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    brew install starship
    return 0
  fi

  local bin_dir="$LOCAL_BIN"
  if [[ "$(id -u)" -eq 0 ]]; then
    bin_dir="/usr/local/bin"
  fi
  mkdir -p "$bin_dir"

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$bin_dir"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- https://starship.rs/install.sh | sh -s -- -y -b "$bin_dir"
  else
    echo "Error: Install curl or wget, then rerun this script." >&2
    exit 1
  fi

  if [[ ":$PATH:" != *":$bin_dir:"* ]]; then
    PATH="$bin_dir:$PATH"
    export PATH
  fi
  echo "Installed Starship to: $bin_dir/starship"
}

if [[ "$NO_INSTALL" -eq 0 ]]; then
  install_starship
fi

# 3. Configure detected / selected shells
configure_bash() {
  local bash_block
  bash_block="$(cat <<'EOF'
case $- in
  *i*)
    if [ "${TERM:-}" != "dumb" ]; then
      if [ -d "$HOME/.local/bin" ] && [ "${PATH#*"$HOME/.local/bin"}" = "$PATH" ]; then
        export PATH="$HOME/.local/bin:$PATH"
      fi
      if [ -z "${STARSHIP_CONFIG:-}" ] && { [ "${TERM_PROGRAM:-}" = "Apple_Terminal" ] || [ "${TERM:-}" = "linux" ]; }; then
        if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/starship.plain.toml" ]; then
          export STARSHIP_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/starship.plain.toml"
        fi
      fi
      if command -v starship >/dev/null 2>&1; then
        eval "$(starship init bash)"
      fi
    fi
    ;;
esac
EOF
)"
  upsert_block "$HOME/.bashrc" "$MARKER_START" "$MARKER_END" "starship init bash" "$bash_block"

  # macOS Terminal.app / iTerm2 and Git Bash launch login shells reading ~/.bash_profile
  if [[ "$IS_MACOS" -eq 1 ]] || [[ "$IS_GITBASH" -eq 1 ]]; then
    local bp_block
    bp_block="$(cat <<'EOF'
if [ -f "$HOME/.bashrc" ]; then
  . "$HOME/.bashrc"
fi
EOF
)"
    upsert_block "$HOME/.bash_profile" "$BP_MARKER_START" "$BP_MARKER_END" ".bashrc" "$bp_block"
  fi
}

configure_zsh() {
  local zdot="${ZDOTDIR:-$HOME}"
  local zsh_block
  zsh_block="$(cat <<'EOF'
if [[ -o interactive ]] && [[ "${TERM:-}" != "dumb" ]]; then
  if [[ -d "$HOME/.local/bin" ]] && [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
  fi
  if [[ -d "/opt/homebrew/bin" ]] && [[ ":$PATH:" != *":/opt/homebrew/bin:"* ]]; then
    export PATH="/opt/homebrew/bin:$PATH"
  fi
  if [[ -z "${STARSHIP_CONFIG:-}" ]] && [[ "${TERM_PROGRAM:-}" == "Apple_Terminal" || "${TERM:-}" == "linux" ]]; then
    if [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/starship.plain.toml" ]]; then
      export STARSHIP_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/starship.plain.toml"
    fi
  fi
  if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
  fi
fi
EOF
)"
  upsert_block "$zdot/.zshrc" "$MARKER_START" "$MARKER_END" "starship init zsh" "$zsh_block"
}

configure_fish() {
  local fish_config="$CONFIG_HOME/fish/config.fish"
  local fish_block
  fish_block="$(cat <<'EOF'
if test -d "$HOME/.local/bin"
    if functions -q fish_add_path
        fish_add_path -g "$HOME/.local/bin"
    else if not contains "$HOME/.local/bin" $PATH
        set -gx PATH "$HOME/.local/bin" $PATH
    end
end
if test -z "$STARSHIP_CONFIG"; and begin; test "$TERM_PROGRAM" = "Apple_Terminal"; or test "$TERM" = "linux"; end
    set -l _tk_cfg_home "$HOME/.config"
    if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
        set _tk_cfg_home "$XDG_CONFIG_HOME"
    end
    if test -f "$_tk_cfg_home/starship.plain.toml"
        set -gx STARSHIP_CONFIG "$_tk_cfg_home/starship.plain.toml"
    end
end
if status is-interactive; and test "$TERM" != "dumb"; and type -q starship
    starship init fish | source
end
EOF
)"
  upsert_block "$fish_config" "$MARKER_START" "$MARKER_END" "starship init fish" "$fish_block"
}

should_configure_bash() {
  [[ "$TARGET_SHELL" == "all" || "$TARGET_SHELL" == "bash" ]] && return 0
  [[ "$TARGET_SHELL" != "auto" ]] && return 1
  if [[ "$IS_MACOS" -eq 1 ]]; then
    [[ "${SHELL:-}" == */bash || -f "$HOME/.bashrc" || -f "$HOME/.bash_profile" ]]
  else
    command -v bash >/dev/null 2>&1
  fi
}

should_configure_zsh() {
  [[ "$TARGET_SHELL" == "all" || "$TARGET_SHELL" == "zsh" ]] && return 0
  [[ "$TARGET_SHELL" != "auto" ]] && return 1
  [[ "$IS_MACOS" -eq 1 ]] || command -v zsh >/dev/null 2>&1 || [[ -f "${ZDOTDIR:-$HOME}/.zshrc" ]]
}

should_configure_fish() {
  [[ "$TARGET_SHELL" == "all" || "$TARGET_SHELL" == "fish" ]] && return 0
  [[ "$TARGET_SHELL" != "auto" ]] && return 1
  command -v fish >/dev/null 2>&1 || [[ -f "$CONFIG_HOME/fish/config.fish" ]]
}

if should_configure_bash; then
  configure_bash
fi
if should_configure_zsh; then
  configure_zsh
fi
if should_configure_fish; then
  configure_fish
fi

echo ""
echo "Starship config installed ($CONFIG_NAME): $TARGET_CONFIG"
echo "Backup stamp: $STAMP"
echo "Reopen your terminal (zsh / bash / fish / VS Code / Termius) to apply."
