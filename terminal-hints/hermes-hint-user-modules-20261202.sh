#!/bin/sh
# hermes-hint-user-modules-20261202.sh — make your own Python modules importable from anywhere
# Usage: ./hermes-hint-user-modules-20261202.sh [modules-dir]
# Safe for beginners • POSIX-compliant • Idempotent
#
# Fixes the recurring r/learnpython pain:
#   "Where should I store user created modules?" (no PowerShell-style module path exists)
# It creates ONE folder for your reusable .py files, registers it on sys.path so
# `import mymodule` works in venv, conda, and plain python3, and drops in a sample.
set -e

MODDIR="${1:-$HOME/python_modules}"
PTH_NAME="hermes_user_modules.pth"

echo "==> Python user modules — make your own .py files importable everywhere"
echo "    Modules dir: $MODDIR"

# --- 0. Find a working Python (Windows may only have 'py' or 'python') ---
PY=""
for c in python3 python py; do
  if command -v "$c" >/dev/null 2>&1; then PY="$c"; break; fi
done
if [ -z "$PY" ]; then
  echo "✗ No Python interpreter found on PATH. Install Python first, then re-run."
  exit 1
fi
echo "→ Using interpreter: $PY"

# --- 1. Create the modules directory (idempotent) ---
if [ ! -d "$MODDIR" ]; then
  mkdir -p "$MODDIR"
  echo "→ Created $MODDIR"
else
  echo "→ $MODDIR already exists"
fi

# --- 2. Drop a sample module so you can test immediately ---
SAMPLE="$MODDIR/hello_hermes.py"
if [ ! -f "$SAMPLE" ]; then
  cat > "$SAMPLE" <<'EOF'
"""A minimal module to prove your personal modules dir is importable."""


def greet(name="world"):
    return f"Hello, {name}! Your own modules are importable now."
EOF
  echo "→ Added sample module: $SAMPLE"
else
  echo "→ Sample module already present"
fi

# --- 3. Register the dir on sys.path via a .pth file (auto for venv + plain python3) ---
SITE_PKGS="$("$PY" -c 'import site; print(site.getusersitepackages())' 2>/dev/null || true)"
if [ -n "$SITE_PKGS" ]; then
  mkdir -p "$SITE_PKGS"
  PTH_FILE="$SITE_PKGS/$PTH_NAME"
  if [ ! -f "$PTH_FILE" ]; then
    printf '%s\n' "$MODDIR" > "$PTH_FILE"
    echo "→ Registered $MODDIR via $PTH_FILE"
  else
    echo "→ Already registered in $PTH_FILE"
  fi
else
  echo "⚠ Could not detect user site-packages; relying on PYTHONPATH (step 4)."
fi

# --- 4. Add PYTHONPATH so conda/envs honor it too (idempotent, no sudo) ---
SHELL_RC="$HOME/.bashrc"
case "$SHELL" in
  *zsh*) SHELL_RC="$HOME/.zshrc" ;;
esac
touch "$SHELL_RC"
if grep -qF "$MODDIR" "$SHELL_RC" 2>/dev/null; then
  echo "→ PYTHONPATH already set in $SHELL_RC"
else
  {
    printf '\n# Added by hermes-hint-user-modules: make your own modules importable\n'
    printf 'export PYTHONPATH="%s${PYTHONPATH:+:$PYTHONPATH}"\n' "$MODDIR"
  } >> "$SHELL_RC"
  echo "→ Added PYTHONPATH to $SHELL_RC"
fi

# --- 5. Verification instructions ---
echo ""
echo "✓ Done. Verify it works in a NEW terminal (or after 'source $SHELL_RC'):"
echo "    $PY -c \"import hello_hermes; print(hello_hermes.greet('r/learnpython'))\""
echo ""
echo "Put any reusable .py file in $MODDIR and import it by filename:"
echo "    cp my_helpers.py $MODDIR/"
echo "    $PY -c \"import my_helpers\""
echo ""
if [ "$(uname -s | cut -c1-6)" = "MINGW" ] || [ "$(uname -s | cut -c1-4)" = "MSYS" ]; then
  echo "⚠ Windows note: PYTHONPATH set above only applies to this (Git Bash) shell."
  echo "  For cmd/PowerShell run once:  setx PYTHONPATH \"%USERPROFILE%\\python_modules\""
  echo "  or set it via System Properties > Environment Variables."
fi
