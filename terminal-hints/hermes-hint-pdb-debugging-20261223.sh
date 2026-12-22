#!/bin/sh
# hermes-hint-pdb-debugging-20261223.sh
# ---------------------------------------------------------------------------
# Replace print()-statement debugging with breakpoint() / pdb (interactive
# debugging). Generated from a recurring r/learnpython pain signal:
#   "Please share tips on debugging" — "In the past I have used print/input
#    statements ... I don't want to do that any more. Are there tools out
#    there that will let me break out of ..."
# ---------------------------------------------------------------------------
# Safe: read-only, no sudo, no installs (pdb is stdlib), idempotent.
# Run:  sh hermes-hint-pdb-debugging-20261223.sh [your_script.py]

set -u

# ---------- 1. Platform detection ----------
OS="$(uname -s)"
case "$OS" in
  Darwin)             OS_LABEL="macOS" ;;
  Linux)              OS_LABEL="Linux" ;;
  MINGW*|MSYS*|CYGWIN*) OS_LABEL="Windows (Git Bash)" ;;
  *)                  OS_LABEL="$OS" ;;
esac

# ---------- 2. Python discovery ----------
PY=""
for cand in python3 python; do
  if command -v "$cand" >/dev/null 2>&1; then
    PY="$cand"
    break
  fi
done
if [ -z "$PY" ]; then
  echo "ERROR: Python not found on PATH. Install Python 3.7+ first."
  exit 1
fi

echo "== Python debugger quick-check ($OS_LABEL) =="
echo "Using: $PY"

# ---------- 3. Health checks ----------
"$PY" -c 'import sys; print("Python", sys.version.split()[0])' 2>/dev/null \
  || echo "WARNING: could not introspect Python version"
"$PY" -c 'import pdb; print("pdb: available (stdlib, always included)")' 2>/dev/null \
  || echo "WARNING: pdb import failed (unexpected on stock Python)"

# ---------- 4. The fix ----------
cat <<'EOF'

HOW TO STOP PRINT-DEBUGGING
===========================
Instead of scattering print(x) / print(type(x)) everywhere:

1) Drop an interactive prompt anywhere in your code (Python 3.7+):
       breakpoint()
   Older Python:
       import pdb; pdb.set_trace()

2) Run your script as normal. It pauses at that line and shows a (Pdb) prompt.

3) Or step through from the very first line:
       python -m pdb your_script.py

COMMANDS AT THE (Pdb) PROMPT
----------------------------
  n    next      execute the current line, stay in this function
  s    step      step INTO the function call on this line
  c    continue  run until the next breakpoint (or the end)
  r    return    run until the current function returns
  l    list      show source around the current line
  ll   longlist  show the whole current function
  p x            evaluate/print an expression, e.g.  p my_var
  pp x           pretty-print a nested dict/list
  w    where     show the call stack
  u / d          move up / down the call stack
  b 12           set a breakpoint at line 12 (b alone lists breakpoints)
  q    quit      exit the debugger

QUICK BEFORE/AFTER
------------------
  Before:  print("DEBUG x =", x)
  After:   breakpoint()   # then type  p x  at the prompt

EOF

# ---------- 5. Optional: launch the debugger on a target file ----------
TARGET="${1:-}"
if [ -n "$TARGET" ] && [ -f "$TARGET" ]; then
  echo "Launching debugger on: $TARGET"
  "$PY" -m pdb "$TARGET"
elif [ -n "$TARGET" ]; then
  echo "NOTE: '$TARGET' not found - skipping debugger launch."
fi

echo
echo "Done. Drop a breakpoint() into your code and rerun to enter the debugger."
