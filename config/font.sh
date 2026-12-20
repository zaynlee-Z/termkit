#!/usr/bin/env bash
set -euo pipefail

# TermKit Nerd Font Manager (macOS & Linux, Bash 3.2+ safe)
# Opt-in only: NEVER runs automatically during default install.
# Downloads only the 4 core weights (~9.5 MB) directly from official Nerd Fonts tags.

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
TK_DIR="$CONFIG_HOME/termkit"
STATE_FILE="$TK_DIR/font.state"
MANIFEST_FILE="$TK_DIR/font-manifest.txt"
DETECT_CACHE="$CACHE_HOME/termkit/font-detect"

NF3_VER="v3.4.0"
NF2_VER="v2.3.3"
NF_RAW_BASE="https://raw.githubusercontent.com/ryanoasis/nerd-fonts"

MARKER_START="# >>> termkit-font >>>"
MARKER_END="# <<< termkit-font <<<"
STAMP="$(date +%Y%m%d-%H%M%S)"

OS_NAME="$(uname -s 2>/dev/null || echo Linux)"

is_wsl() {
  [[ -n "${WSL_DISTRO_NAME:-}" ]] || grep -qiE '(microsoft|wsl)' /proc/version 2>/dev/null
}

resolve_font_dir() {
  if [[ "$OS_NAME" == "Darwin" ]]; then
    printf '%s' "$HOME/Library/Fonts"
  else
    printf '%s' "${XDG_DATA_HOME:-$HOME/.local/share}/fonts/TermKit-NerdFont"
  fi
}

resolve_ghostty_cfg() {
  GHOSTTY_DIR="$CONFIG_HOME/ghostty"
  GHOSTTY_CFG="$GHOSTTY_DIR/config"
  if [[ "$OS_NAME" == "Darwin" ]]; then
    local mac_dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
    if [[ ! -f "$GHOSTTY_CFG" && -f "$mac_dir/config" ]]; then
      GHOSTTY_DIR="$mac_dir"
      GHOSTTY_CFG="$mac_dir/config"
    fi
  fi
}

detect_system_font() {
  # Returns: nf3 | nf2 | none
  if [[ -r "$STATE_FILE" ]]; then
    local saved
    saved="$(tr -d ' \r\n' < "$STATE_FILE" 2>/dev/null || true)"
    if [[ "$saved" == "nf3" || "$saved" == "nf2" ]]; then
      if [[ -r "$MANIFEST_FILE" ]]; then
        local first_f=""
        IFS= read -r first_f < "$MANIFEST_FILE" || true
        if [[ -n "$first_f" && -f "$first_f" ]]; then
          printf '%s\n' "$saved"
          return 0
        fi
      fi
    fi
  fi

  local found=""
  if [[ "$OS_NAME" == "Darwin" ]]; then
    local d
    for d in "$HOME/Library/Fonts" "/Library/Fonts"; do
      [[ -d "$d" ]] || continue
      found="$(find "$d" -maxdepth 2 -type f \( -iname '*nerd*' -o -iname '* NF *' -o -iname '* NF.*' -o -iname '*-NF*' -o -iname '*_NF*' \) -print -quit 2>/dev/null || true)"
      [[ -n "$found" ]] && break
    done
  elif is_wsl; then
    # Inside WSL, terminal fonts are rendered by Windows host.
    if [[ -n "${WT_SESSION:-}" ]]; then
      local wt_cfg="" wt_has_nf=0
      for wt_cfg in \
        /mnt/c/Users/*/scoop/persist/windows-terminal/settings/settings.json \
        /mnt/c/Users/*/AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json \
        /mnt/c/Users/*/AppData/Local/Packages/Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe/LocalState/settings.json \
        /mnt/c/Users/*/AppData/Local/Microsoft/Windows\ Terminal/settings.json; do
        [[ -r "$wt_cfg" ]] || continue
        if grep -iqE '"face"[[:space:]]*:[[:space:]]*"[^"]*(nerd|nf([^a-z0-9]|$)|nfm([^a-z0-9]|$)|nfp([^a-z0-9]|$))' "$wt_cfg" 2>/dev/null; then
          wt_has_nf=1
          break
        fi
      done
      if [[ "$wt_has_nf" -eq 0 ]]; then
        # If we found at least one readable WT settings.json and NONE specify a Nerd Font -> none
        for wt_cfg in \
          /mnt/c/Users/*/scoop/persist/windows-terminal/settings/settings.json \
          /mnt/c/Users/*/AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json \
          /mnt/c/Users/*/AppData/Local/Packages/Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe/LocalState/settings.json \
          /mnt/c/Users/*/AppData/Local/Microsoft/Windows\ Terminal/settings.json; do
          if [[ -r "$wt_cfg" ]]; then
            printf 'none\n'
            return 0
          fi
        done
      fi
    fi
    local wd
    for wd in /mnt/c/Users/*/AppData/Local/Microsoft/Windows/Fonts /mnt/c/Windows/Fonts; do
      [[ -d "$wd" ]] || continue
      found="$(find "$wd" -maxdepth 1 -type f \( -iname '*nerd*' -o -iname '* NF *' -o -iname '* NF.*' -o -iname '*-NF*' -o -iname '*_NF*' \) -print -quit 2>/dev/null || true)"
      [[ -n "$found" ]] && break
    done
  else
    local ld
    for ld in "${XDG_DATA_HOME:-$HOME/.local/share}/fonts" "$HOME/.fonts" "/usr/local/share/fonts" "/usr/share/fonts"; do
      [[ -d "$ld" ]] || continue
      found="$(find "$ld" -maxdepth 3 -type f \( -iname '*nerd*' -o -iname '*NF*.ttf' -o -iname '*NF*.otf' \) -print -quit 2>/dev/null || true)"
      [[ -n "$found" ]] && break
    done
  fi

  if [[ -z "$found" ]]; then
    printf 'none\n'
  elif [[ "$found" == *NerdFont-* || "$found" == *NerdFontMono-* ]]; then
    printf 'nf3\n'
  else
    printf 'nf2\n'
  fi
}

download_file() {
  local url="$1"
  local dest="$2"
  local part="${dest}.part"
  if command -v curl >/dev/null 2>&1; then
    curl -fSL --retry 3 --retry-delay 1 --connect-timeout 15 -o "$part" "$url"
    mv -f "$part" "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -q --tries=3 --timeout=15 -O "$part" "$url"
    mv -f "$part" "$dest"
  else
    echo "Error: curl or wget is required to download fonts." >&2
    exit 1
  fi
}

cleanup_managed_fonts() {
  if [[ -r "$MANIFEST_FILE" ]]; then
    local f
    while IFS= read -r f; do
      [[ -n "$f" && -f "$f" ]] && rm -f "$f"
    done < "$MANIFEST_FILE"
    rm -f "$MANIFEST_FILE"
  fi
}

strip_ghostty_font_block() {
  local file="$1"
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-font.XXXXXX")"
  awk -v s="$MARKER_START" -v e="$MARKER_END" '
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

disable_existing_ghostty_font() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-font.XXXXXX")"
  awk -v ms="$MARKER_START" -v me="$MARKER_END" '
    BEGIN { in_tk = 0 }
    $0 == ms { in_tk = 1; print; next }
    $0 == me { in_tk = 0; print; next }
    in_tk { print; next }
    /^[[:space:]]*font-family[[:space:]]*=/ && index($0, "[termkit-font-disabled]") == 0 {
      print "# [termkit-font-disabled] " $0
      next
    }
    { print }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

restore_ghostty_font() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-font.XXXXXX")"
  awk '
    {
      p = "# [termkit-font-disabled] "
      if (index($0, p) == 1) {
        print substr($0, length(p) + 1)
      } else {
        print $0
      }
    }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

apply_ghostty_font() {
  local family="$1"
  resolve_ghostty_cfg
  if [[ ! -f "$GHOSTTY_CFG" ]] && ! command -v ghostty >/dev/null 2>&1 && [[ ! -d "/Applications/Ghostty.app" ]]; then
    return 0
  fi
  mkdir -p "$GHOSTTY_DIR"
  if [[ -f "$GHOSTTY_CFG" ]]; then
    cp -f "$GHOSTTY_CFG" "${GHOSTTY_CFG}.bak-${STAMP}"
    ls -1t "${GHOSTTY_CFG}.bak-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
    strip_ghostty_font_block "$GHOSTTY_CFG"
    disable_existing_ghostty_font "$GHOSTTY_CFG"
  fi
  printf '\n%s\nfont-family = %s\n%s\n' "$MARKER_START" "$family" "$MARKER_END" >> "$GHOSTTY_CFG"
  echo "  Ghostty: Updated font-family = $family ($GHOSTTY_CFG)"
}

install_font() {
  local mode="$1"
  local font_dir
  font_dir="$(resolve_font_dir)"
  local tmp_dir
  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/termkit-font-dl.XXXXXX")"
  trap 'rm -rf "$tmp_dir"' EXIT

  local ver="" family="JetBrainsMono Nerd Font"
  if [[ "$mode" == "nf3" ]]; then
    ver="$NF3_VER"
    echo "Downloading JetBrainsMono Nerd Font v3 ($ver, 4 core weights ~9.5 MB)..."
    local w
    for w in Regular Bold Italic BoldItalic; do
      local fname="JetBrainsMonoNerdFont-${w}.ttf"
      echo "  -> $fname"
      download_file "$NF_RAW_BASE/$ver/patched-fonts/JetBrainsMono/Ligatures/$w/$fname" "$tmp_dir/$fname"
    done
  else
    ver="$NF2_VER"
    echo "Downloading JetBrainsMono Nerd Font v2 ($ver, 4 core weights ~9.3 MB)..."
    local pair w_dir w_label fname_url fname_local
    for pair in "Regular|Regular" "Bold|Bold" "Italic|Italic" "BoldItalic|Bold Italic"; do
      w_dir="${pair%%|*}"
      w_label="${pair##*|}"
      fname_local="JetBrains Mono ${w_label} Nerd Font Complete.ttf"
      fname_url="$(printf '%s' "$fname_local" | sed 's/ /%20/g')"
      echo "  -> $fname_local"
      download_file "$NF_RAW_BASE/$ver/patched-fonts/JetBrainsMono/Ligatures/$w_dir/complete/$fname_url" "$tmp_dir/$fname_local"
    done
  fi

  mkdir -p "$font_dir" "$TK_DIR"
  cleanup_managed_fonts

  : > "$MANIFEST_FILE"
  local f base dest
  for f in "$tmp_dir"/*.ttf; do
    [[ -f "$f" ]] || continue
    base="$(basename "$f")"
    dest="$font_dir/$base"
    mv -f "$f" "$dest"
    chmod 644 "$dest"
    printf '%s\n' "$dest" >> "$MANIFEST_FILE"
  done

  printf '%s\n' "$mode" > "$STATE_FILE"
  rm -f "$DETECT_CACHE"

  if [[ "$OS_NAME" != "Darwin" ]] && command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$font_dir" >/dev/null 2>&1 || true
  fi

  echo "Installed JetBrainsMono Nerd Font ($mode / $ver)"
  echo "  Dir    : $font_dir"
  echo "  Family : $family"
  apply_ghostty_font "$family"
  if is_wsl; then
    echo "  WSL Tip: Windows Terminal renders fonts from Windows — also run 'termkit font $mode' in PowerShell."
  else
    echo "  Tip    : Select '$family' in your terminal settings (reopen terminal if needed)."
  fi
}

reset_font() {
  cleanup_managed_fonts
  rm -f "$STATE_FILE" "$DETECT_CACHE"
  if [[ "$OS_NAME" != "Darwin" ]] && command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f >/dev/null 2>&1 || true
  fi
  resolve_ghostty_cfg
  if [[ -f "$GHOSTTY_CFG" ]] && grep -q "$MARKER_START" "$GHOSTTY_CFG" 2>/dev/null; then
    cp -f "$GHOSTTY_CFG" "${GHOSTTY_CFG}.bak-${STAMP}"
    ls -1t "${GHOSTTY_CFG}.bak-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
    strip_ghostty_font_block "$GHOSTTY_CFG"
    restore_ghostty_font "$GHOSTTY_CFG"
    echo "Restored Ghostty font config: $GHOSTTY_CFG"
  fi
  echo "Removed TermKit-managed Nerd Font files & reset font state."
}

list_fonts() {
  local detected managed="none"
  detected="$(detect_system_font)"
  if [[ -r "$STATE_FILE" ]]; then
    managed="$(tr -d ' \r\n' < "$STATE_FILE" 2>/dev/null || echo none)"
  fi
  echo "TermKit Nerd Font Manager (opt-in, user-local, no root required):"
  echo ""
  echo "  Detected : $detected"
  echo "  Managed  : $managed"
  echo "  Font Dir : $(resolve_font_dir)"
  echo ""
  echo "Available Fonts:"
  echo "  nf3        JetBrainsMono Nerd Font v3 ($NF3_VER, ~9.5 MB) — full v3 icons (recommended)"
  echo "  nf2        JetBrainsMono Nerd Font v2 ($NF2_VER, ~9.3 MB) — classic v2 BMP icons"
  echo ""
  echo "Usage:"
  echo "  termkit font nf3      Install Nerd Font v3 & switch auto mode to nf3"
  echo "  termkit font nf2      Install Nerd Font v2 & switch auto mode to nf2"
  echo "  termkit font reset    Uninstall TermKit-managed fonts & restore Ghostty font"
}

case "${1:-list}" in
  ""|list|status|-l|--list|-h|--help|help)
    list_fonts
    ;;
  detect)
    detect_system_font
    ;;
  nf3|v3|3|jetbrains-nf3)
    install_font "nf3"
    ;;
  nf2|v2|2|jetbrains-nf2)
    install_font "nf2"
    ;;
  reset|restore|uninstall|remove)
    reset_font
    ;;
  *)
    echo "Unknown font option: '$1'. Expected: list | nf3 | nf2 | reset" >&2
    exit 1
    ;;
esac
