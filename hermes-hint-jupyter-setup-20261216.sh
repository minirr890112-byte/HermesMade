#!/bin/sh
# hermes-hint-jupyter-setup-20261216.sh — install & launch Jupyter (Notebook vs JupyterLab, in plain English)
# Usage: ./hermes-hint-jupyter-setup-20261216.sh [--check|--install|--launch|--no-launch|--notebook]
# Safe for beginners • POSIX-compliant • Idempotent • No sudo, no destructive ops
set -u

# ---------------------------------------------------------------- helpers
ACTION="all"
LAUNCH_APP="lab"   # lab (modern JupyterLab) or notebook (classic)

while [ $# -gt 0 ]; do
  case "$1" in
    --check)     ACTION="check";    shift ;;
    --install)   ACTION="install";  shift ;;
    --launch)    ACTION="launch";   shift ;;
    --no-launch) ACTION="all";      NO_LAUNCH=1; shift ;;
    --notebook)  LAUNCH_APP="notebook"; shift ;;
    -h|--help)
      echo "Usage: $0 [--check|--install|--launch|--no-launch|--notebook]"
      echo "  (default)      check -> install if missing -> launch JupyterLab"
      echo "  --check        just report what's installed (no changes)"
      echo "  --install      install JupyterLab (user-level, no sudo)"
      echo "  --launch       only launch Jupyter"
      echo "  --no-launch    do everything but don't open the browser"
      echo "  --notebook     launch classic 'Jupyter Notebook' instead of JupyterLab"
      exit 0 ;;
    *) echo "unknown option: $1 (try --help)"; exit 1 ;;
  esac
done

echo "==> Jupyter Setup Doctor — clears up 'how do I even USE Jupyter?' confusion"

# 1. Find a *working* Python 3. (macOS /usr/bin/python3 can be a broken Xcode-license stub
#    that still passes `command -v`, so we actually RUN it to prove it works.)
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found. Install it first: https://www.python.org/downloads/"
  exit 1
fi
echo "→ Using Python: $PY ($("$PY" --version 2>&1))"

# 2. Detect platform
if [ "$(uname)" = "Darwin" ]; then
  echo "→ Platform: macOS"
else
  echo "→ Platform: $(uname -s)"
fi

# 3. What's already installed?
HAS_LAB=0; HAS_NB=0
"$PY" -c "import jupyterlab" 2>/dev/null && HAS_LAB=1
"$PY" -c "import notebook"   2>/dev/null && HAS_NB=1

if [ "$HAS_LAB" -eq 1 ]; then echo "→ JupyterLab (modern)  : installed"; else echo "→ JupyterLab (modern)  : NOT installed"; fi
if [ "$HAS_NB"  -eq 1 ]; then echo "→ Jupyter Notebook (classic): installed"; else echo "→ Jupyter Notebook (classic): NOT installed"; fi

if [ "$ACTION" = "check" ]; then
  echo ""
  echo "ℹ Quick explainer (this is what 4–6-year-old videos never clarify):"
  echo "  • 'Jupyter Notebook' = the ORIGINAL app (classic). Still works, still fine."
  echo "  • 'JupyterLab'       = the NEWER app that wraps Notebooks + a file browser + terminals."
  echo "  • You DON'T download either from a website — you install them with pip, then they open in your browser."
  exit 0
fi

# 4. Install (user-level, no sudo, idempotent)
if [ "$ACTION" = "install" ] || [ "$ACTION" = "all" ]; then
  if [ "$HAS_LAB" -eq 1 ] && [ "$ACTION" = "all" ]; then
    echo "✓ JupyterLab already installed — skipping install."
  else
    echo "→ Installing JupyterLab (user-level, no admin rights needed)..."
    "$PY" -m pip install --user jupyterlab || {
      echo "✗ pip install failed. If you see 'externally-managed-environment' (Linux/PEP 668), try:"
      echo "    $PY -m venv ~/jupyter-env && ~/jupyter-env/bin/python -m pip install jupyterlab"
      exit 1
    }
    HAS_LAB=1
  fi
fi

# 5. Launch
if [ "$ACTION" = "launch" ] || [ "$ACTION" = "all" ]; then
  if [ "${NO_LAUNCH:-0}" = "1" ]; then
    echo "✓ Done (launch skipped — you asked for --no-launch)."
  elif [ "$LAUNCH_APP" = "notebook" ]; then
    echo "→ Launching classic Jupyter Notebook in your browser..."
    "$PY" -m jupyter notebook
  else
    echo "→ Launching JupyterLab in your browser... (press Ctrl+C in this terminal to stop it)"
    "$PY" -m jupyter lab
  fi
fi

echo ""
echo "✓ Done. Still stuck? The three commands that matter are:"
echo "    $PY -m pip install --user jupyterlab   # install (once)"
echo "    $PY -m jupyter lab                       # launch JupyterLab (modern)"
echo "    $PY -m jupyter notebook                  # launch classic Notebook"
