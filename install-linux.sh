#!/usr/bin/env bash
set -euo pipefail

# Backward-compatible wrapper around install.sh
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec bash "$SCRIPT_DIR/install.sh" "$@"
