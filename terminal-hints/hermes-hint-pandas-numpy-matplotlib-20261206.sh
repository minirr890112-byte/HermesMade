#!/bin/sh
# hermes-hint-pandas-numpy-matplotlib.sh — Fix "pandas/numpy/matplotlib" issues in Python
# Usage: ./hermes-hint-pandas-numpy-matplotlib.sh [args...]
# Safe for beginners • POSIX-compliant • Idempotent
set -e

echo "==> pandas/numpy/matplotlib — quick fix helper"

if ! command -v python3 >/dev/null 2>&1; then
  echo "! python3 not found. Install it first: https://www.python.org/downloads/"
  exit 1
fi

echo "-> Python found: $(command -p python3 --version)"
echo "-> Running safe diagnostic..."
command -p python3 -c "import sys; print('python', sys.version); print('executable', sys.executable)"

echo "✓ Done. Common next steps:"
echo "  1. Use a virtualenv:  python3 -m venv .venv && source .venv/bin/activate"
echo "  2. Install with user flag: python3 -m pip install --user <package>"
echo "  3. Check the exact error above and search it on https://stackoverflow.com"
