# TermKit Zsh initialization (~/.config/termkit/init.zsh)
# Interactive-only, zero network calls, zero login banners, zero-fork cached init + zcompile.

[[ -o interactive ]] || return 0
[[ "${TERM:-}" == "dumb" ]] && return 0

_tk_cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
_tk_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/termkit/init"
_tk_plugin_dir="${XDG_DATA_HOME:-$HOME/.local/share}/termkit/plugins"
_tk_cache_ver="v2"

# Load built-in Zsh stat & datetime modules once (eliminates uname/stat/find subprocess forks)
zmodload -F zsh/stat b:zstat 2>/dev/null || true
zmodload zsh/datetime 2>/dev/null || true

_tk_is_darwin=0
[[ "${OSTYPE:-}" == darwin* ]] && _tk_is_darwin=1

_tk_stat_meta() {
  local p="$1"
  local -A _st
  if (( $+builtins[zstat] )) && zstat -H _st -- "$p" 2>/dev/null; then
    REPLY="${_st[mtime]}:${_st[size]}"
    return 0
  fi
  if (( _tk_is_darwin )); then
    REPLY="$(stat -f '%m:%z' "$p" 2>/dev/null || echo 0)"
  else
    REPLY="$(stat -c '%Y:%s' "$p" 2>/dev/null || echo 0)"
  fi
}

_tk_stat_mtime() {
  local p="$1"
  local -A _st
  if (( $+builtins[zstat] )) && zstat -H _st -- "$p" 2>/dev/null; then
    REPLY="${_st[mtime]}"
    return 0
  fi
  if (( _tk_is_darwin )); then
    REPLY="$(stat -f '%m' "$p" 2>/dev/null || echo 0)"
  else
    REPLY="$(stat -c '%Y' "$p" 2>/dev/null || echo 0)"
  fi
}

# 1. PATH hygiene (user-local & Homebrew)
for _tk_p in "$HOME/.local/bin" "/opt/homebrew/bin" "/usr/local/bin"; do
  if [[ -d "$_tk_p" ]] && [[ ":$PATH:" != *":$_tk_p:"* ]]; then
    export PATH="$_tk_p:$PATH"
  fi
done
unset _tk_p

# 2. SSH Terminfo guard (prevents Ghostty/Kitty TERM errors on older remote VPSes)
if [[ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ]] && [[ -n "${TERM:-}" ]] && (( $+commands[infocmp] )); then
  if ! infocmp "$TERM" >/dev/null 2>&1; then
    export TERM="xterm-256color"
  fi
fi

# 3. Auto font & icon routing (plain-ascii fallback when no Nerd Font is detected; 0 forks on warm start)
_tk_font_mode=""
if [[ "${TERMKIT_PLAIN:-0}" == "1" || "${TERM_PROGRAM:-}" == "Apple_Terminal" || "${TERM:-}" == "linux" ]]; then
  _tk_font_mode="plain"
elif [[ "${TERM_PROGRAM:-}" == "ghostty" || "${TERM_PROGRAM:-}" == "WezTerm" ]]; then
  _tk_font_mode="nf3"
elif [[ "${TERM_PROGRAM:-}" == "Termius" || -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ]]; then
  _tk_font_mode="nf2"
else
  _tk_fcache="${XDG_CACHE_HOME:-$HOME/.cache}/termkit/font-detect"
  _tk_fstate="$_tk_cfg_home/termkit/font.state"
  _tk_fdir="$HOME/.local/share/fonts"
  (( _tk_is_darwin )) && _tk_fdir="$HOME/Library/Fonts"
  [[ -n "${WSL_DISTRO_NAME:-}" ]] && _tk_fdir="/mnt/c/Windows/Fonts"
  _tk_stat_mtime "$_tk_fstate"; _tk_m1="$REPLY"
  _tk_stat_mtime "$_tk_fdir"; _tk_m2="$REPLY"
  _tk_fsig="${OSTYPE:-linux}|${WT_SESSION:+1}|${_tk_m1}|${_tk_m2}"
  _tk_csig=""
  _tk_cval=""
  if [[ -r "$_tk_fcache" ]]; then
    { IFS= read -r _tk_csig; IFS= read -r _tk_cval; } < "$_tk_fcache"
  fi
  if [[ "$_tk_csig" != "$_tk_fsig" || -z "$_tk_cval" ]]; then
    if [[ -r "$_tk_cfg_home/termkit/font.sh" ]]; then
      _tk_cval="$(bash "$_tk_cfg_home/termkit/font.sh" detect 2>/dev/null || echo nf2)"
    else
      _tk_cval="nf2"
    fi
    mkdir -p "${_tk_fcache%/*}"
    printf '%s\n%s\n' "$_tk_fsig" "$_tk_cval" > "${_tk_fcache}.tmp.$$" 2>/dev/null && mv -f "${_tk_fcache}.tmp.$$" "$_tk_fcache" 2>/dev/null || true
  fi
  _tk_saved_font=""
  [[ -r "$_tk_fstate" ]] && IFS= read -r _tk_saved_font < "$_tk_fstate"
  if [[ "$_tk_cval" == "none" ]]; then
    _tk_font_mode="auto-plain"
  elif [[ "$_tk_cval" == "nf3" && "$_tk_saved_font" == "nf3" ]]; then
    _tk_font_mode="nf3"
  else
    _tk_font_mode="nf2"
  fi
  unset _tk_fcache _tk_fstate _tk_fdir _tk_m1 _tk_m2 _tk_fsig _tk_csig _tk_cval _tk_saved_font
fi

if [[ "$_tk_font_mode" == "plain" || "$_tk_font_mode" == "auto-plain" ]]; then
  [[ "$_tk_font_mode" == "auto-plain" ]] && export TERMKIT_AUTO_PLAIN=1 || unset TERMKIT_AUTO_PLAIN
  unset EZA_ICONS_AUTO
  if [[ -z "${STARSHIP_CONFIG:-}" && -f "$_tk_cfg_home/starship.plain.toml" ]]; then
    export STARSHIP_CONFIG="$_tk_cfg_home/starship.plain.toml"
  fi
elif [[ "$_tk_font_mode" == "nf3" ]]; then
  unset TERMKIT_AUTO_PLAIN
else
  unset TERMKIT_AUTO_PLAIN
  if [[ -z "${EZA_CONFIG_DIR:-}" && ! -f "$_tk_cfg_home/eza/theme.yml" && -f "$_tk_cfg_home/termkit/eza/theme.yml" ]]; then
    export EZA_CONFIG_DIR="$_tk_cfg_home/termkit/eza"
  fi
fi
unset _tk_font_mode

# 4. Runtime allowlisted prompt-hook sanitizer (preserves Ghostty/VS Code/Termius/zoxide hooks)
if (( $+functions[prompt_powerlevel9k_teardown] )); then
  prompt_powerlevel9k_teardown >/dev/null 2>&1
fi
for _tk_h in omp_precmd _omp_precmd _omp_hook _p9k_precmd prompt_starship_precmd spaceship_precmd prompt_pure_precmd; do
  precmd_functions=(${precmd_functions:#$_tk_h})
  preexec_functions=(${preexec_functions:#$_tk_h})
done
unset _tk_h
RPROMPT=""

# 5. Native Zsh ergonomics (history hygiene, zcompiled compinit -C, prefix Up/Down search)
HISTSIZE=50000
SAVEHIST=50000
[[ -z "${HISTFILE:-}" ]] && HISTFILE="${ZDOTDIR:-$HOME}/.zsh_history"
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE SHARE_HISTORY INC_APPEND_HISTORY

if (( ! ${+_comps} )); then
  autoload -Uz compinit
  _tk_zcompdump="${ZDOTDIR:-$HOME}/.zcompdump"
  _tk_comp_fresh=0
  if [[ -f "$_tk_zcompdump" ]]; then
    _tk_stat_mtime "$_tk_zcompdump"
    if [[ -n "${EPOCHSECONDS:-}" && "$REPLY" =~ ^[0-9]+$ ]] && (( EPOCHSECONDS - REPLY < 86400 )); then
      _tk_comp_fresh=1
    fi
  fi
  if (( _tk_comp_fresh )); then
    compinit -C -d "$_tk_zcompdump"
  else
    compinit -d "$_tk_zcompdump"
    [[ -f "$_tk_zcompdump" ]] && zcompile "$_tk_zcompdump" 2>/dev/null || true
  fi
  if [[ -f "$_tk_zcompdump" && ( ! -f "${_tk_zcompdump}.zwc" || "$_tk_zcompdump" -nt "${_tk_zcompdump}.zwc" ) ]]; then
    zcompile "$_tk_zcompdump" 2>/dev/null || true
  fi
  unset _tk_zcompdump _tk_comp_fresh
fi
zmodload zsh/complist 2>/dev/null || true
setopt AUTO_CD MENU_COMPLETE
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
# Ensure arrow keys & Shift+Tab work inside interactive Tab menu across Ghostty / Terminal.app / Termius
bindkey -M menuselect '^[[A' up-line-or-history '^[OA' up-line-or-history 2>/dev/null || true
bindkey -M menuselect '^[[B' down-line-or-history '^[OB' down-line-or-history 2>/dev/null || true
bindkey -M menuselect '^[[C' forward-char '^[OC' forward-char 2>/dev/null || true
bindkey -M menuselect '^[[D' backward-char '^[OD' backward-char 2>/dev/null || true
bindkey -M menuselect '^[[Z' reverse-menu-complete 2>/dev/null || true

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

# 6. Zero-fork signature-based init cache helper with zcompile bytecode
_tk_source_cached() {
  local name="$1"
  local bin_path="$2"
  shift 2
  local cache_file="$_tk_cache_dir/${name}.zsh"
  _tk_stat_meta "$bin_path"
  local sig="# termkit-cache-${_tk_cache_ver}|${bin_path}|${REPLY}"
  local cur_sig=""
  [[ -s "$cache_file" ]] && IFS= read -r cur_sig < "$cache_file"

  if [[ "$cur_sig" != "$sig" ]]; then
    mkdir -p "$_tk_cache_dir"
    local tmp_file="${cache_file}.tmp.$$"
    if { printf '%s\n' "$sig"; "$@"; } > "$tmp_file" 2>/dev/null && [[ -s "$tmp_file" ]]; then
      mv -f "$tmp_file" "$cache_file"
      zcompile "$cache_file" 2>/dev/null || true
    else
      rm -f "$tmp_file"
      return 1
    fi
  elif [[ ! -f "${cache_file}.zwc" || "$cache_file" -nt "${cache_file}.zwc" ]]; then
    zcompile "$cache_file" 2>/dev/null || true
  fi
  source "$cache_file"
}

# 7. Modern CLI integrations (fzf, zoxide, delta)
if (( $+commands[delta] )) && [[ -z "${GIT_PAGER:-}" ]]; then
  export GIT_PAGER="delta"
fi
if (( $+commands[rg] )) && [[ -z "${FZF_DEFAULT_COMMAND:-}" ]]; then
  export FZF_DEFAULT_COMMAND="rg --files --hidden -g '!.git'"
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi

if (( $+commands[fzf] )); then
  _tk_fzf_bin="$commands[fzf]"
  if ! _tk_source_cached "fzf" "$_tk_fzf_bin" "$_tk_fzf_bin" --zsh; then
    for _tk_fzf_kb in /usr/share/doc/fzf/examples/key-bindings.zsh /usr/share/fzf/key-bindings.zsh /opt/homebrew/opt/fzf/shell/key-bindings.zsh; do
      if [[ -r "$_tk_fzf_kb" ]]; then
        source "$_tk_fzf_kb"
        break
      fi
    done
    unset _tk_fzf_kb
  fi
  unset _tk_fzf_bin
fi

if (( $+commands[zoxide] )); then
  _tk_source_cached "zoxide" "$commands[zoxide]" "$commands[zoxide]" init zsh || true
fi

# 8. Curated aliases & helpers (zcompiled for fast load)
_tk_aliases="$_tk_cfg_home/termkit/aliases.sh"
if [[ -r "$_tk_aliases" ]]; then
  if [[ ! -f "${_tk_aliases}.zwc" || "$_tk_aliases" -nt "${_tk_aliases}.zwc" ]]; then
    zcompile "$_tk_aliases" 2>/dev/null || true
  fi
  source "$_tk_aliases"
fi
unset _tk_aliases

# 9. Lightweight Zsh plugins (skipped if user/OMZ already loaded them)
if (( ! ${+ZSH_AUTOSUGGEST_STRATEGY} )); then
  export ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=20
  export ZSH_AUTOSUGGEST_USE_ASYNC=1
  for _tk_as in \
    "$_tk_plugin_dir/zsh-autosuggestions/zsh-autosuggestions.zsh" \
    /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
    if [[ -r "$_tk_as" ]]; then
      source "$_tk_as"
      break
    fi
  done
  unset _tk_as
fi

# 10. Starship prompt (full init cached & zcompiled)
if (( $+commands[starship] )); then
  _tk_source_cached "starship" "$commands[starship]" "$commands[starship]" init zsh --print-full-init || true
fi

# 11. Syntax highlighting MUST load last in Zsh
if (( ! ${+ZSH_HIGHLIGHT_VERSION} && ! ${+FAST_HIGHLIGHT} )); then
  export ZSH_HIGHLIGHT_MAXLENGTH=512
  for _tk_sh in \
    "$_tk_plugin_dir/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" \
    /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    if [[ -r "$_tk_sh" ]]; then
      source "$_tk_sh"
      break
    fi
  done
  unset _tk_sh
fi

unfunction _tk_stat_meta _tk_stat_mtime 2>/dev/null || true
unset _tk_cfg_home _tk_cache_dir _tk_plugin_dir _tk_cache_ver _tk_is_darwin REPLY
