#!/usr/bin/env bash
set -euo pipefail

# TermKit Theme Manager for Ghostty (macOS & Linux)
# Zero dependencies (Bash 3.2+ safe). Never runs automatically during default install.

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
THEMES_FILE="${TERMKIT_THEMES_FILE:-$CONFIG_HOME/termkit/themes.conf}"
if [[ ! -f "$THEMES_FILE" ]]; then
  SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -f "$SCRIPT_DIR/themes.conf" ]]; then
    THEMES_FILE="$SCRIPT_DIR/themes.conf"
  fi
fi

MARKER_START="# >>> termkit-theme >>>"
MARKER_END="# <<< termkit-theme <<<"
STAMP="$(date +%Y%m%d-%H%M%S)"

resolve_ghostty_paths() {
  GHOSTTY_DIR="$CONFIG_HOME/ghostty"
  GHOSTTY_CFG="$GHOSTTY_DIR/config"
  if [[ "$(uname -s 2>/dev/null)" == "Darwin" ]]; then
    local mac_dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
    if [[ ! -f "$GHOSTTY_CFG" && -f "$mac_dir/config" ]]; then
      GHOSTTY_DIR="$mac_dir"
      GHOSTTY_CFG="$mac_dir/config"
    fi
  fi
  GHOSTTY_THEMES_DIR="$GHOSTTY_DIR/themes"
}

hex_swatch() {
  local hex="${1#\#}"
  local r=$((16#${hex:0:2}))
  local g=$((16#${hex:2:2}))
  local b=$((16#${hex:4:2}))
  printf '\033[48;2;%d;%d;%dm  \033[0m' "$r" "$g" "$b"
}

list_themes() {
  if [[ ! -f "$THEMES_FILE" ]]; then
    echo "Error: themes.conf not found at $THEMES_FILE" >&2
    exit 1
  fi
  echo "TermKit Curated Themes (Ghostty & Windows Terminal):"
  echo ""
  local idx=0 id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15
  while IFS='|' read -r id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15; do
    [[ -z "$id" || "$id" == \#* ]] && continue
    idx=$((idx + 1))
    printf '  %2d. %-18s %-18s ' "$idx" "$id" "$name"
    hex_swatch "$bg"
    hex_swatch "$c1"
    hex_swatch "$c2"
    hex_swatch "$c3"
    hex_swatch "$c4"
    hex_swatch "$c5"
    hex_swatch "$c6"
    printf '\n'
  done < "$THEMES_FILE"
  echo ""
  echo "Usage:"
  echo "  termkit theme <id|1-9>     Apply theme to Ghostty (e.g. termkit theme 1 or tokyo-night)"
  echo "  termkit theme install-all  Install all 9 themes into Ghostty themes folder"
  echo "  termkit theme reset        Remove TermKit theme override from Ghostty config"
}

write_ghostty_theme_file() {
  local name="$1" bg="$2" fg="$3" cur="$4" sel="$5"
  shift 5
  local dest="$GHOSTTY_THEMES_DIR/TermKit-${name}"
  mkdir -p "$GHOSTTY_THEMES_DIR"
  {
    printf '# TermKit Theme: %s\n' "$name"
    printf 'background = %s\n' "$bg"
    printf 'foreground = %s\n' "$fg"
    printf 'cursor-color = %s\n' "$cur"
    printf 'selection-background = %s\n' "$sel"
    printf 'selection-foreground = %s\n' "$fg"
    local i=0 color
    for color in "$@"; do
      printf 'palette = %d=%s\n' "$i" "$color"
      i=$((i + 1))
    done
  } > "$dest"
  chmod 644 "$dest"
}

strip_theme_block() {
  local file="$1"
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-theme.XXXXXX")"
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

disable_existing_ghostty_theme() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-theme.XXXXXX")"
  awk -v ms="$MARKER_START" -v me="$MARKER_END" '
    BEGIN { in_tk = 0 }
    $0 == ms { in_tk = 1; print; next }
    $0 == me { in_tk = 0; print; next }
    in_tk { print; next }
    /^[[:space:]]*theme[[:space:]]*=/ && index($0, "[termkit-theme-disabled]") == 0 {
      print "# [termkit-theme-disabled] " $0
      next
    }
    { print }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

restore_ghostty_theme() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-theme.XXXXXX")"
  awk '
    {
      p = "# [termkit-theme-disabled] "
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

apply_ghostty_theme() {
  local req
  req="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  resolve_ghostty_paths

  local found=0 matched_name="" idx=0
  local id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15
  while IFS='|' read -r id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15; do
    [[ -z "$id" || "$id" == \#* ]] && continue
    idx=$((idx + 1))
    local name_lc
    name_lc="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"
    if [[ "$req" == "$idx" || "$id" == "$req" || "$name_lc" == "$req" ]]; then
      write_ghostty_theme_file "$name" "$bg" "$fg" "$cur" "$sel" \
        "$c0" "$c1" "$c2" "$c3" "$c4" "$c5" "$c6" "$c7" \
        "$c8" "$c9" "$c10" "$c11" "$c12" "$c13" "$c14" "$c15"
      matched_name="$name"
      found=1
      break
    fi
  done < "$THEMES_FILE"

  if [[ "$found" -eq 0 ]]; then
    echo "Unknown theme: '$1'. Run 'termkit theme list' to see available themes." >&2
    exit 1
  fi

  mkdir -p "$GHOSTTY_DIR"
  if [[ -f "$GHOSTTY_CFG" ]]; then
    cp -f "$GHOSTTY_CFG" "${GHOSTTY_CFG}.bak-${STAMP}"
    ls -1t "${GHOSTTY_CFG}.bak-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
    strip_theme_block "$GHOSTTY_CFG"
    disable_existing_ghostty_theme "$GHOSTTY_CFG"
  fi
  printf '\n%s\ntheme = TermKit-%s\n%s\n' "$MARKER_START" "$matched_name" "$MARKER_END" >> "$GHOSTTY_CFG"

  echo "Applied Ghostty theme: $matched_name (TermKit-$matched_name)"
  echo "  Config : $GHOSTTY_CFG"
  echo "  Reload : Press Cmd+Shift+, (macOS) or Ctrl+Shift+, (Linux) in Ghostty"
}

install_all_ghostty() {
  resolve_ghostty_paths
  local count=0
  local id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15
  while IFS='|' read -r id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15; do
    [[ -z "$id" || "$id" == \#* ]] && continue
    write_ghostty_theme_file "$name" "$bg" "$fg" "$cur" "$sel" \
      "$c0" "$c1" "$c2" "$c3" "$c4" "$c5" "$c6" "$c7" \
      "$c8" "$c9" "$c10" "$c11" "$c12" "$c13" "$c14" "$c15"
    count=$((count + 1))
  done < "$THEMES_FILE"
  echo "Installed $count TermKit themes into: $GHOSTTY_THEMES_DIR"
  echo "Use 'termkit theme <id>' to activate one."
}

reset_ghostty_theme() {
  resolve_ghostty_paths
  if [[ ! -f "$GHOSTTY_CFG" ]]; then
    echo "No Ghostty config found at $GHOSTTY_CFG."
    return 0
  fi
  cp -f "$GHOSTTY_CFG" "${GHOSTTY_CFG}.bak-${STAMP}"
  ls -1t "${GHOSTTY_CFG}.bak-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
  strip_theme_block "$GHOSTTY_CFG"
  restore_ghostty_theme "$GHOSTTY_CFG"
  echo "Restored Ghostty config: $GHOSTTY_CFG (backup stamped $STAMP)"
}

case "${1:-list}" in
  ""|list|-l|--list|-h|--help|help)
    list_themes
    ;;
  install-all|all)
    install_all_ghostty
    ;;
  reset|restore|unset)
    reset_ghostty_theme
    ;;
  *)
    apply_ghostty_theme "$1"
    ;;
esac
