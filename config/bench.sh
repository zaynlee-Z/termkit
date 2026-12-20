#!/usr/bin/env bash
set -euo pipefail

# TermKit Startup & Prompt Latency Benchmark (macOS / Linux / WSL)
# Standalone on-demand script (0 ms shell startup overhead).

RUNS="${1:-3}"
if ! [[ "$RUNS" =~ ^[1-9][0-9]*$ ]]; then
  RUNS=3
fi
[[ "$RUNS" -gt 10 ]] && RUNS=10

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
CUR_SHELL="${TERMKIT_BENCH_SHELL:-$(basename -- "${SHELL:-bash}")}"

echo "=== TermKit Latency Benchmark ($CUR_SHELL, ${RUNS} runs) ==="
echo "  OS / Host : $(uname -s) / $(uname -m)"
echo "  Terminal  : ${TERM_PROGRAM:-unset} (TERM=${TERM:-unset})"

if command -v python3 >/dev/null 2>&1; then
  python3 - "$CUR_SHELL" "$RUNS" "$CONFIG_HOME" "$CACHE_HOME" <<'PY'
import os, shutil, subprocess, sys, time

shell_name, runs, cfg_home, cache_home = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
shell_bin = shutil.which(shell_name) or shutil.which("bash")

def measure(cmd, n):
    times = []
    for _ in range(n):
        t0 = time.perf_counter()
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        times.append((time.perf_counter() - t0) * 1000.0)
    return sum(times) / len(times), min(times), max(times)

if shell_name == "zsh":
    bare_cmd = [shell_bin, "-f", "-i", "-c", "exit"]
    full_cmd = [shell_bin, "-i", "-c", "exit"]
    rc_file = os.path.join(os.environ.get("ZDOTDIR", os.path.expanduser("~")), ".zshrc")
elif shell_name == "fish":
    bare_cmd = [shell_bin, "--no-config", "-i", "-c", "exit"]
    full_cmd = [shell_bin, "-i", "-c", "exit"]
    rc_file = os.path.join(cfg_home, "fish", "config.fish")
else:
    bare_cmd = [shell_bin, "--norc", "--noprofile", "-i", "-c", "exit"]
    full_cmd = [shell_bin, "-i", "-c", "exit"]
    rc_file = os.path.expanduser("~/.bashrc")

# Warm up cache once before timing
subprocess.run(full_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

b_avg, b_min, b_max = measure(bare_cmd, runs)
f_avg, f_min, f_max = measure(full_cmd, runs)
delta = max(0.0, f_avg - b_avg)

print("")
print("1. Shell Startup:")
print(f"  Bare ({shell_name} no-rc) : avg {b_avg:6.1f} ms  (min {b_min:.1f} / max {b_max:.1f})")
print(f"  Full (with rc)     : avg {f_avg:6.1f} ms  (min {f_min:.1f} / max {f_max:.1f})")
print(f"  Profile Overhead   : +{delta:.1f} ms")

starship_bin = shutil.which("starship")
print("")
print("2. Prompt Render (per Enter key):")
if starship_bin:
    p_avg, p_min, p_max = measure([starship_bin, "prompt", "--status=0", "--cmd-duration=0"], runs)
    print(f"  starship prompt    : avg {p_avg:6.1f} ms  (min {p_min:.1f} / max {p_max:.1f})")
else:
    print("  starship           : not installed")

print("")
print("3. Cache Status:")
init_cache = os.path.join(cache_home, "termkit", "init")
ext = shell_name if shell_name in ("zsh", "bash", "fish") else "bash"
for name in ("starship", "zoxide", "fzf"):
    p = os.path.join(init_cache, f"{name}.{ext}")
    st = "cached" if os.path.isfile(p) and os.path.getsize(p) > 0 else "none"
    print(f"  {name:<18} : {st}")
fc = os.path.join(cache_home, "termkit", "font-detect")
print(f"  {'font-detect':<18} : {'cached' if os.path.isfile(fc) else 'env-shortcircuit/none'}")

print("")
print("4. Third-Party Heavy Hooks Check:")
if os.path.isfile(rc_file):
    heavy = []
    in_tk = False
    with open(rc_file, "r", encoding="utf-8", errors="ignore") as f:
        for i, line in enumerate(f, 1):
            s = line.strip()
            if s == "# >>> termkit-starship >>>": in_tk = True; continue
            if s == "# <<< termkit-starship <<<": in_tk = False; continue
            if in_tk or not s or s.startswith("#"): continue
            for kw in ("nvm", "conda", "fnm", "pyenv", "rbenv", "oh-my-zsh", "brew shellenv", "sdkman", "lightweight-terminal", ".config/terminal"):
                if kw in s.lower():
                    heavy.append((i, kw, s[:72]))
                    break
    if heavy:
        print(f"  Found potential slow hooks in {rc_file}:")
        for ln, kw, txt in heavy[:6]:
            print(f"    L{ln} [{kw}]: {txt}")
    else:
        print(f"  Clean ({rc_file}: no heavy third-party hooks outside TermKit)")

print("")
verdict = "Excellent" if delta < 100 else ("Good" if delta < 300 else "Slow — check rc hooks above")
print(f"Verdict: {verdict} (overhead +{delta:.1f} ms)")
PY
else
  # Pure shell fallback when python3 is absent
  echo "  Note: python3 not found; running basic single-shot timing via shell 'time'."
  if command -v starship >/dev/null 2>&1; then
    time starship prompt --status=0 --cmd-duration=0 >/dev/null
  fi
fi
