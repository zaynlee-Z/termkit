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
GLASS_FLAG="$CONFIG_HOME/termkit/theme-glass.flag"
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
  idx=$((idx + 1))
  if [[ "$(uname -s 2>/dev/null)" == "Darwin" ]]; then
    printf '  %2d. %-18s %-18s [macOS Native Liquid Glass / Blur: Ghostty + Terminal.app]\n' "$idx" "glass" "Frosted Glass"
  else
    printf '  %2d. %-18s %-18s [Ghostty Frosted Glass: opacity=0.75 + blur=20]\n' "$idx" "glass" "Frosted Glass"
  fi
  echo ""
  echo "Usage:"
  echo "  termkit theme <id|1-10>    Apply theme (e.g. termkit theme 10 then 1 for Tokyo Night glass!)"
  echo "  termkit theme install-all  Install all 9 color themes into Ghostty themes folder"
  echo "  termkit theme reset        Restore previous Ghostty & Terminal.app theme config"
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
    /^[[:space:]]*(theme|window-theme|macos-titlebar-style|background-opacity|background-blur|background-blur-radius)[[:space:]]*=/ && index($0, "[termkit-theme-disabled]") == 0 {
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

apply_apple_terminal_palette() {
  [[ "$(uname -s 2>/dev/null)" == "Darwin" ]] || return 0
  command -v osascript >/dev/null 2>&1 || return 0

  local prof_name="$1" alpha="$2" blur="$3"
  local bg="$4" fg="$5" cur="$6" sel="$7"
  shift 7

  local tk_dir="$CONFIG_HOME/termkit"
  local term_bak="$tk_dir/apple-terminal-theme.orig"
  mkdir -p "$tk_dir"
  if [[ ! -f "$term_bak" ]]; then
    local orig_def orig_start
    orig_def="$(defaults read com.apple.Terminal "Default Window Settings" 2>/dev/null || echo Basic)"
    orig_start="$(defaults read com.apple.Terminal "Startup Window Settings" 2>/dev/null || echo Basic)"
    printf '%s|%s\n' "$orig_def" "$orig_start" > "$term_bak"
  fi

  osascript -l JavaScript - "$prof_name" "$alpha" "$blur" "$bg" "$fg" "$cur" "$sel" "$@" <<'JXA' >/dev/null 2>&1 || true
ObjC.import('Foundation');
ObjC.import('AppKit');

function hexToData(hex, alpha) {
  hex = String(hex).replace(/^#/, '');
  var r = parseInt(hex.slice(0, 2), 16) / 255.0;
  var g = parseInt(hex.slice(2, 4), 16) / 255.0;
  var b = parseInt(hex.slice(4, 6), 16) / 255.0;
  var col = $.NSColor.colorWithSRGBRedGreenBlueAlpha(r, g, b, alpha);
  return $.NSKeyedArchiver.archivedDataWithRootObjectRequiringSecureCodingError(col, true, null);
}

function run(argv) {
  var profName = String(argv[0]);
  var alpha = parseFloat(argv[1]);
  var blur = parseFloat(argv[2]);
  var bg = argv[3], fg = argv[4], cur = argv[5], sel = argv[6];
  var c = [];
  for (var i = 0; i < 16; i++) c.push(argv[7 + i]);

  var defs = $.NSUserDefaults.alloc.initWithSuiteName('com.apple.Terminal');
  var existing = defs.dictionaryForKey('Window Settings');
  var winSettings = existing && !existing.isNil()
    ? existing.mutableCopy
    : $.NSMutableDictionary.dictionary;

  var baseName = defs.stringForKey('Default Window Settings');
  var baseKey = (baseName && !baseName.isNil()) ? ObjC.unwrap(baseName) : 'Basic';
  if (baseKey.indexOf('TermKit-') === 0) baseKey = 'Pro';
  var baseDict = winSettings.objectForKey(baseKey);
  if (!baseDict || baseDict.isNil()) baseDict = winSettings.objectForKey('Pro');
  if (!baseDict || baseDict.isNil()) baseDict = winSettings.objectForKey('Basic');

  var prof = (baseDict && !baseDict.isNil())
    ? baseDict.mutableCopy
    : $.NSMutableDictionary.dictionary;

  prof.setObjectForKey(profName, 'name');
  prof.setObjectForKey('Window Settings', 'type');
  prof.setObjectForKey(hexToData(bg, alpha), 'BackgroundColor');
  prof.setObjectForKey(hexToData(fg, 1.0), 'TextColor');
  prof.setObjectForKey(hexToData(fg, 1.0), 'TextBoldColor');
  prof.setObjectForKey(hexToData(cur, 1.0), 'CursorColor');
  prof.setObjectForKey(hexToData(sel, 0.7), 'SelectionColor');
  prof.setObjectForKey($(blur), 'BackgroundBlur');
  prof.setObjectForKey($(blur), 'BackgroundBlurInactive');
  prof.setObjectForKey($(alpha), 'BackgroundAlphaInactive');
  prof.setObjectForKey($(true), 'UseBrightBold');
  prof.setObjectForKey($(false), 'UseBoldFonts');

  var ansiKeys = [
    'ANSIBlackColor', 'ANSIRedColor', 'ANSIGreenColor', 'ANSIYellowColor',
    'ANSIBlueColor', 'ANSIMagentaColor', 'ANSICyanColor', 'ANSIWhiteColor',
    'ANSIBrightBlackColor', 'ANSIBrightRedColor', 'ANSIBrightGreenColor', 'ANSIBrightYellowColor',
    'ANSIBrightBlueColor', 'ANSIBrightMagentaColor', 'ANSIBrightCyanColor', 'ANSIBrightWhiteColor'
  ];
  for (var k = 0; k < 16; k++) {
    prof.setObjectForKey(hexToData(c[k], 1.0), ansiKeys[k]);
  }

  winSettings.setObjectForKey(prof, profName);
  defs.setObjectForKey(winSettings, 'Window Settings');
  defs.setObjectForKey(profName, 'Default Window Settings');
  defs.setObjectForKey(profName, 'Startup Window Settings');
  defs.synchronize;
}
JXA
}

resolve_glass_blur() {
  if [[ "$(uname -s 2>/dev/null)" == "Darwin" ]]; then
    local mac_ver mac_major
    mac_ver="$(sw_vers -productVersion 2>/dev/null || echo 15.0)"
    mac_major="${mac_ver%%.*}"
    if [[ "$mac_major" =~ ^[0-9]+$ && "$mac_major" -ge 26 ]]; then
      printf '%s' "macos-glass-regular"
    else
      printf '%s' "30"
    fi
  else
    printf '%s' "20"
  fi
}

write_ghostty_block() {
  local theme_line="$1"
  local use_glass="$2"
  mkdir -p "$GHOSTTY_DIR"
  if [[ -f "$GHOSTTY_CFG" ]]; then
    cp -f "$GHOSTTY_CFG" "${GHOSTTY_CFG}.bak-${STAMP}"
    ls -1t "${GHOSTTY_CFG}.bak-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
    strip_theme_block "$GHOSTTY_CFG"
    disable_existing_ghostty_theme "$GHOSTTY_CFG"
  fi
  if [[ "$use_glass" -eq 1 ]]; then
    local blur_val
    blur_val="$(resolve_glass_blur)"
    {
      printf '\n%s\n' "$MARKER_START"
      printf 'theme = %s\n' "$theme_line"
      if [[ "$(uname -s 2>/dev/null)" == "Darwin" ]]; then
        printf 'window-theme = system\n'
        printf 'macos-titlebar-style = transparent\n'
      fi
      printf 'background-opacity = 0.75\n'
      printf 'background-blur = %s\n' "$blur_val"
      printf '%s\n' "$MARKER_END"
    } >> "$GHOSTTY_CFG"
  else
    printf '\n%s\ntheme = %s\n%s\n' "$MARKER_START" "$theme_line" "$MARKER_END" >> "$GHOSTTY_CFG"
  fi
}

apply_ghostty_theme() {
  local req
  req="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  resolve_ghostty_paths

  local found=0 matched_name="" idx=0
  local m_bg="" m_fg="" m_cur="" m_sel=""
  local m_c0="" m_c1="" m_c2="" m_c3="" m_c4="" m_c5="" m_c6="" m_c7=""
  local m_c8="" m_c9="" m_c10="" m_c11="" m_c12="" m_c13="" m_c14="" m_c15=""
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
      m_bg="$bg"; m_fg="$fg"; m_cur="$cur"; m_sel="$sel"
      m_c0="$c0"; m_c1="$c1"; m_c2="$c2"; m_c3="$c3"; m_c4="$c4"; m_c5="$c5"; m_c6="$c6"; m_c7="$c7"
      m_c8="$c8"; m_c9="$c9"; m_c10="$c10"; m_c11="$c11"; m_c12="$c12"; m_c13="$c13"; m_c14="$c14"; m_c15="$c15"
      found=1
      break
    fi
  done < "$THEMES_FILE"

  if [[ "$found" -eq 0 ]]; then
    echo "Unknown theme: '$1'. Run 'termkit theme list' to see available themes." >&2
    exit 1
  fi

  local use_glass=0 alpha="1.0" blur="0.0" glass_note=""
  if [[ -f "$GLASS_FLAG" ]]; then
    use_glass=1
    alpha="0.78"
    blur="0.65"
    glass_note=" + Frosted Glass"
  fi

  write_ghostty_block "TermKit-${matched_name}" "$use_glass"

  echo "Applied theme: ${matched_name}${glass_note} (TermKit-${matched_name})"
  echo "  Ghostty      : $GHOSTTY_CFG (Cmd+Shift+, or Cmd+Q to reload)"
  if [[ "$(uname -s 2>/dev/null)" == "Darwin" ]]; then
    apply_apple_terminal_palette "TermKit-${matched_name}" "$alpha" "$blur" \
      "$m_bg" "$m_fg" "$m_cur" "$m_sel" \
      "$m_c0" "$m_c1" "$m_c2" "$m_c3" "$m_c4" "$m_c5" "$m_c6" "$m_c7" \
      "$m_c8" "$m_c9" "$m_c10" "$m_c11" "$m_c12" "$m_c13" "$m_c14" "$m_c15"
    echo "  Terminal.app : Synced exact 16-color palette${glass_note} as 'TermKit-${matched_name}' (Cmd+Q & reopen Terminal)"
  fi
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

apply_macos_glass() {
  resolve_ghostty_paths
  mkdir -p "$(dirname -- "$GLASS_FLAG")"
  printf '1\n' > "$GLASS_FLAG"

  local blur_val
  blur_val="$(resolve_glass_blur)"

  if [[ "$(uname -s 2>/dev/null)" != "Darwin" ]]; then
    write_ghostty_block "GitHub Dark Dimmed" 1
    echo "Applied Ghostty Frosted Glass (Linux: background-blur=${blur_val}, opacity=0.75)"
    echo "  Config : $GHOSTTY_CFG (restart Ghostty to take effect)"
    echo "  Tip    : Stack any palette on top via 'termkit theme <1-9|id>' (e.g. 'termkit theme 1'); 'termkit theme reset' disables glass."
    return 0
  fi

  local mac_ver mac_major term_profile appearance
  mac_ver="$(sw_vers -productVersion 2>/dev/null || echo 15.0)"
  mac_major="${mac_ver%%.*}"
  appearance="$(defaults read -g AppleInterfaceStyle 2>/dev/null || echo Light)"

  if [[ "$mac_major" =~ ^[0-9]+$ && "$mac_major" -ge 26 ]]; then
    if [[ "$appearance" == "Dark" ]]; then
      term_profile="Clear Dark"
    else
      term_profile="Clear Light"
    fi
  else
    term_profile="Pro"
  fi

  # 1. Ghostty: native system appearance + built-in themes + macOS Liquid Glass / blur
  write_ghostty_block "light:GitHub Light Default,dark:GitHub Dark Dimmed" 1

  # 2. Apple Terminal.app: apply matching modern 16-color palette + frosted glass blur (fixes legacy 1990s VGA colors!)
  local target_id="github-dark"
  if [[ "$appearance" != "Dark" ]]; then
    target_id="github-light"
  fi
  local id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15
  local synced_term=0
  while IFS='|' read -r id name bg fg cur sel c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15; do
    [[ -z "$id" || "$id" == \#* ]] && continue
    if [[ "$id" == "$target_id" ]]; then
      apply_apple_terminal_palette "TermKit-macOS Glass" "0.78" "0.65" \
        "$bg" "$fg" "$cur" "$sel" \
        "$c0" "$c1" "$c2" "$c3" "$c4" "$c5" "$c6" "$c7" \
        "$c8" "$c9" "$c10" "$c11" "$c12" "$c13" "$c14" "$c15"
      synced_term=1
      break
    fi
  done < "$THEMES_FILE"

  if [[ "$synced_term" -eq 0 ]]; then
    local tk_dir="$CONFIG_HOME/termkit"
    local term_bak="$tk_dir/apple-terminal-theme.orig"
    mkdir -p "$tk_dir"
    if [[ ! -f "$term_bak" ]]; then
      local orig_def orig_start
      orig_def="$(defaults read com.apple.Terminal "Default Window Settings" 2>/dev/null || echo Basic)"
      orig_start="$(defaults read com.apple.Terminal "Startup Window Settings" 2>/dev/null || echo Basic)"
      printf '%s|%s\n' "$orig_def" "$orig_start" > "$term_bak"
    fi
    defaults write com.apple.Terminal "Default Window Settings" -string "$term_profile" 2>/dev/null || true
    defaults write com.apple.Terminal "Startup Window Settings" -string "$term_profile" 2>/dev/null || true
  fi

  echo "Applied macOS Native Glass theme (macOS ${mac_ver}):"
  echo "  Ghostty      : background-blur=${blur_val}, opacity=0.75, system light/dark built-in theme"
  echo "                 Config: $GHOSTTY_CFG (Cmd+Q restart Ghostty for blur/opacity)"
  echo "  Terminal.app : Synced modern '${target_id}' 16-color palette + frosted glass ('TermKit-macOS Glass')"
  echo "                 (Cmd+Q & reopen Terminal.app to see unified colors)"
  echo "  Tip          : Stack any palette on top via 'termkit theme <1-9|id>' (e.g. 'termkit theme 1' for Tokyo Night glass!)"
  echo "  Reset        : Run 'termkit theme reset' anytime to restore both Ghostty & Terminal.app."
}

reset_ghostty_theme() {
  rm -f "$GLASS_FLAG"
  resolve_ghostty_paths
  if [[ -f "$GHOSTTY_CFG" ]]; then
    cp -f "$GHOSTTY_CFG" "${GHOSTTY_CFG}.bak-${STAMP}"
    ls -1t "${GHOSTTY_CFG}.bak-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
    strip_theme_block "$GHOSTTY_CFG"
    restore_ghostty_theme "$GHOSTTY_CFG"
    echo "Restored Ghostty config: $GHOSTTY_CFG (backup stamped $STAMP)"
  else
    echo "No Ghostty config found at $GHOSTTY_CFG."
  fi
  if [[ "$(uname -s 2>/dev/null)" == "Darwin" ]]; then
    local term_bak="$CONFIG_HOME/termkit/apple-terminal-theme.orig"
    if [[ -f "$term_bak" ]]; then
      local orig_def orig_start
      IFS='|' read -r orig_def orig_start < "$term_bak"
      [[ -n "$orig_def" ]] && defaults write com.apple.Terminal "Default Window Settings" -string "$orig_def" 2>/dev/null || true
      [[ -n "$orig_start" ]] && defaults write com.apple.Terminal "Startup Window Settings" -string "$orig_start" 2>/dev/null || true
      rm -f "$term_bak"
      echo "Restored Terminal.app profile: Default='${orig_def}', Startup='${orig_start}' (Cmd+Q & reopen Terminal)"
    fi
  fi
}

case "${1:-list}" in
  ""|list|-l|--list|-h|--help|help)
    list_themes
    ;;
  install-all|all)
    install_all_ghostty
    ;;
  macos-glass|glass|mac26|tahoe|10)
    apply_macos_glass
    ;;
  reset|restore|unset)
    reset_ghostty_theme
    ;;
  *)
    apply_ghostty_theme "$1"
    ;;
esac
