# TermKit curated aliases & helpers for Bash (3.2+) and Zsh.
# Rule: NEVER override system primitives (ls, cat, cd, rm, grep, find) so scripts & AI tools stay safe.

# Clear any pre-existing aliases (e.g. Ubuntu/Debian default `alias ll='ls -alF'` or OMZ `gst`)
# before defining functions, otherwise Bash/Zsh expands the alias and throws a syntax error on `name() {`.
for _tk_fn in .. l ll la lt bcat y fm lg mkcd ff ports gst gd gds glog termkit; do
  unalias "$_tk_fn" 2>/dev/null || true
done
unset _tk_fn

_termkit_is_plain() {
  [ "${TERMKIT_PLAIN:-0}" = "1" ] \
    || [ "${TERMKIT_AUTO_PLAIN:-0}" = "1" ] \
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
  local level=2
  case "${1:-}" in
    -[1-9]|-[1-9][0-9]*)
      level="${1#-}"
      shift
      ;;
    [1-9]|[1-9][0-9]*)
      level="$1"
      shift
      ;;
    -L)
      if [ $# -ge 2 ]; then
        level="$2"
        shift 2
      fi
      ;;
  esac
  if command -v eza >/dev/null 2>&1; then
    _termkit_eza --tree --level="$level" --group-directories-first -I .git "$@"
  elif command -v tree >/dev/null 2>&1; then
    tree -L "$level" -I .git "$@"
  else
    command find "${1:-.}" -maxdepth "$level" -not -path '*/.*'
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

# --- Interactive File Manager with Image Preview (y -> yazi, cd on quit) ---
y() {
  if ! command -v yazi >/dev/null 2>&1; then
    echo "yazi is not installed. Run 'termkit update --full' or install yazi." >&2
    return 1
  fi
  local tmp cwd
  tmp="$(mktemp "${TMPDIR:-/tmp}/yazi-cwd.XXXXXX")"
  yazi "$@" --cwd-file="$tmp"
  cwd="$(cat -- "$tmp" 2>/dev/null || true)"
  if [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
    builtin cd -- "$cwd"
  fi
  rm -f -- "$tmp"
}

# --- Open in System File Manager / Default App (fm [path]) ---
fm() {
  local target="${1:-.}"
  local os_name
  os_name="$(uname -s 2>/dev/null || echo Unknown)"
  if [ "$os_name" = "Darwin" ]; then
    open "$target"
  elif [ "$os_name" = "Linux" ] && grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null && command -v explorer.exe >/dev/null 2>&1 && command -v wslpath >/dev/null 2>&1; then
    explorer.exe "$(wslpath -w "$target")" >/dev/null 2>&1 || true
  elif case "$os_name" in MINGW*|MSYS*|CYGWIN*) true ;; *) false ;; esac; then
    if command -v cygpath >/dev/null 2>&1; then
      explorer.exe "$(cygpath -w "$target")" >/dev/null 2>&1 || true
    else
      explorer.exe "$target" >/dev/null 2>&1 || true
    fi
  elif command -v xdg-open >/dev/null 2>&1; then
    (nohup xdg-open "$target" >/dev/null 2>&1 &)
  else
    echo "fm: no GUI file manager available in this session." >&2
    return 1
  fi
}

# --- Navigation (.. [N], ...) ---
..() {
  local n="${1:-1}"
  case "$n" in
    -[1-9]|-[1-9][0-9]*) n="${n#-}" ;;
    [1-9]|[1-9][0-9]*) ;;
    *)
      echo "Usage: .. [levels]" >&2
      return 1
      ;;
  esac
  local target=".."
  local i=1
  while [ "$i" -lt "$n" ]; do
    target="$target/.."
    i=$((i + 1))
  done
  cd "$target"
}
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
    echo "Usage: ff <name-pattern> [dir]" >&2
    return 1
  fi
  local pattern="$1"
  local dir="${2:-.}"
  if command -v rg >/dev/null 2>&1; then
    rg --files --hidden -g '!.git' -- "$dir" | rg -i -- "$pattern"
  else
    command find "$dir" -not -path '*/.git/*' -iname "*$pattern*" 2>/dev/null
  fi
}

ports() {
  local raw=""
  if [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
    raw="$(lsof -iTCP -sTCP:LISTEN -P -n)"
  elif command -v ss >/dev/null 2>&1; then
    raw="$(ss -tulpn)"
  elif command -v netstat >/dev/null 2>&1; then
    raw="$(netstat -tulpn)"
  else
    echo "ports: neither ss, lsof, nor netstat is available" >&2
    return 1
  fi
  if [ $# -eq 0 ]; then
    printf '%s\n' "$raw"
  else
    local q
    q="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
    printf '%s\n' "$raw" | awk -v q="$q" 'NR == 1 || index(tolower($0), q) > 0'
  fi
}

# --- Git Inspection & TUI (gst, gd, gds, glog, lg) ---
gst() { git status -sb "$@"; }
gd() { git diff "$@"; }
gds() { git diff --staged "$@"; }
glog() {
  local n=20
  case "${1:-}" in
    -[1-9]|-[1-9][0-9]*)
      n="${1#-}"
      shift
      ;;
    [1-9]|[1-9][0-9]*)
      n="$1"
      shift
      ;;
    -n)
      if [ $# -ge 2 ]; then
        n="$2"
        shift 2
      fi
      ;;
  esac
  git log --oneline --graph --decorate -n "$n" "$@"
}
lg() {
  if ! command -v lazygit >/dev/null 2>&1; then
    echo "lazygit is not installed. Run 'termkit update --full' or install lazygit." >&2
    return 1
  fi
  lazygit "$@"
}

# --- Standard TermKit CLI (termkit --help [-cn] | status | mode | refresh | --version) ---
_termkit_help_cn() {
  cat <<'EOF'
TermKit v2.0 — 轻量跨平台终端提效工具箱（系统原语 ls/cat/cd/rm/grep/find 未改动）

用法:
  termkit --help [-cn]              查看速查表（加 -cn 显示中文说明）
  termkit status                    查看当前终端、模式、生效配置及工具状态
  termkit bench [次数]              全方位启动与提示符延迟体检（默认测 3 次）
  termkit clean [backups|restore]   交互式清理旧 rc 钩子；加 backups [all] 清理多余备份文件
  termkit mode <auto|plain|nf2|nf3> 切换当前终端窗口图标模式（auto 无字体自动切 ASCII）
  termkit font [list|nf3|nf2|reset] 按需安装 Nerd Font v3/v2（默认不装，免 root）
  termkit theme [list|<主题>|install-all|reset] 切换/导入/还原 Ghostty 配色主题
  termkit update [--full]           手动拉取最新配置（默认仅更配置，加 --full 同步工具）
  termkit refresh                   清理缓存的 Shell 初始化脚本（下次开壳自动重建）
  termkit --version                 查看版本

快捷命令:
  查看与列表
    l  [路径]          紧凑横向多列网格              (eza -> ls -C)
    ll [路径]          详情列表（不含隐藏文件）      (eza -> ls -lh)
    la [路径]          详情列表（包含隐藏文件）      (eza -> ls -lAh)
    lt [-N] [路径]     目录树（默认 2 层，如 lt -3） (eza -> tree -> find)
    bcat <文件>        语法高亮查看（无边框易复制）  (bat/batcat -> cat)
    y  [路径]          交互式文件管理器（支持看图）  (yazi，按 q 退出并切目录)
    fm [路径]          用系统文件管理器打开当前目录  (Finder / Explorer / xdg-open)

  导航与搜索
    .. [N] / ...       向上跳 1 或 N 级 / 上 2 级    (如 .. 3)
    z / zi             智能目录跳转 / 交互选择目录   (zoxide)
    Ctrl+R / Ctrl+T    模糊搜索历史命令 / 模糊选文件 (fzf)
    mkcd <目录>        创建目录并立即进入
    ff <词> [目录]     按文件名递归查找              (rg -> find)
    ports [过滤词]     查监听 TCP 端口（如 ports 3000）(lsof / ss / netstat)
    btm / jq           系统性能监控 TUI / JSON 处理  (bottom / jq)
    fastfetch          系统软硬件信息概览（按需手动）(0 登录刷屏开销)

  Git（只读查询 + TUI）
    gst                git status -sb
    gd / gds           git diff / --staged（装 delta 后自动高亮）
    glog [-N]          紧凑提交图（默认 20 条，如 glog -5）
    lg                 交互式 Git TUI                (lazygit)

终端配色主题（Ghostty，按需手动，不改默认安装）:
  termkit theme list                列出全部内置主题
  termkit theme <主题ID>            一键应用主题（如 termkit theme tokyo-night）
  termkit theme install-all         写入全部 9 套主题文件供自由切换
  termkit theme reset               一键还原回应用主题前的配置
  内置主题: tokyo-night | termius-dark | aura | one-dark | one-light
            github-dark | github-light | catppuccin-mocha | kanagawa | macos-glass(macOS原生玻璃)

字体管理（按需手动，无字体时 auto 自动降级为纯 ASCII）:
  termkit font list                 查看本机字体检测状态与可选版本
  termkit font nf3                  安装 JetBrainsMono Nerd Font v3（推荐，~9.5 MB）
  termkit font nf2                  安装 JetBrainsMono Nerd Font v2（经典 BMP，~9.3 MB）
  termkit font reset                卸载 TermKit 管理的字体并还原配置

卸载与一键还原:
  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
EOF
}

termkit() {
  local cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
  case "${1:-help}" in
    -cn|--cn|--help-cn|help-cn)
      _termkit_help_cn
      ;;
    ""|-h|--help|help)
      if [ "${2:-}" = "-cn" ] || [ "${2:-}" = "--cn" ] || [ "${2:-}" = "cn" ]; then
        _termkit_help_cn
        return 0
      fi
      cat <<'EOF'
TermKit v2.0 — Cross-platform terminal toolkit (ls/cat/cd/rm/grep/find are untouched)

Usage:
  termkit --help [-cn]              Show this quick reference (add -cn for Chinese)
  termkit status                    Show terminal mode, active config & tool status
  termkit bench [N]                 Benchmark shell startup, prompt render & slow rc hooks
  termkit clean [backups|restore]   Interactive rc cleaner; 'clean backups [all]' prunes *.bak-*
  termkit mode <auto|plain|nf2|nf3> Switch icon mode (auto falls back to ASCII if no NF)
  termkit font [list|nf3|nf2|reset] Opt-in Nerd Font v3/v2 installer (user-local)
  termkit theme [list|<id>|install-all|reset]   Apply/install/reset Ghostty theme
  termkit update [--full]           Manually pull latest TermKit configs (--full checks tools)
  termkit refresh                   Clear cached shell init scripts
  termkit --version                 Show TermKit version

Shortcuts:
  View & List
    l  [path]          Compact horizontal grid list      (eza -> ls -C)
    ll [path]          Long list with sizes & git status (eza -> ls)
    la [path]          Long list including hidden files  (eza -> ls -A)
    lt [-N] [path]     Directory tree (default 2, e.g. lt -3) (eza -> tree -> find)
    bcat <file>        Syntax-highlighted copy-safe view (bat/batcat -> cat)
    y  [path]          Interactive file & image manager  (yazi, cd on quit)
    fm [path]          Open path in system file manager  (Finder / Explorer / xdg-open)

  Navigation & Search
    .. [N] / ...       Up 1 or N dirs / up 2 dirs    (e.g. .. 3)
    z / zi             Smart directory jump / interactive picker (zoxide)
    Ctrl+R / Ctrl+T    Fuzzy command history / file finder       (fzf)
    mkcd <dir>         Create directory and cd into it
    ff <pat> [dir]     Fast filename search (rg -> find)
    ports [filter]     List listening TCP ports (e.g. ports 3000)
    btm / jq           System monitor TUI / JSON processor (bottom / jq)
    fastfetch          System hardware/OS summary (on-demand, never on login)

  Git (read-only + TUI)
    gst                git status -sb
    gd / gds           git diff / --staged (auto-highlighted by delta)
    glog [-N]          Compact graph log (default 20, e.g. glog -5)
    lg                 Interactive Git TUI (lazygit)

Terminal Themes (Ghostty, opt-in):
  termkit theme list                List all built-in themes
  termkit theme <id>                Apply theme now (e.g. termkit theme tokyo-night)
  termkit theme install-all         Install all 9 theme files for switching
  termkit theme reset               Restore previous Ghostty config
  Themes: tokyo-night | termius-dark | aura | one-dark | one-light
          github-dark | github-light | catppuccin-mocha | kanagawa | macos-glass(macOS)

Nerd Font Manager (opt-in; auto falls back to ASCII when no Nerd Font found):
  termkit font list                 Check detected Nerd Font status & options
  termkit font nf3                  Install JetBrainsMono Nerd Font v3 (~9.5 MB)
  termkit font nf2                  Install JetBrainsMono Nerd Font v2 (~9.3 MB)
  termkit font reset                Remove TermKit-managed fonts & restore config

Uninstall / Restore:
  curl -fsSL https://raw.githubusercontent.com/zaynlee-Z/termkit/main/install.sh | bash -s -- --uninstall
EOF
      ;;
    -v|--version|version)
      echo "termkit 2.0.0"
      ;;
    status)
      local active_cfg="${STARSHIP_CONFIG:-$cfg_home/starship.toml}"
      local mode="nf3 (native)"
      if [ "${TERMKIT_AUTO_PLAIN:-0}" = "1" ]; then
        mode="plain-ascii (auto: no Nerd Font; run 'termkit font nf3')"
      elif _termkit_is_plain; then
        mode="plain-ascii"
      elif [ "${EZA_CONFIG_DIR:-}" = "$cfg_home/termkit/eza" ]; then
        mode="nf2 (universal)"
      fi
      echo "TermKit Status"
      echo "  Terminal : ${TERM_PROGRAM:-unset} (TERM=${TERM:-unset})"
      echo "  Mode     : $mode"
      echo "  Config   : $active_cfg"
      local t line=""
      for t in starship fzf zoxide eza bat rg yazi lazygit delta btm jq fastfetch; do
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
    mode)
      case "${2:-}" in
        "")
          echo "Usage: termkit mode <auto|plain|nf2|nf3>"
          echo "  auto   Auto-route by terminal & installed Nerd Font (falls back to ASCII if none)"
          echo "  plain  Pure ASCII (no icons) for current window"
          echo "  nf2    Universal Nerd Font v2/v3 BMP icons for current window"
          echo "  nf3    Native eza Nerd Font v3 icons for current window"
          ;;
        auto)
          unset TERMKIT_PLAIN TERMKIT_AUTO_PLAIN STARSHIP_CONFIG EZA_CONFIG_DIR
          if [ "${TERM_PROGRAM:-}" = "Apple_Terminal" ] || [ "${TERM:-}" = "linux" ]; then
            unset EZA_ICONS_AUTO
            [ -f "$cfg_home/starship.plain.toml" ] && export STARSHIP_CONFIG="$cfg_home/starship.plain.toml"
            echo "TermKit mode -> auto (plain-ascii for ${TERM_PROGRAM:-$TERM})"
          elif [ "${TERM_PROGRAM:-}" = "ghostty" ] || [ "${TERM_PROGRAM:-}" = "WezTerm" ]; then
            echo "TermKit mode -> auto (nf3 native for $TERM_PROGRAM)"
          elif [ "${TERM_PROGRAM:-}" = "Termius" ] || [ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ]; then
            if [ ! -f "$cfg_home/eza/theme.yml" ] && [ -f "$cfg_home/termkit/eza/theme.yml" ]; then
              export EZA_CONFIG_DIR="$cfg_home/termkit/eza"
            fi
            echo "TermKit mode -> auto (nf2 universal for ${TERM_PROGRAM:-SSH})"
          else
            local detected="nf2" saved=""
            if [ -r "$cfg_home/termkit/font.sh" ]; then
              detected="$(bash "$cfg_home/termkit/font.sh" detect 2>/dev/null || echo nf2)"
            fi
            [ -r "$cfg_home/termkit/font.state" ] && IFS= read -r saved < "$cfg_home/termkit/font.state"
            if [ "$detected" = "none" ]; then
              export TERMKIT_AUTO_PLAIN=1
              unset EZA_ICONS_AUTO
              [ -f "$cfg_home/starship.plain.toml" ] && export STARSHIP_CONFIG="$cfg_home/starship.plain.toml"
              echo "TermKit mode -> auto (plain-ascii: no Nerd Font detected; run 'termkit font nf3' or 'termkit font nf2')"
            elif [ "$detected" = "nf3" ] && [ "$saved" = "nf3" ]; then
              echo "TermKit mode -> auto (nf3 native)"
            else
              if [ ! -f "$cfg_home/eza/theme.yml" ] && [ -f "$cfg_home/termkit/eza/theme.yml" ]; then
                export EZA_CONFIG_DIR="$cfg_home/termkit/eza"
              fi
              echo "TermKit mode -> auto (nf2 universal)"
            fi
          fi
          ;;
        plain|ascii)
          export TERMKIT_PLAIN=1
          unset TERMKIT_AUTO_PLAIN EZA_ICONS_AUTO
          [ -f "$cfg_home/starship.plain.toml" ] && export STARSHIP_CONFIG="$cfg_home/starship.plain.toml"
          echo "TermKit mode -> plain-ascii (current window)"
          ;;
        nf2|v2)
          unset TERMKIT_PLAIN TERMKIT_AUTO_PLAIN
          export STARSHIP_CONFIG="$cfg_home/starship.toml"
          [ -f "$cfg_home/termkit/eza/theme.yml" ] && export EZA_CONFIG_DIR="$cfg_home/termkit/eza"
          echo "TermKit mode -> nf2 universal (current window)"
          printf '  Sample(v2): \356\236\225 shell  \357\202\204 key  \357\214\210 docker  \357\201\273 dir\n'
          if [ "${TERM_PROGRAM:-}" = "Apple_Terminal" ] || [ "${TERM:-}" = "linux" ]; then
            echo "  Note: ${TERM_PROGRAM:-$TERM} usually lacks Nerd Font. If icons look broken, run 'termkit mode auto'."
          fi
          ;;
        nf3|v3)
          unset TERMKIT_PLAIN TERMKIT_AUTO_PLAIN EZA_CONFIG_DIR
          export STARSHIP_CONFIG="$cfg_home/starship.toml"
          echo "TermKit mode -> nf3 native (current window)"
          printf '  Sample(v3): \363\261\206\203 bash  \363\260\211\214 contacts  \363\260\241\257 file\n'
          if [ "${TERM_PROGRAM:-}" != "ghostty" ] && [ "${TERM_PROGRAM:-}" != "WezTerm" ]; then
            echo "  Note: If icons above show as diamonds/boxes, run 'termkit mode nf2' or 'termkit mode auto'."
          fi
          ;;
        *)
          echo "termkit mode: unknown mode '$2' (expected: auto|plain|nf2|nf3)" >&2
          return 1
          ;;
      esac
      ;;
    font)
      if [ -r "$cfg_home/termkit/font.sh" ]; then
        bash "$cfg_home/termkit/font.sh" "${2:-list}" || return 1
        case "${2:-}" in
          nf3|v3|3|jetbrains-nf3) termkit mode nf3 ;;
          nf2|v2|2|jetbrains-nf2) termkit mode nf2 ;;
          reset|restore|uninstall|remove) termkit mode auto ;;
        esac
      else
        echo "termkit font: font.sh not found. Run 'termkit update'." >&2
        return 1
      fi
      ;;
    theme)
      if [ -r "$cfg_home/termkit/theme.sh" ]; then
        bash "$cfg_home/termkit/theme.sh" "${2:-list}"
      else
        echo "termkit theme: theme.sh not found. Run 'termkit update'." >&2
        return 1
      fi
      ;;
    update)
      shift
      local update_url="https://raw.githubusercontent.com/${TERMKIT_REPO:-zaynlee-Z/termkit}/${TERMKIT_BRANCH:-main}/install.sh"
      if [ $# -eq 0 ]; then
        curl -fsSL --retry 3 "$update_url" | bash -s -- --no-install || return 1
      else
        curl -fsSL --retry 3 "$update_url" | bash -s -- "$@" || return 1
      fi
      if [ -r "$cfg_home/termkit/aliases.sh" ]; then
        # shellcheck disable=SC1090
        . "$cfg_home/termkit/aliases.sh"
      fi
      echo "Reloaded aliases in current window (reopen terminal if prompt/init changed)."
      ;;
    clean)
      if [ -r "$cfg_home/termkit/clean.sh" ]; then
        local _cur_sh="bash"
        [ -n "${ZSH_VERSION:-}" ] && _cur_sh="zsh"
        TERMKIT_CLEAN_SHELL="$_cur_sh" bash "$cfg_home/termkit/clean.sh" "${2:-}" "${3:-}"
      else
        echo "termkit clean: clean.sh not found. Run 'termkit update'." >&2
        return 1
      fi
      ;;
    bench)
      if [ -r "$cfg_home/termkit/bench.sh" ]; then
        local _cur_sh="bash"
        [ -n "${ZSH_VERSION:-}" ] && _cur_sh="zsh"
        TERMKIT_BENCH_SHELL="$_cur_sh" bash "$cfg_home/termkit/bench.sh" "${2:-3}"
      else
        echo "termkit bench: bench.sh not found. Run 'termkit update'." >&2
        return 1
      fi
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
