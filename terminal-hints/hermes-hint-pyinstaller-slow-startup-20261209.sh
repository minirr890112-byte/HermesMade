#!/bin/sh
# hermes-hint-pyinstaller-slow-startup-20261209.sh — diagnose "my PyInstaller .exe takes minutes to start"
# Usage: ./hermes-hint-pyinstaller-slow-startup-20261209.sh [your_script.py]
#
# Root cause (r/learnpython, Dec 2026): "Pyinstaller made exe takes minutes to start."
# A PyInstaller app built with --onefile is slow to launch because it has to unpack
# the ENTIRE bundle to a temp folder on every single run, and antivirus then re-scans
# those freshly written files each launch. Large deps (numpy/pandas/tensorflow) and
# UPX compression make it worse. The fix is almost always to build with --onedir
# (near-instant start) and/or whitelist the build output in your antivirus.
#
# Safe for beginners • POSIX-compliant • Read-only (never rebuilds, just shows the command) • No sudo
set -u

echo "==> PyInstaller slow-startup doctor — '.exe takes minutes to start'"

# --- detect OS ---
case "$(uname -s 2>/dev/null)" in
  Darwin*) OS="macOS" ;;
  Linux*)  OS="Linux" ;;
  *)       OS="Windows" ;;
esac
echo "→ Detected OS: $OS"

# --- locate a working Python ---
PY=""
for c in python3 python py; do
  if command -v "$c" >/dev/null 2>&1; then PY="$c"; break; fi
done
if [ -z "$PY" ]; then
  echo "✗ No Python found on PATH. Install it first: https://python.org/downloads/"
  exit 1
fi
echo "→ Python: $PY ($($PY --version 2>&1))"

# --- is PyInstaller available? ---
if "$PY" -m PyInstaller --version >/dev/null 2>&1; then
  echo "→ PyInstaller: $($PY -m PyInstaller --version 2>&1)"
else
  echo "→ PyInstaller not installed yet. Install with: $PY -m pip install --user pyinstaller"
fi

# --- is UPX present? (UPX = smaller file, slower every launch) ---
if command -v upx >/dev/null 2>&1; then
  echo "→ UPX found on PATH: $(command -v upx) (compresses the exe, costs startup time)"
else
  echo "→ UPX not found (good — the default build already skips it)"
fi

cat <<'EOF'

────────────────────────────────────────────────────────────
 Why your app is slow to launch
────────────────────────────────────────────────────────────
 1) --onefile extracts EVERYTHING to a temp folder on each run.
    With numpy / pandas / tensorflow bundled, that is hundreds of MB
    unpacked to %TEMP%\_MEIxxxx (Windows) or /tmp/_MEIxxxx (mac/Linux)
    on every single launch.

 2) Antivirus re-scans those freshly written files every start.
    On Windows this is the #1 cause of multi-minute startups.

 3) UPX compression shrinks the file but costs CPU at every launch.
────────────────────────────────────────────────────────────
 The fix (pick what fits)
────────────────────────────────────────────────────────────
 • Build with --onedir instead of --onefile (near-instant start):
       python3 -m PyInstaller --onedir your_script.py
   You get a folder + .exe instead of one file. Only use --onefile
   when you truly need a single distributable file.

 • If you keep --onefile, skip UPX (the default already skips it):
       python3 -m PyInstaller --onefile --noupx your_script.py

 • Windows: add your build output folder (and the onefile temp dir)
   to your antivirus exclusions so Defender stops rescanning on launch.

 • Shrink the bundle: exclude modules you never import and avoid
   importing heavy frameworks at module top-level when you can lazy-load them.
EOF

# --- optional rebuild command (printed, never executed — read-only) ---
if [ -n "${1:-}" ]; then
  echo ""
  echo "→ To rebuild your script with fast startup, run:"
  echo "    $PY -m PyInstaller --onedir $1"
else
  echo ""
  echo "Tip: pass your script to see the exact rebuild command, e.g.:"
  echo "    ./$(basename "$0") your_script.py"
fi
