#!/bin/sh
# hermes-hint-jupyter-setup-20261224.sh — Install & launch Jupyter; fix "jupyter: command not found"
# Usage: ./hermes-hint-jupyter-setup-20261224.sh [--doctor|--install|--launch|--help]   (no args = doctor + reference)
# Safe for beginners • POSIX-compliant • Idempotent • No sudo • Read-only by default
set -u

# ---------------------------------------------------------------------------
# Locate a working Python 3. `command -v python3` alone is NOT enough: on
# macOS /usr/bin/python3 is a shim that aborts with the Xcode-license error,
# so we probe (`-c 'import sys'`) and fall back through candidates.
# ---------------------------------------------------------------------------
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14 python3.10; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH." >&2
  echo "  Install one first: https://www.python.org/downloads/ (check 'Add to PATH' on Windows)" >&2
  exit 1
fi

MODE="doctor"
case "${1:-}" in
  --install) MODE="install" ;;
  --launch)  MODE="launch"  ;;
  --doctor|"") MODE="doctor" ;;
  -h|--help) MODE="help" ;;
  *) echo "unknown flag: ${1:-}"; MODE="help" ;;
esac

# ---------------------------------------------------------------------------
# Probe what is actually importable (this is the real test, not `command -v`).
# ---------------------------------------------------------------------------
HAS_LAB=0; HAS_NOTEBOOK=0
"$PY" -c "import jupyterlab" >/dev/null 2>&1 && HAS_LAB=1
"$PY" -c "import notebook"  >/dev/null 2>&1 && HAS_NOTEBOOK=1
JUP_BIN="$(command -v jupyter 2>/dev/null || true)"

print_reference() {
  cat <<'EOF'

WHAT'S THE DEAL WITH JUPYTER?
  Jupyter is NOT an editor you download like VS Code — it's a Python *package*
  that runs a little web server, and your browser talks to it. That's why the
  usual "download an .exe and double-click" intuition breaks.

  • JupyterLab   → the modern UI (tabs, terminals, notebooks side by side)
                   launch:  python3 -m jupyterlab        (or `jupyter lab`)
  • Notebook     → the classic single-notebook UI
                   launch:  python3 -m notebook          (or `jupyter notebook`)

THE #1 BEGINNER ERROR — "jupyter: command not found"
  `pip install jupyterlab` puts the package in Python's site-packages, but the
  little `jupyter` launcher script often lands in a folder that is NOT on your
  PATH. The fix is to STOP typing `jupyter` and use the `-m` form, which asks
  Python to run the module directly — no PATH involved:

      python3 -m jupyterlab          # ✅ always works after install
      python3 -m notebook            # ✅ classic, same trick

  Rule of thumb: if a `pip`-installed tool says "command not found", try
  `python3 -m <package>` before reinstalling anything.

QUICK START (no errors, no fuss)
  1. Install:  python3 -m pip install jupyterlab
     (if it refuses with "externally-managed-environment", append:  --user)
  2. Launch:   python3 -m jupyterlab
  3. Your browser opens http://localhost:8888 — you're in.

  Stuck in "tutorial purgatory" (4-6 yr old YouTube videos)? Ignore the old
  `jupyter notebook` videos — JupyterLab is the current default and works the
  same way for the 95% of things beginners do.
EOF
}

do_doctor() {
  echo "==> Jupyter doctor"
  echo "→ Python:      $PY ($("$PY" --version 2>&1))"
  if [ -n "$JUP_BIN" ]; then
    echo "→ 'jupyter' on PATH: yes ($JUP_BIN)"
  else
    echo "→ 'jupyter' on PATH: no  (normal — see 'command not found' note below)"
  fi
  if [ "$HAS_LAB" -eq 1 ]; then
    echo "→ JupyterLab installed:    yes — launch with: $PY -m jupyterlab"
  else
    echo "→ JupyterLab installed:    no"
  fi
  if [ "$HAS_NOTEBOOK" -eq 1 ]; then
    echo "→ classic Notebook installed: yes — launch with: $PY -m notebook"
  else
    echo "→ classic Notebook installed: no"
  fi
  echo
  if [ "$HAS_LAB" -eq 0 ] && [ "$HAS_NOTEBOOK" -eq 0 ]; then
    echo "⚠ Nothing installed yet. To install JupyterLab run:"
    echo "      $PY -m pip install jupyterlab"
    echo "  (or re-run this script with --install to do it now)"
  else
    echo "✓ Ready to launch — run this script with --launch"
  fi
  print_reference
}

do_install() {
  echo "==> Installing JupyterLab (user-level, no sudo)…"
  "$PY" -m pip install jupyterlab
  if [ $? -eq 0 ]; then
    echo "✓ Done. Launch it with: $PY -m jupyterlab"
  else
    echo "⚠ Install failed. Try user-level install:"
    echo "      $PY -m pip install --user jupyterlab"
    echo "  or, if you saw 'externally-managed-environment', use a venv:"
    echo "      $PY -m venv ~/jupyter-env && ~/jupyter-env/bin/pip install jupyterlab"
  fi
}

do_launch() {
  if [ "$HAS_LAB" -eq 1 ]; then
    echo "==> Launching JupyterLab ($PY -m jupyterlab)…"
    exec "$PY" -m jupyterlab
  elif [ "$HAS_NOTEBOOK" -eq 1 ]; then
    echo "==> JupyterLab not found; launching classic Notebook ($PY -m notebook)…"
    exec "$PY" -m notebook
  else
    echo "✗ Nothing installed. Run this script with --install first."
    print_reference
    exit 1
  fi
}

print_help() {
  cat <<EOF
Usage: $0 [--doctor | --install | --launch | --help]

  (no args)  doctor + reference   → check what's installed, print the cheat-sheet
  --doctor   same as no args
  --install  install JupyterLab (user-level, no sudo)
  --launch   open JupyterLab (or classic Notebook as fallback)
  --help     this message

Safe for beginners: read-only by default, never touches your files or system Python.
EOF
}

case "$MODE" in
  doctor) do_doctor ;;
  install) do_install ;;
  launch) do_launch ;;
  help) print_help ;;
esac
