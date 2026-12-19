# TermKit Fish initialization (~/.config/termkit/init.fish)
# Fish already has native autosuggestions, syntax highlighting, and history search -> 0 plugins needed.

status is-interactive; or return 0
test "$TERM" != "dumb"; or return 0

set -l _tk_cfg_home "$HOME/.config"
if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
    set _tk_cfg_home "$XDG_CONFIG_HOME"
end
set -l _tk_cache_home "$HOME/.cache"
if set -q XDG_CACHE_HOME; and test -n "$XDG_CACHE_HOME"
    set _tk_cache_home "$XDG_CACHE_HOME"
end
set -l _tk_cache_dir "$_tk_cache_home/termkit/init"
set -l _tk_cache_ver "v1"

# 1. PATH hygiene
for _tk_p in "$HOME/.local/bin" "/opt/homebrew/bin" "/usr/local/bin"
    if test -d "$_tk_p"
        if functions -q fish_add_path
            fish_add_path -g "$_tk_p"
        else if not contains "$_tk_p" $PATH
            set -gx PATH "$_tk_p" $PATH
        end
    end
end

# 2. SSH Terminfo guard
if begin; set -q SSH_CONNECTION; or set -q SSH_TTY; end
    if test -n "$TERM"; and type -q infocmp
        if not infocmp "$TERM" >/dev/null 2>&1
            set -gx TERM "xterm-256color"
        end
    end
end

# 3. Auto pure-ASCII fallback for non-Nerd-Font terminals
if test "$TERMKIT_PLAIN" = "1"; or test "$TERM_PROGRAM" = "Apple_Terminal"; or test "$TERM" = "linux"
    set -e EZA_ICONS_AUTO
    if test -z "$STARSHIP_CONFIG"; and test -f "$_tk_cfg_home/starship.plain.toml"
        set -gx STARSHIP_CONFIG "$_tk_cfg_home/starship.plain.toml"
    end
end

# 3b. NF-v2/v3 compatible eza icon theme (skipped on Ghostty/WezTerm which bundle NF-v3 natively, or if user has custom theme)
if not set -q EZA_CONFIG_DIR; and test "$TERM_PROGRAM" != "ghostty"; and test "$TERM_PROGRAM" != "WezTerm"; and not test -f "$_tk_cfg_home/eza/theme.yml"; and test -f "$_tk_cfg_home/termkit/eza/theme.yml"
    set -gx EZA_CONFIG_DIR "$_tk_cfg_home/termkit/eza"
end

# 4. Safe runtime prompt-hook sanitizer (only removes Oh My Posh hooks, preserves native Fish Vi prompt)
functions -e omp_postexec omp_repaint_prompt 2>/dev/null
if functions -q fish_mode_prompt; and functions fish_mode_prompt | string match -q '*oh-my-posh*'
    functions -e fish_mode_prompt
end

# 5. Atomic signature-based init cache helper
function _termkit_source_cached --argument-names name bin_path
    set -l cmd $argv[3..-1]
    set -l cache_home "$HOME/.cache"
    if set -q XDG_CACHE_HOME; and test -n "$XDG_CACHE_HOME"
        set cache_home "$XDG_CACHE_HOME"
    end
    set -l cache_dir "$cache_home/termkit/init"
    set -l cache_file "$cache_dir/$name.fish"
    set -l bin_meta "0"
    if test (uname -s) = "Darwin"
        set bin_meta (stat -f '%m:%z' "$bin_path" 2>/dev/null; or echo 0)
    else
        set bin_meta (stat -c '%Y:%s' "$bin_path" 2>/dev/null; or echo 0)
    end
    set -l sig "# termkit-cache-v1|$bin_path|$bin_meta"
    set -l cur_sig ""
    if test -s "$cache_file"
        read -l cur_sig < "$cache_file"
    end
    if test "$cur_sig" != "$sig"
        mkdir -p "$cache_dir"
        set -l tmp_file "$cache_file.tmp.$fish_pid"
        begin
            echo "$sig"
            $cmd
        end > "$tmp_file" 2>/dev/null
        if test $status -eq 0; and test -s "$tmp_file"
            mv -f "$tmp_file" "$cache_file"
        else
            rm -f "$tmp_file"
            return 1
        end
    end
    source "$cache_file"
end

# 6. Modern CLI integrations (fzf, zoxide, delta)
if type -q delta; and not set -q GIT_PAGER
    set -gx GIT_PAGER "delta"
end
if type -q rg; and not set -q FZF_DEFAULT_COMMAND
    set -gx FZF_DEFAULT_COMMAND "rg --files --hidden -g '!.git'"
    set -gx FZF_CTRL_T_COMMAND "$FZF_DEFAULT_COMMAND"
end

if type -q fzf
    set -l _tk_fzf_bin (command -v fzf)
    if not _termkit_source_cached "fzf" "$_tk_fzf_bin" "$_tk_fzf_bin" --fish
        for _tk_fzf_kb in /usr/share/doc/fzf/examples/key-bindings.fish /usr/share/fzf/key-bindings.fish /opt/homebrew/opt/fzf/shell/key-bindings.fish
            if test -r "$_tk_fzf_kb"
                source "$_tk_fzf_kb"
                if functions -q fzf_key_bindings
                    fzf_key_bindings
                end
                break
            end
        end
    end
end

if type -q zoxide
    set -l _tk_zox_bin (command -v zoxide)
    _termkit_source_cached "zoxide" "$_tk_zox_bin" "$_tk_zox_bin" init fish; or true
end

# 7. Curated aliases & helpers
if test -r "$_tk_cfg_home/termkit/aliases.fish"
    source "$_tk_cfg_home/termkit/aliases.fish"
end

# 8. Starship prompt (full init cached)
if type -q starship
    set -l _tk_st_bin (command -v starship)
    _termkit_source_cached "starship" "$_tk_st_bin" "$_tk_st_bin" init fish --print-full-init; or true
end
