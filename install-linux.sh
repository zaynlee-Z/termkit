#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_CONFIG="$SCRIPT_DIR/starship.toml"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET_CONFIG="$CONFIG_HOME/starship.toml"
STAMP="$(date +%Y%m%d-%H%M%S)"

if [[ ! -f "$SOURCE_CONFIG" ]]; then
  echo "Missing starship.toml beside this script: $SOURCE_CONFIG" >&2
  exit 1
fi

mkdir -p "$CONFIG_HOME"
if [[ -f "$TARGET_CONFIG" ]]; then
  cp -f "$TARGET_CONFIG" "$TARGET_CONFIG.bak-$STAMP"
fi
cp -f "$SOURCE_CONFIG" "$TARGET_CONFIG"

if ! command -v starship >/dev/null 2>&1; then
  echo "Starship is not installed; installing it now..."
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- https://starship.rs/install.sh | sh -s -- -y
  else
    echo "Install curl or wget, then rerun this script." >&2
    exit 1
  fi
fi

if ! grep -Fq 'starship init bash' "$HOME/.bashrc" 2>/dev/null; then
  cat >> "$HOME/.bashrc" <<'EOF'

# Starship prompt
eval "$(starship init bash)"
EOF
fi

if command -v fish >/dev/null 2>&1; then
  FISH_CONFIG="$HOME/.config/fish/config.fish"
  mkdir -p "$(dirname -- "$FISH_CONFIG")"
  if ! grep -Fq 'starship init fish' "$FISH_CONFIG" 2>/dev/null; then
    cat >> "$FISH_CONFIG" <<'EOF'

# Starship prompt
starship init fish | source
EOF
  fi
fi

echo "Starship config installed: $TARGET_CONFIG"
echo "Backup stamp: $STAMP"
echo "Reopen bash / fish / Termius tabs to apply."
