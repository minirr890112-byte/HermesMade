#!/bin/sh
# hermes-hint-pip-installed-but-import-fails-20261211.sh
# Fix: "pip says 'Requirement already satisfied' but Python still says
#       ModuleNotFoundError: No module named 'X'"
# Source: r/learnpython — "Can't run matplotlib"
#         https://www.reddit.com/r/learnpython/comments/1yeh4qk/cant_run_matplotlib/
# Usage:
#   ./hermes-hint-pip-installed-but-import-fails-20261211.sh            # default: matplotlib
#   ./hermes-hint-pip-installed-but-import-fails-20261211.sh numpy      # check any package
# Safe for beginners • POSIX sh • Read-only (no sudo, no writes) • Idempotent
set -u

PKG="${1:-matplotlib}"

echo "==> Pain: pip installed '$PKG' but 'import $PKG' still fails"
echo "    (ModuleNotFoundError: No module named '$PKG')"
echo

# ------------------------------------------------------------------
# [1/3] The #1 cause: TWO different Pythons on your machine.
#       'pip install' lands in one interpreter; your script runs another.
# ------------------------------------------------------------------
echo "== [1/3] Which Python are you installing into vs. running? =="
PY_REAL=""; PY3_REAL=""
if command -v python >/dev/null 2>&1; then
    PY_REAL="$(python -c 'import sys; print(sys.executable)' 2>/dev/null)"
    printf "    %-8s -> %s\n" "python"  "${PY_REAL:-<unusable>}"
else
    printf "    %-8s -> (not on PATH)\n" "python"
fi
if command -v python3 >/dev/null 2>&1; then
    PY3_REAL="$(python3 -c 'import sys; print(sys.executable)' 2>/dev/null)"
    printf "    %-8s -> %s\n" "python3" "${PY3_REAL:-<unusable>}"
else
    printf "    %-8s -> (not on PATH)\n" "python3"
fi
echo

if [ -n "$PY_REAL" ] && [ -n "$PY3_REAL" ] && [ "$PY_REAL" != "$PY3_REAL" ]; then
    echo "    !! MISMATCH FOUND: 'python' and 'python3' are DIFFERENT interpreters."
    echo "       This is exactly why pip says 'already satisfied' but the import"
    echo "       fails: you installed into one and run the other."
else
    echo "    -> 'python' and 'python3' agree. If the import still fails, your"
    echo "       editor (VS Code / PyCharm) is likely using yet another interpreter."
fi
echo

# ------------------------------------------------------------------
# [2/3] Where did the package actually land?
# ------------------------------------------------------------------
echo "== [2/3] Where is '$PKG' actually installed? =="
for cmd in python python3; do
    if command -v "$cmd" >/dev/null 2>&1; then
        if "$cmd" -m pip show "$PKG" >/dev/null 2>&1; then
            loc="$("$cmd" -m pip show "$PKG" 2>/dev/null | sed -n 's/^Location: //p')"
            echo "    $cmd has '$PKG' -> ${loc:-<unknown location>}"
        else
            echo "    $cmd does NOT have '$PKG' installed"
        fi
    fi
done
echo "    -> If you ran 'pip install $PKG' but 'python3' doesn't have it, you"
echo "       installed into the wrong interpreter (see the fix below)."
echo

# ------------------------------------------------------------------
# [3/3] The fix — make pip and python always agree
# ------------------------------------------------------------------
echo "== [3/3] The fix =="
cat <<'EOF'
    1) Install AND run with the SAME command — always use 'python3 -m pip':
         python3 -m pip install matplotlib
         python3 your_script.py

    2) Never mix a bare 'pip install' with a bare 'python script.py' when
       'python' and 'python3' point to different interpreters (see [1/3]).

    3) VS Code / PyCharm users: the editor may use a different interpreter
       than your terminal. VS Code: Ctrl+Shift+P -> "Python: Select
       Interpreter" and pick the SAME Python you pip-install into.

    4) The bulletproof habit — a virtual environment. Inside an activated
       venv, 'python' and 'pip' always point to the same place:
         python3 -m venv .venv
         source .venv/bin/activate        # Windows: .venv\Scripts\activate
         python -m pip install matplotlib
         python your_script.py

    Verify the fix in one line (should print a real file path, no error):
         python3 -c "import matplotlib; print(matplotlib.__file__)"
EOF
echo
echo "==> Still stuck? Paste the output of this one-liner into your post:"
echo "    python3 -c 'import sys; print(sys.executable); print(sys.path)'"
