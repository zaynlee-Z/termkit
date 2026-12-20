#!/usr/bin/env bash
set -euo pipefail

# TermKit Interactive RC Cleaner for Unix (macOS / Linux / WSL — Zsh, Bash, Fish)
# Splits rc into syntactically-intact top-level blocks, tags KEEP / SLOW / DROP,
# validates syntax before write (bash -n / zsh -n / fish -n), and supports 1-click restore.
# Standalone on-demand script (0 ms shell startup overhead).

ACTION="${1:-}"
SUB_ARG="${2:-}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
TK_DIR="$CONFIG_HOME/termkit"
LAST_CLEAN_FILE="$TK_DIR/clean-last.txt"
CUR_SHELL="${TERMKIT_CLEAN_SHELL:-$(basename -- "${SHELL:-bash}")}"
STAMP="$(date +%Y%m%d-%H%M%S)"

resolve_rc_path() {
  case "$CUR_SHELL" in
    zsh)  printf '%s' "${ZDOTDIR:-$HOME}/.zshrc" ;;
    fish) printf '%s' "$CONFIG_HOME/fish/config.fish" ;;
    *)    printf '%s' "$HOME/.bashrc" ;;
  esac
}

default_tk_block() {
  case "$CUR_SHELL" in
    zsh)
      printf '# >>> termkit-starship >>>\n[[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/termkit/init.zsh" ]] && source "${XDG_CONFIG_HOME:-$HOME/.config}/termkit/init.zsh"\n# <<< termkit-starship <<<'
      ;;
    fish)
      printf '# >>> termkit-starship >>>\ntest -r "$HOME/.config/termkit/init.fish"; and source "$HOME/.config/termkit/init.fish"\n# <<< termkit-starship <<<'
      ;;
    *)
      printf '# >>> termkit-starship >>>\n[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/termkit/init.bash" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/termkit/init.bash"\n# <<< termkit-starship <<<'
      ;;
  esac
}

restore_last_clean() {
  if [[ ! -f "$LAST_CLEAN_FILE" ]]; then
    echo "No clean backup record found ($LAST_CLEAN_FILE)."
    return 0
  fi
  local restored=0 orig bak
  while IFS='|' read -r orig bak; do
    [[ -z "$orig" || -z "$bak" ]] && continue
    if [[ -f "$bak" ]]; then
      cp -f "$bak" "$orig"
      echo "Restored: $orig"
      echo "  From  : $bak"
      restored=$((restored + 1))
    else
      echo "Warning: backup file missing: $bak" >&2
    fi
  done < "$LAST_CLEAN_FILE"
  if [[ "$restored" -gt 0 ]]; then
    echo "Restore complete. Reopen your terminal to take effect."
  fi
}

clean_backups() {
  local keep=1
  if [[ "$SUB_ARG" == "all" || "$SUB_ARG" == "--all" || "$SUB_ARG" == "-a" ]]; then
    keep=0
  fi
  local zdot="${ZDOTDIR:-$HOME}"
  local targets=(
    "$CONFIG_HOME/starship.toml"
    "$zdot/.zshrc"
    "$HOME/.bashrc"
    "$HOME/.bash_profile"
    "$CONFIG_HOME/fish/config.fish"
    "$CONFIG_HOME/ghostty/config"
    "$HOME/Library/Application Support/com.mitchellh.ghostty/config"
  )
  local removed=0 kept=0 f dir base bak idx
  for f in "${targets[@]}"; do
    dir="$(dirname -- "$f")"
    base="$(basename -- "$f")"
    [[ -d "$dir" ]] || continue
    idx=0
    while IFS= read -r bak; do
      [[ -n "$bak" && -f "$bak" ]] || continue
      idx=$((idx + 1))
      if [[ "$idx" -le "$keep" ]]; then
        kept=$((kept + 1))
      else
        rm -f "$bak"
        removed=$((removed + 1))
      fi
    done < <(ls -1t "${dir}/${base}.bak-20"* "${dir}/${base}.bak-clean-20"* 2>/dev/null || true)
  done
  if [[ "$keep" -eq 0 ]]; then
    echo "Removed $removed TermKit backup file(s) (deleted all)."
  else
    echo "Removed $removed old TermKit backup file(s) (kept $kept latest; run 'termkit clean backups all' to delete all)."
  fi
}

case "$ACTION" in
  backups|backup|bak|prune)
    clean_backups
    exit 0
    ;;
  restore|--restore|undo)
    restore_last_clean
    exit 0
    ;;
  -h|--help|help)
    echo "Usage: termkit clean [auto|all|preview|backups [all]|restore]"
    echo "  (no args)     Interactive block-level cleanup (recommended)"
    echo "  auto          Non-interactive: apply recommended (keep env/custom, drop duplicates)"
    echo "  all           Non-interactive: pure minimal template (TermKit block only)"
    echo "  preview       Read-only: show detected blocks without changing anything"
    echo "  backups [all] Clean old *.bak-* files (keeps 1 newest per file, or 'all' deletes all)"
    echo "  restore       Restore the exact rc file backed up by the last clean"
    exit 0
    ;;
esac

TARGET_RC="${TERMKIT_CLEAN_FILE:-$(resolve_rc_path)}"
if [[ ! -f "$TARGET_RC" ]]; then
  echo "RC file does not exist yet: $TARGET_RC"
  exit 0
fi

validate_syntax() {
  local tmp_f="$1"
  case "$CUR_SHELL" in
    zsh)
      if command -v zsh >/dev/null 2>&1; then
        zsh -n "$tmp_f"
      fi
      ;;
    fish)
      if command -v fish >/dev/null 2>&1; then
        fish -n "$tmp_f"
      fi
      ;;
    *)
      bash -n "$tmp_f"
      ;;
  esac
}

if ! command -v python3 >/dev/null 2>&1; then
  # Minimal POSIX fallback when python3 is unavailable
  if [[ "$ACTION" != "all" && "$ACTION" != "--all" ]]; then
    echo "python3 not found; interactive block analysis requires python3."
    echo "To replace with a minimal TermKit template (with backup), run: termkit clean all"
    exit 1
  fi
  bak="${TARGET_RC}.bak-clean-${STAMP}"
  tmp="$(mktemp "${TMPDIR:-/tmp}/termkit-clean.XXXXXX")"
  trap 'rm -f "$tmp"' EXIT
  printf '%s\n' "$(default_tk_block)" > "$tmp"
  validate_syntax "$tmp"
  cp -f "$TARGET_RC" "$bak"
  mkdir -p "$TK_DIR"
  printf '%s|%s\n' "$TARGET_RC" "$bak" > "$LAST_CLEAN_FILE"
  cp -f "$tmp" "$TARGET_RC"
  echo "Cleaned RC (minimal template): $TARGET_RC"
  echo "  Backup  : $bak"
  echo "  Restore : termkit clean restore"
  exit 0
fi

TMP_OUT="$(mktemp "${TMPDIR:-/tmp}/termkit-clean.XXXXXX")"
trap 'rm -f "$TMP_OUT"' EXIT

TK_DEFAULT_BLOCK="$(default_tk_block)"
export TK_DEFAULT_BLOCK

PY_RC=0
python3 - "$TARGET_RC" "$CUR_SHELL" "$ACTION" "$TMP_OUT" <<'PY' || PY_RC=$?
import os, re, sys

target_rc, shell_name, action, tmp_out = sys.argv[1], sys.argv[2], sys.argv[3].strip().lower(), sys.argv[4]
marker_s = "# >>> termkit-starship >>>"
marker_e = "# <<< termkit-starship <<<"

with open(target_rc, "r", encoding="utf-8", errors="replace") as f:
    raw_lines = f.read().splitlines()

# Locate TermKit block
tk_start = -1
tk_end = -1
for i, ln in enumerate(raw_lines):
    if ln.strip() == marker_s and tk_start < 0:
        tk_start = i
    elif ln.strip() == marker_e and tk_start >= 0:
        tk_end = i
        break

if tk_start >= 0 and tk_end >= 0:
    tk_block = "\n".join(raw_lines[tk_start:tk_end + 1]).rstrip()
else:
    tk_block = os.environ.get("TK_DEFAULT_BLOCK", "").rstrip()

# Parse top-level syntactic blocks outside TermKit block
def strip_comment(line):
    in_sq = False
    in_dq = False
    esc = False
    for idx, ch in enumerate(line):
        if esc:
            esc = False
            continue
        if ch == "\\" and not in_sq:
            esc = True
            continue
        if ch == "'" and not in_dq:
            in_sq = not in_sq
        elif ch == '"' and not in_sq:
            in_dq = not in_dq
        elif ch == "#" and not in_sq and not in_dq:
            if idx == 0 or line[idx - 1].isspace():
                return line[:idx]
    return line

def parse_blocks(lines, sh):
    blocks = []  # list of (start_1based, end_1based, text)
    n = len(lines)
    i = 0
    while i < n:
        if tk_start >= 0 and tk_start <= i <= tk_end:
            i += 1
            continue
        if not lines[i].strip():
            i += 1
            continue

        # Attach leading comment lines to the statement/block that follows
        blk_start = i
        # Detect explicit "# BEGIN foo" ... "# END foo" managed blocks
        m_begin = re.match(r"^\s*#\s*BEGIN\s+(.+?)\s*$", lines[i])
        if m_begin:
            tag_name = m_begin.group(1)
            end_pat = re.compile(r"^\s*#\s*END\s+" + re.escape(tag_name) + r"\s*$")
            j = i + 1
            while j < n and not end_pat.match(lines[j]):
                j += 1
            if j < n:
                blocks.append((blk_start + 1, j + 1, "\n".join(lines[blk_start:j + 1])))
                i = j + 1
                continue

        # Collect leading comment lines (unless followed by blank/EOF/TermKit)
        j = i
        while j < n and lines[j].lstrip().startswith("#") and not (tk_start >= 0 and tk_start <= j <= tk_end):
            j += 1
        if j >= n or not lines[j].strip() or (tk_start >= 0 and tk_start <= j <= tk_end):
            # Standalone comment block
            blocks.append((blk_start + 1, j, "\n".join(lines[blk_start:j])))
            i = j
            continue

        # Track nesting from line j until depth returns to 0
        depth = 0
        heredoc = None
        k = j
        while k < n:
            if tk_start >= 0 and tk_start <= k <= tk_end:
                break
            ln = lines[k]
            if heredoc is not None:
                if ln.strip() == heredoc:
                    heredoc = None
                k += 1
                if heredoc is None and depth <= 0:
                    break
                continue

            code = strip_comment(ln).strip()
            # Check heredoc opener
            m_hd = re.search(r"<<-?\s*['\"]?([A-Za-z_][A-Za-z0-9_]*)['\"]?", code)
            if m_hd:
                heredoc = m_hd.group(1)

            if sh == "fish":
                if re.match(r"^(if|for|while|switch|function|begin)\b", code):
                    depth += 1
                if re.match(r"^end\b", code) or re.search(r";\s*end\b", code):
                    depth = max(0, depth - 1)
            else:
                # POSIX / Bash / Zsh structural depth
                # Count openers & closers per line
                opens = len(re.findall(r"(^|[;&|]\s*)(if|for|while|until|select|case)\b", code))
                closes = len(re.findall(r"(^|[;&|]\s*)(fi|done|esac)\b", code))
                brace_open = len(re.findall(r"(^|\s)\{(\s|$)", code))
                brace_close = len(re.findall(r"(^|[;\s])\}(\s|$|;)", code))
                depth += opens - closes + brace_open - brace_close

            cont = code.endswith("\\")
            k += 1
            if heredoc is None and depth <= 0 and not cont:
                break

        blocks.append((blk_start + 1, k, "\n".join(lines[blk_start:k])))
        i = k
    return blocks

def classify(code):
    flat = re.sub(r"\s+", " ", code).strip()
    non_comment = "\n".join(l for l in code.splitlines() if l.strip() and not l.lstrip().startswith("#"))
    if not non_comment.strip():
        if "[termkit-disabled]" in code:
            return ("DROP", "disabled legacy prompt", False)
        return ("KEEP", "comment", True)

    drop_rules = [
        (r"starship\s+init\s+(zsh|bash|fish)", "duplicate starship"),
        (r"zoxide\s+init\s+(zsh|bash|fish)", "duplicate zoxide"),
        (r"fzf\s+--(zsh|bash|fish)", "duplicate fzf"),
        (r"oh-my-posh\s+init", "conflicting prompt"),
        (r"(p10k|powerlevel10k|powerlevel9k|ZSH_THEME=|oh-my-zsh\.sh)", "conflicting zsh theme/framework"),
        (r"(zsh-autosuggestions|zsh-syntax-highlighting)", "duplicate zsh plugin"),
        (r"(lightweight-terminal|\.config/terminal/zshrc)", "legacy terminal config"),
        (r"alias\s+(l|ll|la|lt|ls)=['\"]?(eza|lsd)\b", "duplicate eza/lsd alias"),
        (r"EZA_ICONS_AUTO=", "conflicting eza icon env"),
    ]
    for pat, reason in drop_rules:
        if re.search(pat, non_comment, re.I):
            return ("DROP", reason, False)

    slow_rules = [
        (r"\b(nvm\.sh|nvm\s+use|NVM_DIR)\b", "heavy nvm loader (check)"),
        (r"(\bconda\b|conda\.sh|anaconda|miniconda)", "heavy conda hook (check)"),
        (r"fnm\s+env", "heavy fnm loader (check)"),
        (r"(\bpyenv\s+init|\brbenv\s+init|sdkman-init)", "heavy runtime manager (check)"),
        (r"brew\s+shellenv", "homebrew env (check)"),
    ]
    for pat, reason in slow_rules:
        if re.search(pat, non_comment, re.I):
            return ("SLOW", reason, True)

    return ("KEEP", "env / custom", True)

def summarize(code):
    for l in code.splitlines():
        t = l.strip()
        if t and not t.startswith("#"):
            return (t[:64] + "...") if len(t) > 64 else t
    for l in code.splitlines():
        t = l.strip()
        if t:
            return (t[:64] + "...") if len(t) > 64 else t
    return "(empty)"

raw_blocks = parse_blocks(raw_lines, shell_name)
classified = []
for s, e, txt in raw_blocks:
    tag, reason, rec = classify(txt)
    classified.append({"start": s, "end": e, "tag": tag, "reason": reason, "rec": rec, "code": txt})

# Merge adjacent blocks with identical tag & reason (keeps summary compact)
blocks = []
for b in classified:
    if blocks and blocks[-1]["tag"] == b["tag"] and blocks[-1]["reason"] == b["reason"] and (b["start"] - blocks[-1]["end"] <= 2):
        sep = "\n\n" if (b["start"] - blocks[-1]["end"] > 1) else "\n"
        blocks[-1]["code"] += sep + b["code"]
        blocks[-1]["end"] = b["end"]
    else:
        blocks.append(b)

if not blocks and action not in ("all", "--all"):
    print(f"RC file is already clean (no blocks outside TermKit): {target_rc}")
    sys.exit(10)

colors = {"DROP": "\033[31m", "SLOW": "\033[33m", "KEEP": "\033[32m"}
reset = "\033[0m"
use_color = sys.stdout.isatty()

print(f"RC File: {target_rc}")
print(f"Found {len(blocks)} block(s) outside TermKit:\n")
for i, b in enumerate(blocks, 1):
    rng = f"L{b['start']}" if b["start"] == b["end"] else f"L{b['start']}-L{b['end']}"
    c = colors[b["tag"]] if use_color else ""
    r = reset if use_color else ""
    print(f"  {c}[{i}] {b['tag']:<4} ({b['reason']:<28}) {rng:<8} {summarize(b['code'])}{r}")
print("")

if action in ("preview", "--preview", "dry-run", "--dry-run", "list"):
    print("Dry-run only (no files modified). Run 'termkit clean' to apply.")
    sys.exit(10)

keep_flags = [b["rec"] for b in blocks]

if action in ("all", "--all"):
    keep_flags = [False] * len(blocks)
elif action in ("auto", "--auto", "yes", "--yes", "-y"):
    pass
else:
    rec_keep = [str(i + 1) for i, b in enumerate(blocks) if b["rec"]]
    rec_drop = [str(i + 1) for i, b in enumerate(blocks) if not b["rec"]]
    print("Choose action:")
    print(f"  [Enter / a] Apply recommended (keep: {','.join(rec_keep) or 'none'} | drop: {','.join(rec_drop) or 'none'})")
    print("  [p]         Pick blocks one by one (y/n)")
    print("  [c]         Clean all (keep TermKit block only)")
    print("  [q]         Cancel (no changes)")

    try:
        tty = open("/dev/tty", "r")
    except OSError:
        tty = sys.stdin

    sys.stdout.write("Selection [a]: ")
    sys.stdout.flush()
    ans = tty.readline().strip().lower()

    if ans in ("q", "quit", "n", "no"):
        print("Cancelled (no changes made).")
        sys.exit(10)
    elif ans in ("c", "clean", "all"):
        keep_flags = [False] * len(blocks)
    elif ans in ("p", "pick"):
        for i, b in enumerate(blocks):
            hint = "[Y/n]" if b["rec"] else "[y/N]"
            print(f"\n--- Block [{i + 1}] {b['tag']} ({b['reason']}) L{b['start']}-L{b['end']} ---")
            print(b["code"])
            sys.stdout.write(f"Keep block [{i + 1}]? {hint}: ")
            sys.stdout.flush()
            pa = tty.readline().strip().lower()
            if pa in ("y", "yes"):
                keep_flags[i] = True
            elif pa in ("n", "no"):
                keep_flags[i] = False
            else:
                keep_flags[i] = b["rec"]
    elif ans not in ("", "a", "apply", "y", "yes"):
        print(f"Unknown choice '{ans}'; cancelled.")
        sys.exit(10)

    if tty is not sys.stdin:
        tty.close()

parts = []
kept = 0
dropped = 0
for b, k in zip(blocks, keep_flags):
    if k:
        parts.append(b["code"].rstrip())
        kept += 1
    else:
        dropped += 1
if tk_block:
    parts.append(tk_block)

new_content = "\n\n".join(parts) + "\n"
with open(tmp_out, "w", encoding="utf-8") as f:
    f.write(new_content)
print(f"Applying: keeping {kept} block(s), dropping {dropped} block(s)...")
PY

if [[ "$PY_RC" -eq 10 ]]; then
  exit 0
elif [[ "$PY_RC" -ne 0 ]]; then
  exit "$PY_RC"
fi

# Mandatory syntax pre-check before touching target RC!
if ! validate_syntax "$TMP_OUT"; then
  echo "Aborting: generated RC failed syntax validation ($CUR_SHELL). Original file untouched." >&2
  exit 1
fi

BAK_PATH="${TARGET_RC}.bak-clean-${STAMP}"
cp -f "$TARGET_RC" "$BAK_PATH"
ls -1t "${TARGET_RC}.bak-clean-20"* 2>/dev/null | sed -n '3,999p' | while IFS= read -r _old; do [ -n "$_old" ] && rm -f "$_old"; done
mkdir -p "$TK_DIR"
printf '%s|%s\n' "$TARGET_RC" "$BAK_PATH" > "$LAST_CLEAN_FILE"
cp -f "$TMP_OUT" "$TARGET_RC"

echo ""
echo "Cleaned RC: $TARGET_RC"
echo "  Backup  : $BAK_PATH"
echo "  Restore : termkit clean restore"
echo "  Next    : Reopen your terminal and run 'termkit bench' to verify speedup."
