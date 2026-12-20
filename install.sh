#!/usr/bin/env bash
set -euo pipefail

# TermKit v2 — Cross-platform Starship + CLI ergonomics installer
# Supports macOS, Linux, WSL, and Git Bash (Bash 3.2+ compatible, zero root required).
#
# Quick start:
#   curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --check

DEFAULT_REPO="${TERMKIT_REPO:-zaynlee-Z/termkit}"
DEFAULT_BRANCH="${TERMKIT_BRANCH:-main}"

# Pinned stable versions (reproducible, zero bleeding-edge churn)
VER_FZF="0.56.3"
VER_ZOXIDE="0.9.6"
VER_EZA="0.20.14"
VER_BAT="0.24.0"
VER_RIPGREP="14.1.1"
VER_YAZI="25.5.31"
VER_LAZYGIT="0.44.1"
VER_DELTA="0.18.2"
VER_BOTTOM="0.10.2"
VER_JQ="1.7.1"
VER_FASTFETCH="2.73.0"
VER_ZSH_AS="v0.7.1"
VER_ZSH_SH="0.8.0"

MARKER_START="# >>> termkit-starship >>>"
MARKER_END="# <<< termkit-starship <<<"
BP_MARKER_START="# >>> termkit-bash-profile >>>"
BP_MARKER_END="# <<< termkit-bash-profile <<<"

TIER="full"
PLAIN_MODE=0
UNINSTALL_MODE=0
NO_INSTALL=0
NO_TOOLS=0
NO_ZSH_PLUGINS=0
NO_BREW=0
CHECK_MODE=0
SKIP_TOOLS="${TERMKIT_SKIP:-}"
THEME_NAME="${TERMKIT_THEME:-}"
FONT_CHOICE="${TERMKIT_FONT:-}"
CLEAN_MODE=0
TARGET_SHELL="auto"

STAMP="$(date +%Y%m%d-%H%M%S)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
TERMKIT_CFG_DIR="$CONFIG_HOME/termkit"
TERMKIT_CACHE_DIR="$CACHE_HOME/termkit"
TERMKIT_PLUGIN_DIR="$DATA_HOME/termkit/plugins"
TARGET_CONFIG="$CONFIG_HOME/starship.toml"
PLAIN_TARGET="$CONFIG_HOME/starship.plain.toml"
LOCAL_BIN="$HOME/.local/bin"

DISABLED_TOTAL=0

usage() {
  cat <<'EOF'
TermKit — Lightweight cross-platform terminal kit (Starship + 11 CLI tools + 17 shortcuts)

Usage: install.sh [options]

Tiers:
  --full              (Default) Starship + Zsh plugins + fzf, zoxide, eza, bat, rg, yazi, lazygit, delta, btm, jq, fastfetch
  --standard          Starship + Zsh plugins + fzf, zoxide (auto-uses other tools if installed)
  --minimal           Bare VPS mode: Starship + shell ergonomics + aliases only (0 extra tools)

Options:
  --check, --preview  Read-only diagnostic & live prompt preview (changes nothing)
  --plain, --ascii    Force pure-ASCII config (no icons / no Nerd Font) everywhere
  --skip <list>       Skip specific tools (comma-separated, e.g. --skip yazi,lazygit,btm,jq)
  --theme <id>        Optional: apply a curated Ghostty theme (run 'termkit theme list')
  --font <nf3|nf2>    Optional: install JetBrainsMono Nerd Font v3 or v2 (user-local, ~9.5 MB)
  --clean             Optional: auto-clean duplicate legacy hooks in rc (keeps custom env, backed up)
  --no-tools          Skip installing all optional CLI tools
  --no-zsh-plugins    Skip installing zsh-autosuggestions & zsh-syntax-highlighting
  --no-brew           Skip auto-installing Homebrew on macOS when missing
  --no-install        Skip all binary & plugin downloads (deploy configs & hooks only)
  --shell <target>    Configure specific shell: auto (default), bash, zsh, fish, all
  --uninstall         Remove TermKit hooks & restore disabled third-party prompt lines
  -h, --help [-cn]    Show this help message (add -cn for Chinese)

Environment:
  TERMKIT_REPO        Override GitHub repo (default: zaynlee-Z/termkit)
  TERMKIT_BRANCH      Override branch (default: main)
  TERMKIT_PLAIN=1     Same as --plain
  TERMKIT_SKIP=...    Same as --skip (e.g. TERMKIT_SKIP=yazi,btm)

Quick restore anytime:
  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
EOF
}

usage_cn() {
  cat <<'EOF'
TermKit — 轻量跨平台终端提效工具箱（Starship + 11 个 CLI 工具 + 17 个快捷命令）

用法: install.sh [参数]

安装档位:
  --full              (默认) Starship + Zsh 插件 + fzf, zoxide, eza, bat, rg, yazi, lazygit, delta, btm, jq, fastfetch
  --standard          Starship + Zsh 插件 + fzf, zoxide（已有其余工具自动启用）
  --minimal           极简 VPS 模式：仅 Starship + 零依赖手感 + 原生降级快捷命令

常用参数:
  --check, --preview  只读诊断与效果预览（不修改任何文件）
  --plain, --ascii    全终端强制纯 ASCII 无图标配置
  --skip <列表>       过滤跳过指定工具（逗号分隔，如 --skip yazi,lazygit,btm,jq）
  --theme <主题名>    可选：同时为 Ghostty 应用内置配色主题（默认不修改终端配色）
  --font <nf3|nf2>    可选：按需安装 JetBrainsMono Nerd Font v3/v2（默认不装，免 root）
  --clean             可选：自动按块清理旧 rc 中与 TermKit 重复的钩子（保留自定义环境变量，自动备份）
  --no-tools          跳过安装全部可选 CLI 工具
  --no-zsh-plugins    跳过安装 Zsh 自动建议与语法高亮插件
  --no-brew           macOS 下不自动安装 Homebrew
  --no-install        不下载任何二进制与插件，仅更新配置与 Hook
  --shell <目标>      指定配置某个 Shell：auto(默认), bash, zsh, fish, all
  --uninstall         一键卸载 TermKit 并原样恢复被禁用的旧提示符行
  -h, --help [-cn]    查看帮助（加 -cn 显示中文说明）

一键恢复:
  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
EOF
}

if [[ "${TERMKIT_PLAIN:-0}" == "1" ]]; then
  PLAIN_MODE=1
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --full)
      TIER="full"
      shift
      ;;
    --standard)
      TIER="standard"
      shift
      ;;
    --minimal)
      TIER="minimal"
      shift
      ;;
    --check|--preview|--doctor)
      CHECK_MODE=1
      shift
      ;;
    --plain|--ascii)
      PLAIN_MODE=1
      shift
      ;;
    --no-tools)
      NO_TOOLS=1
      shift
      ;;
    --skip)
      if [[ $# -lt 2 ]]; then
        echo "Error: --skip requires a comma-separated list (e.g. --skip yazi,btm)" >&2
        exit 1
      fi
      if [[ -n "$SKIP_TOOLS" ]]; then
        SKIP_TOOLS="${SKIP_TOOLS},$2"
      else
        SKIP_TOOLS="$2"
      fi
      shift 2
      ;;
    --theme)
      if [[ $# -lt 2 ]]; then
        echo "Error: --theme requires a theme id (e.g. --theme tokyo-night)" >&2
        exit 1
      fi
      THEME_NAME="$2"
      shift 2
      ;;
    --font)
      if [[ $# -lt 2 ]]; then
        echo "Error: --font requires nf3 or nf2 (e.g. --font nf3)" >&2
        exit 1
      fi
      FONT_CHOICE="$2"
      shift 2
      ;;
    --clean)
      CLEAN_MODE=1
      shift
      ;;
    --no-zsh-plugins)
      NO_ZSH_PLUGINS=1
      shift
      ;;
    --no-brew)
      NO_BREW=1
      shift
      ;;
    --no-install)
      NO_INSTALL=1
      shift
      ;;
    --uninstall)
      UNINSTALL_MODE=1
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
      if [[ "${2:-}" == "-cn" || "${2:-}" == "--cn" || "${2:-}" == "cn" ]]; then
        usage_cn
      else
        usage
      fi
      exit 0
      ;;
    --help-cn)
      usage_cn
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
ARCH_RAW="$(uname -m 2>/dev/null || echo Unknown)"
IS_MACOS=0
IS_LINUX=0
IS_GITBASH=0
case "$OS_NAME" in
  Darwin) IS_MACOS=1 ;;
  Linux) IS_LINUX=1 ;;
  MINGW*|MSYS*|CYGWIN*) IS_GITBASH=1 ;;
esac

ARCH_RUST=""
ARCH_GO=""
case "$ARCH_RAW" in
  x86_64|amd64) ARCH_RUST="x86_64"; ARCH_GO="amd64" ;;
  arm64|aarch64) ARCH_RUST="aarch64"; ARCH_GO="arm64" ;;
esac

# Make common binary directories visible during this run
for p in "$LOCAL_BIN" "/opt/homebrew/bin" "/usr/local/bin"; do
  if [[ -d "$p" ]] && [[ ":$PATH:" != *":$p:"* ]]; then
    PATH="$p:$PATH"
  fi
done
export PATH

# Load Homebrew shellenv on macOS if already installed outside current PATH
if [[ "$IS_MACOS" -eq 1 ]]; then
  if [[ -x "/opt/homebrew/bin/brew" ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x "/usr/local/bin/brew" ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
fi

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

ensure_temp_dir() {
  if [[ -z "$TEMP_DIR" ]]; then
    TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/termkit.XXXXXX")"
  fi
}

download_to() {
  local url="$1"
  local dest="$2"
  mkdir -p "$(dirname -- "$dest")"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 3 --retry-delay 1 --connect-timeout 10 "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -q --tries=3 --timeout=10 -O "$dest" "$url"
  else
    echo "Error: curl or wget is required." >&2
    return 1
  fi
}

resolve_repo_file() {
  local rel_path="$1"
  if [[ -n "$SCRIPT_DIR" ]] && [[ -f "$SCRIPT_DIR/$rel_path" ]]; then
    printf '%s\n' "$SCRIPT_DIR/$rel_path"
    return 0
  fi
  ensure_temp_dir
  local raw_base="${TERMKIT_RAW_BASE:-https://raw.githubusercontent.com/${DEFAULT_REPO}/${DEFAULT_BRANCH}}"
  local dest="$TEMP_DIR/repo/$rel_path"
  download_to "$raw_base/$rel_path" "$dest"
  printf '%s\n' "$dest"
}

backup_file() {
  local file="$1"
  local keep="${2:-2}"
  if [[ -f "$file" ]]; then
    cp -f "$file" "${file}.bak-${STAMP}"
    local dir base old count=0
    dir="$(dirname -- "$file")"
    base="$(basename -- "$file")"
    while IFS= read -r old; do
      [[ -n "$old" ]] || continue
      count=$((count + 1))
      if [[ "$count" -gt "$keep" ]]; then
        rm -f "$old"
      fi
    done < <(ls -1t "${dir}/${base}.bak-20"* 2>/dev/null || true)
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

# Syntax-safe reversible neutralizer for conflicting prompt directives.
# Uses `: # [termkit-disabled]` (Zsh/Bash) or `true # [termkit-disabled]` (Fish) so `if ... then ... fi` never breaks.
disable_conflicting_prompts() {
  local file="$1"
  local kind="$2" # posix | fish
  [[ -f "$file" ]] || return 0

  local tmp count_file warn_file
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit.XXXXXX")"
  count_file="$(mktemp "${TMPDIR:-/tmp}/termkit.cnt.XXXXXX")"
  warn_file="$(mktemp "${TMPDIR:-/tmp}/termkit.wrn.XXXXXX")"

  awk -v kind="$kind" -v ms="$MARKER_START" -v me="$MARKER_END" -v cfile="$count_file" -v wfile="$warn_file" '
    BEGIN { in_tk = 0; changed = 0 }
    $0 == ms { in_tk = 1; print; next }
    $0 == me { in_tk = 0; print; next }
    in_tk { print; next }

    {
      line = $0
      # Skip already commented or already disabled lines
      if (line ~ /^[[:space:]]*#/ || index(line, "[termkit-disabled]") > 0) {
        print line
        next
      }

      matched = 0
      is_zsh_theme = 0
      if (kind == "posix") {
        if (line ~ /(^|[[:space:]])(source|\.)[[:space:]].*p10k-instant-prompt/ || line ~ /(^|[[:space:]])(source|\.)[[:space:]].*\.p10k\.zsh/ || line ~ /oh-my-posh[[:space:]]+init/ || line ~ /starship[[:space:]]+init/) {
          matched = 1
        } else if (line ~ /^[[:space:]]*(export[[:space:]]+)?ZSH_THEME=/ && line !~ /^[[:space:]]*(export[[:space:]]+)?ZSH_THEME=(""|'\'''\'')[[:space:]]*(#.*)?$/) {
          matched = 1
          is_zsh_theme = 1
        }
      } else if (kind == "fish") {
        if (line ~ /oh-my-posh[[:space:]]+init/ || line ~ /starship[[:space:]]+init/) {
          matched = 1
        }
      }

      if (!matched) {
        print line
        next
      }

      # Safety check: do not auto-rewrite block headers, multi-line continuations, or single-line control blocks
      if (line ~ /\\[[:space:]]*$/ || line ~ /\|[[:space:]]*$/ || line ~ /(then|do|\{)[[:space:]]*$/ || line ~ /;[[:space:]]*(fi|end|done)[[:space:]]*$/ || line ~ /\}[[:space:]]*$/) {
        print "  [manual check] " FILENAME ":" NR ": " line > wfile
        print line
        next
      }

      match(line, /^[[:space:]]*/)
      indent = substr(line, 1, RLENGTH)
      body = substr(line, RLENGTH + 1)

      if (is_zsh_theme) {
        print indent "ZSH_THEME=\"\" # [termkit-disabled] " body
      } else if (kind == "fish") {
        print indent "true # [termkit-disabled] " body
      } else {
        print indent ": # [termkit-disabled] " body
      }
      changed++
    }
    END { print changed > cfile }
  ' "$file" > "$tmp"

  local changed
  changed="$(cat "$count_file" 2>/dev/null || echo 0)"
  if [[ "$changed" -gt 0 ]]; then
    backup_file "$file"
    cat "$tmp" > "$file"
    DISABLED_TOTAL=$((DISABLED_TOTAL + changed))
    echo "Disabled $changed conflicting prompt line(s) in: $file (reversible via --uninstall)"
  fi
  if [[ -s "$warn_file" ]]; then
    echo "Warning: skipped complex multi-statement prompt line(s) in $file (runtime sanitizer will still guard):" >&2
    cat "$warn_file" >&2
  fi
  rm -f "$tmp" "$count_file" "$warn_file"
}

# Literal prefix restoration for [termkit-disabled] lines (no regex sed pitfalls)
restore_disabled_prompts() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  grep -Fq "[termkit-disabled]" "$file" || return 0

  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit.XXXXXX")"
  awk '
    {
      line = $0
      match(line, /^[[:space:]]*/)
      indent = substr(line, 1, RLENGTH)
      rest = substr(line, RLENGTH + 1)

      p1 = "ZSH_THEME=\"\" # [termkit-disabled] "
      p2 = ": # [termkit-disabled] "
      p3 = "true # [termkit-disabled] "

      if (index(rest, p1) == 1) {
        print indent substr(rest, length(p1) + 1)
      } else if (index(rest, p2) == 1) {
        print indent substr(rest, length(p2) + 1)
      } else if (index(rest, p3) == 1) {
        print indent substr(rest, length(p3) + 1)
      } else {
        print line
      }
    }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

# Idempotently insert or replace a marked block in a shell rc file (skips backup if unchanged)
upsert_block() {
  local file="$1"
  local start_m="$2"
  local end_m="$3"
  local block_content="$4"

  mkdir -p "$(dirname -- "$file")"

  if [[ -f "$file" ]] && grep -Fq "$start_m" "$file"; then
    local tmp
    tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-upsert.XXXXXX")"
    cp -f "$file" "$tmp"
    strip_marker_block "$tmp" "$start_m" "$end_m"
    printf '\n%s\n%s\n%s\n' "$start_m" "$block_content" "$end_m" >> "$tmp"
    if cmp -s "$file" "$tmp"; then
      rm -f "$tmp"
      echo "TermKit block up-to-date: $file"
      return 0
    fi
    backup_file "$file"
    cat "$tmp" > "$file"
    rm -f "$tmp"
    echo "Updated TermKit block in: $file"
    return 0
  fi

  if [[ -f "$file" ]]; then
    backup_file "$file"
  fi
  printf '\n%s\n%s\n%s\n' "$start_m" "$block_content" "$end_m" >> "$file"
  echo "Configured: $file"
}

uninstall_termkit() {
  local zdot="${ZDOTDIR:-$HOME}"
  local f
  local touched=0

  for f in "$HOME/.bashrc" "$zdot/.zshrc" "$CONFIG_HOME/fish/config.fish"; do
    if [[ -f "$f" ]]; then
      local has_m=0 has_d=0
      grep -Fq "$MARKER_START" "$f" && has_m=1 || true
      grep -Fq "[termkit-disabled]" "$f" && has_d=1 || true
      if [[ "$has_m" -eq 1 || "$has_d" -eq 1 ]]; then
        backup_file "$f"
        [[ "$has_m" -eq 1 ]] && strip_marker_block "$f" "$MARKER_START" "$MARKER_END"
        [[ "$has_d" -eq 1 ]] && restore_disabled_prompts "$f"
        echo "Restored & cleaned: $f"
        touched=1
      fi
    fi
  done

  if [[ -f "$HOME/.bash_profile" ]] && grep -Fq "$BP_MARKER_START" "$HOME/.bash_profile"; then
    backup_file "$HOME/.bash_profile"
    strip_marker_block "$HOME/.bash_profile" "$BP_MARKER_START" "$BP_MARKER_END"
    echo "Removed profile hook from: $HOME/.bash_profile"
    touched=1
  fi

  if [[ -d "$TERMKIT_CFG_DIR" ]]; then
    rm -rf "$TERMKIT_CFG_DIR"
    echo "Removed: $TERMKIT_CFG_DIR"
    touched=1
  fi
  if [[ -d "$TERMKIT_CACHE_DIR" ]]; then
    rm -rf "$TERMKIT_CACHE_DIR"
    echo "Removed: $TERMKIT_CACHE_DIR"
    touched=1
  fi

  if [[ "$touched" -eq 0 ]]; then
    echo "No managed TermKit configuration found."
  else
    echo ""
    echo "Uninstall complete (backups stamped $STAMP)."
    echo "Prompt config left at $TARGET_CONFIG (copy any *.bak-* file back if desired)."
  fi
}

run_check_preview() {
  local zdot="${ZDOTDIR:-$HOME}"
  echo "=== TermKit Environment Diagnostic (Read-Only) ==="
  echo "OS / Arch     : $OS_NAME / $ARCH_RAW"
  echo "SHELL         : ${SHELL:-unknown}"
  echo "TERM          : ${TERM:-unset}"
  echo "TERM_PROGRAM  : ${TERM_PROGRAM:-unset}"
  echo "LANG / LC_ALL : ${LANG:-unset} / ${LC_ALL:-unset}"
  if command -v starship >/dev/null 2>&1; then
    echo "Starship      : $(command -v starship) ($(starship --version 2>/dev/null | head -n 1 || echo unknown))"
  else
    echo "Starship      : NOT INSTALLED"
  fi

  local tool status_line=""
  for tool in fzf zoxide eza bat rg yazi lazygit delta btm jq fastfetch; do
    if command -v "$tool" >/dev/null 2>&1; then
      status_line="${status_line} ${tool}:ok"
    elif [[ "$tool" == "bat" ]] && command -v batcat >/dev/null 2>&1; then
      status_line="${status_line} bat:ok(batcat)"
    else
      status_line="${status_line} ${tool}:missing"
    fi
  done
  echo "CLI Tools     :${status_line}"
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
      hits="$(grep -En 'starship|oh-my-zsh|oh-my-posh|ZSH_THEME|powerlevel10k|p10k|PS1=|PROMPT=' "$f" 2>/dev/null | head -n 8 || true)"
      if [[ -n "$hits" ]]; then
        found_any=1
        echo "--- $f ---"
        printf '%s\n' "$hits"
      fi
    fi
  done
  if [[ "$found_any" -eq 0 ]]; then
    echo "(No direct prompt hooks found in standard rc files)"
  fi

  echo ""
  echo "=== Font / Glyph Compatibility Test ==="
  echo "Note: TermKit auto-uses pure ASCII on macOS Apple_Terminal & Linux TTY."
  printf '  Nerd Font : \357\200\207 user  \357\204\225 dir  \356\234\245 git  \357\201\261 status  \357\200\227 12:00  \357\211\222 2s\n'
  printf '  Pure ASCII: user  dir  git:main  !?  12:00  2s\n'

  if command -v starship >/dev/null 2>&1; then
    local cfg_nf cfg_plain
    cfg_nf="$(resolve_repo_file "starship.toml")"
    cfg_plain="$(resolve_repo_file "starship.plain.toml")"
    echo ""
    echo "=== Live Preview: default (starship.toml) ==="
    env -u STARSHIP_SHELL STARSHIP_CONFIG="$cfg_nf" starship prompt --status=0 --cmd-duration=2500 || true
    echo ""
    echo "=== Live Preview: --plain (starship.plain.toml) ==="
    env -u STARSHIP_SHELL STARSHIP_CONFIG="$cfg_plain" starship prompt --status=0 --cmd-duration=2500 || true
    echo ""
  fi
}

if [[ "$UNINSTALL_MODE" -eq 1 ]]; then
  uninstall_termkit
  exit 0
fi

if [[ "$CHECK_MODE" -eq 1 ]]; then
  run_check_preview
  exit 0
fi

# Target bin dir (zero root required for normal users)
INSTALL_BIN_DIR="$LOCAL_BIN"
if [[ "$(id -u)" -eq 0 ]]; then
  INSTALL_BIN_DIR="/usr/local/bin"
fi

# 1. Deploy Starship configs + modular TermKit shell files
CONFIG_NAME="starship.toml"
if [[ "$PLAIN_MODE" -eq 1 ]]; then
  CONFIG_NAME="starship.plain.toml"
fi

SOURCE_CONFIG="$(resolve_repo_file "$CONFIG_NAME")"
mkdir -p "$CONFIG_HOME" "$TERMKIT_CFG_DIR"

if [[ ! -f "$TARGET_CONFIG" ]] || { [[ ! "$SOURCE_CONFIG" -ef "$TARGET_CONFIG" ]] && ! cmp -s "$SOURCE_CONFIG" "$TARGET_CONFIG"; }; then
  backup_file "$TARGET_CONFIG"
  cp -f "$SOURCE_CONFIG" "$TARGET_CONFIG"
  chmod 644 "$TARGET_CONFIG"
fi

if [[ "$PLAIN_MODE" -eq 0 ]]; then
  SOURCE_PLAIN="$(resolve_repo_file "starship.plain.toml")"
  if [[ ! -f "$PLAIN_TARGET" ]] || [[ ! "$SOURCE_PLAIN" -ef "$PLAIN_TARGET" ]]; then
    cp -f "$SOURCE_PLAIN" "$PLAIN_TARGET"
    chmod 644 "$PLAIN_TARGET"
  fi
fi

for rel in config/init.zsh config/init.bash config/init.fish config/aliases.sh config/aliases.fish config/themes.conf config/theme.sh config/font.sh config/bench.sh config/clean.sh; do
  src="$(resolve_repo_file "$rel")"
  dest="$TERMKIT_CFG_DIR/$(basename -- "$rel")"
  cp -f "$src" "$dest"
  chmod 644 "$dest"
done
chmod 755 "$TERMKIT_CFG_DIR/theme.sh" "$TERMKIT_CFG_DIR/font.sh" "$TERMKIT_CFG_DIR/bench.sh" "$TERMKIT_CFG_DIR/clean.sh"

mkdir -p "$TERMKIT_CFG_DIR/eza"
src_eza_theme="$(resolve_repo_file "config/eza-theme.yml")"
cp -f "$src_eza_theme" "$TERMKIT_CFG_DIR/eza/theme.yml"
chmod 644 "$TERMKIT_CFG_DIR/eza/theme.yml"

# On WSL, configure yazi to open files via Windows explorer.exe (only if user has no custom yazi.toml)
if [[ "$IS_LINUX" -eq 1 ]] && grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
  if [[ ! -f "$CONFIG_HOME/yazi/yazi.toml" ]]; then
    mkdir -p "$CONFIG_HOME/yazi"
    cat > "$CONFIG_HOME/yazi/yazi.toml" <<'EOF'
# Generated by TermKit for WSL: open files via Windows default app without hanging xdg-open
[opener]
open = [
  { run = 'explorer.exe "$(wslpath -w "$1")"', orphan = true, desc = "Open in Windows" },
]
EOF
    chmod 644 "$CONFIG_HOME/yazi/yazi.toml"
  fi
fi

# 1b. Auto-install Homebrew on macOS when missing (safe fallback to ~/.local/bin if unavailable)
ensure_homebrew_macos() {
  [[ "$IS_MACOS" -eq 1 && "$NO_BREW" -eq 0 && "$TIER" != "minimal" ]] || return 0
  if command -v brew >/dev/null 2>&1; then
    return 0
  fi
  if ! command -v curl >/dev/null 2>&1; then
    echo "Warning: curl not found; skipping Homebrew bootstrap." >&2
    return 0
  fi

  echo "Homebrew not found on macOS; installing Homebrew (use --no-brew to skip)..."
  local brew_ok=0
  if [[ -r /dev/tty ]]; then
    if /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" < /dev/tty; then
      brew_ok=1
    fi
  else
    if NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
      brew_ok=1
    fi
  fi

  if [[ "$brew_ok" -eq 1 ]]; then
    if [[ -x "/opt/homebrew/bin/brew" ]]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [[ -x "/usr/local/bin/brew" ]]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
    echo "Homebrew ready: $(command -v brew 2>/dev/null || echo installed)"
  else
    echo "Warning: Homebrew installation did not complete; falling back to direct ~/.local/bin binaries." >&2
  fi
}

# 2. Install Starship binary
install_starship() {
  if command -v starship >/dev/null 2>&1; then
    echo "Starship ready: $(command -v starship)"
    return 0
  fi
  if [[ "$IS_GITBASH" -eq 1 ]]; then
    echo "Note: Starship not found in Git Bash PATH. Install on Windows via install-windows.ps1." >&2
    return 0
  fi

  echo "Installing Starship..."
  if [[ "$IS_MACOS" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    brew install starship && return 0
  fi

  mkdir -p "$INSTALL_BIN_DIR"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$INSTALL_BIN_DIR"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- https://starship.rs/install.sh | sh -s -- -y -b "$INSTALL_BIN_DIR"
  else
    echo "Error: curl or wget is required to install Starship." >&2
    return 1
  fi
  if [[ ":$PATH:" != *":$INSTALL_BIN_DIR:"* ]]; then
    PATH="$INSTALL_BIN_DIR:$PATH"
    export PATH
  fi
  echo "Installed Starship -> $INSTALL_BIN_DIR/starship"
}

# 3. Install pinned CLI tools (verified per-OS / per-arch lookup table, soft-fail on error)
install_tarball_binary() {
  local tool_label="$1"
  local bin_name="$2"
  local url="$3"

  ensure_temp_dir
  local arc="$TEMP_DIR/dl-${bin_name}.tar.gz"
  local ex_dir="$TEMP_DIR/ex-${bin_name}"
  rm -rf "$ex_dir"
  mkdir -p "$ex_dir" "$INSTALL_BIN_DIR"

  echo "Installing ${tool_label} -> ${INSTALL_BIN_DIR}/${bin_name}..."
  if ! download_to "$url" "$arc"; then
    echo "Warning: failed to download ${tool_label} (fallback will be used)." >&2
    return 0
  fi
  if ! tar -xzf "$arc" -C "$ex_dir" 2>/dev/null; then
    echo "Warning: failed to extract ${tool_label} (fallback will be used)." >&2
    return 0
  fi
  local found_bin
  found_bin="$(find "$ex_dir" -type f -name "$bin_name" | head -n 1 || true)"
  if [[ -z "$found_bin" ]]; then
    echo "Warning: binary '${bin_name}' not found inside archive for ${tool_label}." >&2
    return 0
  fi
  cp -f "$found_bin" "$INSTALL_BIN_DIR/$bin_name"
  chmod 755 "$INSTALL_BIN_DIR/$bin_name"
}

install_zip_binary() {
  local tool_label="$1"
  local bin_name="$2"
  local url="$3"

  ensure_temp_dir
  local arc="$TEMP_DIR/dl-${bin_name}.zip"
  local ex_dir="$TEMP_DIR/ex-${bin_name}"
  rm -rf "$ex_dir"
  mkdir -p "$ex_dir" "$INSTALL_BIN_DIR"

  echo "Installing ${tool_label} -> ${INSTALL_BIN_DIR}/${bin_name}..."
  if ! download_to "$url" "$arc"; then
    echo "Warning: failed to download ${tool_label} (optional tool skipped)." >&2
    return 0
  fi
  if command -v unzip >/dev/null 2>&1; then
    if ! unzip -qo "$arc" -d "$ex_dir" 2>/dev/null; then
      echo "Warning: failed to extract ${tool_label} via unzip." >&2
      return 0
    fi
  elif command -v python3 >/dev/null 2>&1; then
    if ! python3 -m zipfile -e "$arc" "$ex_dir" 2>/dev/null; then
      echo "Warning: failed to extract ${tool_label} via python3." >&2
      return 0
    fi
  else
    echo "Warning: unzip/python3 not found; skipped ${tool_label}." >&2
    return 0
  fi
  local found_bin
  found_bin="$(find "$ex_dir" -type f -name "$bin_name" | head -n 1 || true)"
  if [[ -z "$found_bin" ]]; then
    echo "Warning: binary '${bin_name}' not found inside archive for ${tool_label}." >&2
    return 0
  fi
  cp -f "$found_bin" "$INSTALL_BIN_DIR/$bin_name"
  chmod 755 "$INSTALL_BIN_DIR/$bin_name"
}

install_raw_binary() {
  local tool_label="$1"
  local bin_name="$2"
  local url="$3"

  mkdir -p "$INSTALL_BIN_DIR"
  echo "Installing ${tool_label} -> ${INSTALL_BIN_DIR}/${bin_name}..."
  if ! download_to "$url" "$INSTALL_BIN_DIR/$bin_name"; then
    echo "Warning: failed to download ${tool_label} (optional tool skipped)." >&2
    rm -f "$INSTALL_BIN_DIR/$bin_name"
    return 0
  fi
  chmod 755 "$INSTALL_BIN_DIR/$bin_name"
}

is_tool_skipped() {
  local tool="$1"
  [[ -z "$SKIP_TOOLS" ]] && return 1
  local item norm
  local old_ifs="$IFS"
  IFS=','
  for item in $SKIP_TOOLS; do
    IFS="$old_ifs"
    item="$(printf '%s' "$item" | tr '[:upper:]' '[:lower:]' | tr -d ' ')"
    case "$item" in
      rg) norm="ripgrep" ;;
      btm) norm="bottom" ;;
      git-delta) norm="delta" ;;
      lg) norm="lazygit" ;;
      *) norm="$item" ;;
    esac
    if [[ "$norm" == "$tool" ]]; then
      return 0
    fi
  done
  IFS="$old_ifs"
  return 1
}

install_single_tool() {
  local tool="$1"

  if is_tool_skipped "$tool"; then
    echo "Skipped (via --skip): $tool"
    return 0
  fi

  # Skip if already installed
  case "$tool" in
    bat)
      if command -v bat >/dev/null 2>&1 || command -v batcat >/dev/null 2>&1; then
        return 0
      fi
      ;;
    ripgrep)
      if command -v rg >/dev/null 2>&1; then
        return 0
      fi
      ;;
    bottom)
      if command -v btm >/dev/null 2>&1; then
        return 0
      fi
      ;;
    *)
      if command -v "$tool" >/dev/null 2>&1; then
        return 0
      fi
      ;;
  esac

  if [[ "$IS_GITBASH" -eq 1 ]]; then
    return 0
  fi

  # macOS with Homebrew: cleanest universal path
  if [[ "$IS_MACOS" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    local brew_pkg="$tool"
    [[ "$tool" == "delta" ]] && brew_pkg="git-delta"
    echo "Installing $brew_pkg via Homebrew..."
    brew install "$brew_pkg" || echo "Warning: brew install $brew_pkg failed (fallback will be used)." >&2
    return 0
  fi

  if [[ -z "$ARCH_RUST" ]]; then
    echo "Warning: unsupported architecture ($ARCH_RAW) for direct $tool download; skipping." >&2
    return 0
  fi

  local url="" bin_name="$tool" kind="tar"
  local arch_lg="x86_64"
  [[ "$ARCH_GO" == "arm64" ]] && arch_lg="arm64"

  if [[ "$IS_LINUX" -eq 1 ]]; then
    case "$tool" in
      fzf)
        url="https://github.com/junegunn/fzf/releases/download/v${VER_FZF}/fzf-${VER_FZF}-linux_${ARCH_GO}.tar.gz"
        ;;
      zoxide)
        url="https://github.com/ajeetdsouza/zoxide/releases/download/v${VER_ZOXIDE}/zoxide-${VER_ZOXIDE}-${ARCH_RUST}-unknown-linux-musl.tar.gz"
        ;;
      eza)
        if [[ "$ARCH_RUST" == "x86_64" ]]; then
          url="https://github.com/eza-community/eza/releases/download/v${VER_EZA}/eza_x86_64-unknown-linux-musl.tar.gz"
        else
          url="https://github.com/eza-community/eza/releases/download/v${VER_EZA}/eza_aarch64-unknown-linux-gnu.tar.gz"
        fi
        ;;
      bat)
        if [[ "$ARCH_RUST" == "x86_64" ]]; then
          url="https://github.com/sharkdp/bat/releases/download/v${VER_BAT}/bat-v${VER_BAT}-x86_64-unknown-linux-musl.tar.gz"
        else
          url="https://github.com/sharkdp/bat/releases/download/v${VER_BAT}/bat-v${VER_BAT}-aarch64-unknown-linux-gnu.tar.gz"
        fi
        ;;
      ripgrep)
        bin_name="rg"
        if [[ "$ARCH_RUST" == "x86_64" ]]; then
          url="https://github.com/BurntSushi/ripgrep/releases/download/${VER_RIPGREP}/ripgrep-${VER_RIPGREP}-x86_64-unknown-linux-musl.tar.gz"
        else
          url="https://github.com/BurntSushi/ripgrep/releases/download/${VER_RIPGREP}/ripgrep-${VER_RIPGREP}-aarch64-unknown-linux-gnu.tar.gz"
        fi
        ;;
      yazi)
        kind="zip"
        url="https://github.com/sxyazi/yazi/releases/download/v${VER_YAZI}/yazi-${ARCH_RUST}-unknown-linux-musl.zip"
        ;;
      lazygit)
        url="https://github.com/jesseduffield/lazygit/releases/download/v${VER_LAZYGIT}/lazygit_${VER_LAZYGIT}_Linux_${arch_lg}.tar.gz"
        ;;
      delta)
        if [[ "$ARCH_RUST" == "x86_64" ]]; then
          url="https://github.com/dandavison/delta/releases/download/${VER_DELTA}/delta-${VER_DELTA}-x86_64-unknown-linux-musl.tar.gz"
        else
          url="https://github.com/dandavison/delta/releases/download/${VER_DELTA}/delta-${VER_DELTA}-aarch64-unknown-linux-gnu.tar.gz"
        fi
        ;;
      bottom)
        bin_name="btm"
        url="https://github.com/ClementTsang/bottom/releases/download/${VER_BOTTOM}/bottom_${ARCH_RUST}-unknown-linux-musl.tar.gz"
        ;;
      jq)
        kind="raw"
        url="https://github.com/jqlang/jq/releases/download/jq-${VER_JQ}/jq-linux-${ARCH_GO}"
        ;;
      fastfetch)
        if [[ "$ARCH_RUST" == "x86_64" ]]; then
          url="https://github.com/fastfetch-cli/fastfetch/releases/download/${VER_FASTFETCH}/fastfetch-linux-amd64-polyfilled.tar.gz"
        else
          url="https://github.com/fastfetch-cli/fastfetch/releases/download/${VER_FASTFETCH}/fastfetch-linux-aarch64-polyfilled.tar.gz"
        fi
        ;;
    esac
  elif [[ "$IS_MACOS" -eq 1 ]]; then
    case "$tool" in
      fzf)
        url="https://github.com/junegunn/fzf/releases/download/v${VER_FZF}/fzf-${VER_FZF}-darwin_${ARCH_GO}.tar.gz"
        ;;
      zoxide)
        url="https://github.com/ajeetdsouza/zoxide/releases/download/v${VER_ZOXIDE}/zoxide-${VER_ZOXIDE}-${ARCH_RUST}-apple-darwin.tar.gz"
        ;;
      ripgrep)
        bin_name="rg"
        url="https://github.com/BurntSushi/ripgrep/releases/download/${VER_RIPGREP}/ripgrep-${VER_RIPGREP}-${ARCH_RUST}-apple-darwin.tar.gz"
        ;;
      yazi)
        kind="zip"
        url="https://github.com/sxyazi/yazi/releases/download/v${VER_YAZI}/yazi-${ARCH_RUST}-apple-darwin.zip"
        ;;
      lazygit)
        url="https://github.com/jesseduffield/lazygit/releases/download/v${VER_LAZYGIT}/lazygit_${VER_LAZYGIT}_Darwin_${arch_lg}.tar.gz"
        ;;
      delta)
        url="https://github.com/dandavison/delta/releases/download/${VER_DELTA}/delta-${VER_DELTA}-${ARCH_RUST}-apple-darwin.tar.gz"
        ;;
      bottom)
        bin_name="btm"
        url="https://github.com/ClementTsang/bottom/releases/download/${VER_BOTTOM}/bottom_${ARCH_RUST}-apple-darwin.tar.gz"
        ;;
      jq)
        kind="raw"
        url="https://github.com/jqlang/jq/releases/download/jq-${VER_JQ}/jq-macos-${ARCH_GO}"
        ;;
      fastfetch)
        url="https://github.com/fastfetch-cli/fastfetch/releases/download/${VER_FASTFETCH}/fastfetch-macos-universal.tar.gz"
        ;;
      bat)
        if [[ "$ARCH_RUST" == "x86_64" ]]; then
          url="https://github.com/sharkdp/bat/releases/download/v${VER_BAT}/bat-v${VER_BAT}-x86_64-apple-darwin.tar.gz"
        else
          echo "Note: bat has no direct macOS arm64 tarball; install Homebrew or use cat fallback." >&2
          return 0
        fi
        ;;
      eza)
        echo "Note: eza on macOS requires Homebrew (brew install eza); using colored ls fallback." >&2
        return 0
        ;;
    esac
  fi

  if [[ -n "$url" ]]; then
    case "$kind" in
      zip) install_zip_binary "$tool" "$bin_name" "$url" ;;
      raw) install_raw_binary "$tool" "$bin_name" "$url" ;;
      *) install_tarball_binary "$tool" "$bin_name" "$url" ;;
    esac
  fi
}

install_cli_tools() {
  local tools=""
  case "$TIER" in
    full) tools="fzf zoxide eza bat ripgrep yazi lazygit delta bottom jq fastfetch" ;;
    standard) tools="fzf zoxide" ;;
    minimal) return 0 ;;
  esac

  local t
  for t in $tools; do
    install_single_tool "$t"
  done
}

# 4. Install lightweight Zsh plugins as flat tarballs (no git / no plugin manager)
install_zsh_plugin_tarball() {
  local name="$1"
  local url="$2"
  local check_file="$3"

  local p
  for p in \
    "$TERMKIT_PLUGIN_DIR/$name/$check_file" \
    "/opt/homebrew/share/$name/$check_file" \
    "/usr/local/share/$name/$check_file" \
    "/usr/share/$name/$check_file"; do
    if [[ -r "$p" ]]; then
      return 0
    fi
  done

  ensure_temp_dir
  local arc="$TEMP_DIR/plugin-${name}.tar.gz"
  local ex_dir="$TEMP_DIR/plugin-ex-${name}"
  rm -rf "$ex_dir"
  mkdir -p "$ex_dir" "$TERMKIT_PLUGIN_DIR"

  echo "Installing Zsh plugin: $name..."
  if ! download_to "$url" "$arc"; then
    echo "Warning: failed to download $name; skipping." >&2
    return 0
  fi
  if ! tar -xzf "$arc" -C "$ex_dir" 2>/dev/null; then
    echo "Warning: failed to extract $name; skipping." >&2
    return 0
  fi
  local top_dir
  top_dir="$(find "$ex_dir" -mindepth 1 -maxdepth 1 -type d | head -n 1 || true)"
  if [[ -n "$top_dir" ]] && [[ -f "$top_dir/$check_file" ]]; then
    rm -rf "$TERMKIT_PLUGIN_DIR/$name"
    mv "$top_dir" "$TERMKIT_PLUGIN_DIR/$name"
  fi
}

install_zsh_plugins() {
  [[ "$TIER" == "minimal" || "$NO_ZSH_PLUGINS" -eq 1 ]] && return 0
  install_zsh_plugin_tarball \
    "zsh-autosuggestions" \
    "https://github.com/zsh-users/zsh-autosuggestions/archive/refs/tags/${VER_ZSH_AS}.tar.gz" \
    "zsh-autosuggestions.zsh"
  install_zsh_plugin_tarball \
    "zsh-syntax-highlighting" \
    "https://github.com/zsh-users/zsh-syntax-highlighting/archive/refs/tags/${VER_ZSH_SH}.tar.gz" \
    "zsh-syntax-highlighting.zsh"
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

if [[ "$NO_INSTALL" -eq 0 ]]; then
  ensure_homebrew_macos
  install_starship
  if [[ "$NO_TOOLS" -eq 0 ]]; then
    install_cli_tools
  fi
  if should_configure_zsh; then
    install_zsh_plugins
  fi
fi

# 5. Neutralize conflicting prompt lines & write thin 3-line rc hooks
PLAIN_EXPORT_POSIX=""
PLAIN_EXPORT_FISH=""
if [[ "$PLAIN_MODE" -eq 1 ]]; then
  PLAIN_EXPORT_POSIX="export TERMKIT_PLAIN=1
"
  PLAIN_EXPORT_FISH="set -gx TERMKIT_PLAIN 1
"
fi

configure_bash() {
  disable_conflicting_prompts "$HOME/.bashrc" "posix"
  local block="${PLAIN_EXPORT_POSIX}[ -r \"\${XDG_CONFIG_HOME:-\$HOME/.config}/termkit/init.bash\" ] && . \"\${XDG_CONFIG_HOME:-\$HOME/.config}/termkit/init.bash\""
  upsert_block "$HOME/.bashrc" "$MARKER_START" "$MARKER_END" "$block"

  if [[ "$IS_MACOS" -eq 1 ]] || [[ "$IS_GITBASH" -eq 1 ]]; then
    if [[ ! -f "$HOME/.bash_profile" ]] || ! grep -Fq ".bashrc" "$HOME/.bash_profile"; then
      local bp_block
      bp_block="$(cat <<'EOF'
if [ -f "$HOME/.bashrc" ]; then
  . "$HOME/.bashrc"
fi
EOF
)"
      upsert_block "$HOME/.bash_profile" "$BP_MARKER_START" "$BP_MARKER_END" "$bp_block"
    fi
  fi
}

configure_zsh() {
  local zdot="${ZDOTDIR:-$HOME}"
  disable_conflicting_prompts "$zdot/.zshrc" "posix"
  local block="${PLAIN_EXPORT_POSIX}[[ -r \"\${XDG_CONFIG_HOME:-\$HOME/.config}/termkit/init.zsh\" ]] && source \"\${XDG_CONFIG_HOME:-\$HOME/.config}/termkit/init.zsh\""
  upsert_block "$zdot/.zshrc" "$MARKER_START" "$MARKER_END" "$block"
}

configure_fish() {
  local fish_config="$CONFIG_HOME/fish/config.fish"
  disable_conflicting_prompts "$fish_config" "fish"
  local block="${PLAIN_EXPORT_FISH}test -r \"\$HOME/.config/termkit/init.fish\"; and source \"\$HOME/.config/termkit/init.fish\""
  if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
    block="${PLAIN_EXPORT_FISH}test -r \"${CONFIG_HOME}/termkit/init.fish\"; and source \"${CONFIG_HOME}/termkit/init.fish\""
  fi
  upsert_block "$fish_config" "$MARKER_START" "$MARKER_END" "$block"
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

# Optional: apply Ghostty theme ONLY when explicitly requested via --theme
if [[ -n "$THEME_NAME" ]] && [[ -x "$TERMKIT_CFG_DIR/theme.sh" ]]; then
  bash "$TERMKIT_CFG_DIR/theme.sh" "$THEME_NAME" || true
fi

# Optional: install Nerd Font v3/v2 ONLY when explicitly requested via --font
if [[ -n "$FONT_CHOICE" ]] && [[ -x "$TERMKIT_CFG_DIR/font.sh" ]]; then
  bash "$TERMKIT_CFG_DIR/font.sh" "$FONT_CHOICE" || true
fi

# Optional: clean duplicate legacy hooks ONLY when explicitly requested via --clean
if [[ "$CLEAN_MODE" -eq 1 ]] && [[ -x "$TERMKIT_CFG_DIR/clean.sh" ]]; then
  if should_configure_zsh; then
    TERMKIT_CLEAN_SHELL=zsh bash "$TERMKIT_CFG_DIR/clean.sh" auto || true
  fi
  if should_configure_bash; then
    TERMKIT_CLEAN_SHELL=bash bash "$TERMKIT_CFG_DIR/clean.sh" auto || true
  fi
  if should_configure_fish; then
    TERMKIT_CLEAN_SHELL=fish bash "$TERMKIT_CFG_DIR/clean.sh" auto || true
  fi
fi

# Clear stale init cache so next shell open generates fresh cached hooks
rm -rf "$TERMKIT_CACHE_DIR"

echo ""
echo "TermKit installed! (tier: $TIER, prompt: $CONFIG_NAME)"
echo "  Config : $TARGET_CONFIG & $TERMKIT_CFG_DIR/"
echo "  Backup : *.bak-$STAMP"
if [[ "$DISABLED_TOTAL" -gt 0 ]]; then
  echo "  Notice : Safely disabled $DISABLED_TOTAL conflicting prompt line(s)."
fi
echo "  Restore: curl -fsSL https://raw.githubusercontent.com/${DEFAULT_REPO}/${DEFAULT_BRANCH}/install.sh | bash -s -- --uninstall"
echo "  Help   : Reopen your terminal and run 'termkit --help' (or 'termkit status')."
