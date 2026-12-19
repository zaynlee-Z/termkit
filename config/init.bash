# TermKit Bash initialization (~/.config/termkit/init.bash)
# Compatible with macOS Bash 3.2+ and Linux/WSL Bash 4/5+.
# Interactive-only, zero network calls, zero login banners, fast cached tool init.

case $- in
  *i*) ;;
  *) return 0 ;;
esac
[ "${TERM:-}" = "dumb" ] && return 0

_tk_cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
_tk_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/termkit/init"
_tk_cache_ver="v1"

# 1. PATH hygiene
for _tk_p in "$HOME/.local/bin" "/opt/homebrew/bin" "/usr/local/bin"; do
  if [ -d "$_tk_p" ] && [ "${PATH#*"$_tk_p"}" = "$PATH" ]; then
    export PATH="$_tk_p:$PATH"
  fi
done
unset _tk_p

# 2. SSH Terminfo guard
if [ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ] && [ -n "${TERM:-}" ] && command -v infocmp >/dev/null 2>&1; then
  if ! infocmp "$TERM" >/dev/null 2>&1; then
    export TERM="xterm-256color"
  fi
fi

# 3. Auto pure-ASCII fallback for non-Nerd-Font terminals
if [ "${TERMKIT_PLAIN:-0}" = "1" ] || [ "${TERM_PROGRAM:-}" = "Apple_Terminal" ] || [ "${TERM:-}" = "linux" ]; then
  unset EZA_ICONS_AUTO
  if [ -z "${STARSHIP_CONFIG:-}" ] && [ -f "$_tk_cfg_home/starship.plain.toml" ]; then
    export STARSHIP_CONFIG="$_tk_cfg_home/starship.plain.toml"
  fi
fi

# 3b. NF-v2/v3 compatible eza icon theme (skipped on Ghostty/WezTerm which bundle NF-v3 natively, or if user has custom theme)
if [ -z "${EZA_CONFIG_DIR:-}" ] && [ "${TERM_PROGRAM:-}" != "ghostty" ] && [ "${TERM_PROGRAM:-}" != "WezTerm" ] && [ ! -f "$_tk_cfg_home/eza/theme.yml" ] && [ -f "$_tk_cfg_home/termkit/eza/theme.yml" ]; then
  export EZA_CONFIG_DIR="$_tk_cfg_home/termkit/eza"
fi

# 4. Runtime prompt-hook sanitizer (handles both scalar and Bash 5.1+ array PROMPT_COMMAND)
if declare -p PROMPT_COMMAND 2>/dev/null | grep -q 'declare -a'; then
  _tk_new_pc=()
  for _tk_item in "${PROMPT_COMMAND[@]}"; do
    case "$_tk_item" in
      *_omp_hook*|*omp_precmd*|*_omb_prompt_*|*starship_precmd*) ;;
      *) _tk_new_pc+=("$_tk_item") ;;
    esac
  done
  PROMPT_COMMAND=("${_tk_new_pc[@]}")
  unset _tk_new_pc _tk_item
elif [ -n "${PROMPT_COMMAND:-}" ]; then
  case "$PROMPT_COMMAND" in
    *_omp_hook*|*omp_precmd*|*_omb_prompt_*|*starship_precmd*)
      PROMPT_COMMAND="$(printf '%s' "$PROMPT_COMMAND" | awk '
        BEGIN { RS=";"; ORS="" }
        {
          gsub(/^[[:space:]]+|[[:space:]]+$/, "")
          if ($0 != "" && $0 !~ /_omp_hook|omp_precmd|_omb_prompt_|starship_precmd/) {
            if (out != "") out = out "; "
            out = out $0
          }
        }
        END { print out }
      ')"
      ;;
  esac
fi

# 5. Native Bash ergonomics (history hygiene + TTY-guarded Readline)
HISTSIZE=50000
HISTFILESIZE=50000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend 2>/dev/null || true

if [ -t 0 ] && [ -t 1 ]; then
  bind '"\e[A": history-search-backward' 2>/dev/null || true
  bind '"\e[B": history-search-forward' 2>/dev/null || true
  bind 'set completion-ignore-case on' 2>/dev/null || true
  bind 'set show-all-if-ambiguous on' 2>/dev/null || true
  if [ "${BASH_VERSINFO[0]:-3}" -ge 4 ]; then
    bind 'set colored-stats on' 2>/dev/null || true
  fi
fi

# 6. Atomic signature-based init cache helper
_tk_source_cached() {
  local name="$1"
  local bin_path="$2"
  shift 2
  local cache_file="$_tk_cache_dir/${name}.bash"
  local bin_meta=""
  if [ "$(uname -s 2>/dev/null)" = "Darwin" ]; then
    bin_meta="$(stat -f '%m:%z' "$bin_path" 2>/dev/null || echo 0)"
  else
    bin_meta="$(stat -c '%Y:%s' "$bin_path" 2>/dev/null || echo 0)"
  fi
  local sig="# termkit-cache-${_tk_cache_ver}|${bin_path}|${bin_meta}"
  local cur_sig=""
  [ -s "$cache_file" ] && IFS= read -r cur_sig < "$cache_file"

  if [ "$cur_sig" != "$sig" ]; then
    mkdir -p "$_tk_cache_dir"
    local tmp_file="${cache_file}.tmp.$$"
    if { printf '%s\n' "$sig"; "$@"; } > "$tmp_file" 2>/dev/null && [ -s "$tmp_file" ]; then
      mv -f "$tmp_file" "$cache_file"
    else
      rm -f "$tmp_file"
      return 1
    fi
  fi
  # shellcheck disable=SC1090
  . "$cache_file"
}

# 7. Modern CLI integrations (fzf requires Bash 4+, zoxide & delta work on 3.2+)
if command -v delta >/dev/null 2>&1 && [ -z "${GIT_PAGER:-}" ]; then
  export GIT_PAGER="delta"
fi
if command -v rg >/dev/null 2>&1 && [ -z "${FZF_DEFAULT_COMMAND:-}" ]; then
  export FZF_DEFAULT_COMMAND="rg --files --hidden -g '!.git'"
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi

if [ "${BASH_VERSINFO[0]:-3}" -ge 4 ] && command -v fzf >/dev/null 2>&1; then
  _tk_fzf_bin="$(command -v fzf)"
  if ! _tk_source_cached "fzf" "$_tk_fzf_bin" "$_tk_fzf_bin" --bash; then
    for _tk_fzf_kb in /usr/share/doc/fzf/examples/key-bindings.bash /usr/share/fzf/key-bindings.bash /opt/homebrew/opt/fzf/shell/key-bindings.bash; do
      if [ -r "$_tk_fzf_kb" ]; then
        # shellcheck disable=SC1090
        . "$_tk_fzf_kb"
        break
      fi
    done
    unset _tk_fzf_kb
  fi
  unset _tk_fzf_bin
fi

if command -v zoxide >/dev/null 2>&1; then
  _tk_zox_bin="$(command -v zoxide)"
  _tk_source_cached "zoxide" "$_tk_zox_bin" "$_tk_zox_bin" init bash || true
  unset _tk_zox_bin
fi

# 8. Curated aliases & helpers
if [ -r "$_tk_cfg_home/termkit/aliases.sh" ]; then
  # shellcheck disable=SC1090
  . "$_tk_cfg_home/termkit/aliases.sh"
fi

# 9. Starship prompt (full init cached)
if command -v starship >/dev/null 2>&1; then
  _tk_st_bin="$(command -v starship)"
  _tk_source_cached "starship" "$_tk_st_bin" "$_tk_st_bin" init bash --print-full-init || true
  unset _tk_st_bin
fi

unset _tk_cfg_home _tk_cache_dir _tk_cache_ver
