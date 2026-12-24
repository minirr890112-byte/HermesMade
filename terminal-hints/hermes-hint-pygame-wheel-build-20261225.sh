#!/bin/sh
# hermes-hint-pygame-wheel-build-20261225.sh — fix `error: failed to build "pygame" when getting requirements to build wheel`
# Usage: ./hermes-hint-pygame-wheel-build-20261225.sh
# Safe for beginners • POSIX-compliant • Idempotent • No sudo, no destructive ops
set -u

echo "==> pygame wheel-build fixer"

# Symptom recap (so the user knows this is the right hint)
echo ""
echo "Symptom:  pip install pygame  fails with:"
echo "    error: failed to build \"pygame\" when getting requirements to build wheel"
echo "Root cause: pip is trying to build pygame from SOURCE because no prebuilt"
echo "            wheel exists for your exact Python version. pygame 2.5.x ships"
echo "            wheels for a narrow set of Python versions; anything newer"
echo "            (or an outdated pip/setuptools) falls back to a source build"
echo "            that usually fails."
echo ""

# --- Resolve interpreter -----------------------------------------------------
PY="python3"
if ! command -v python3 >/dev/null 2>&1; then
  PY="python"
fi
if ! command -v "$PY" >/dev/null 2>&1; then
  echo "✗ No Python interpreter found. Install Python first: https://python.org"
  exit 1
fi
echo "→ Interpreter: $PY ($($PY --version 2>&1))"

# --- Idempotency: already works? --------------------------------------------
if $PY -c "import pygame" >/dev/null 2>&1; then
  echo "✓ pygame is already importable. Nothing to do."
  exit 0
fi

# --- Step 1: refresh the build backend (NEW root cause #1) ------------------
# An outdated pip/setuptools/wheel is a frequent trigger of "failed to build
# wheel" even when a wheel DOES exist — pip can't resolve/use it correctly.
echo ""
echo "1) Upgrading pip / setuptools / wheel (stale build backend is a common cause)"
$PY -m pip install --upgrade pip setuptools wheel 2>/dev/null \
  || $PY -m pip install --user --upgrade pip setuptools wheel 2>/dev/null \
  || echo "   ⚠ Could not upgrade (offline? externally-managed env?). Continuing…"

# --- Step 2: force a binary-only install to get a clean diagnostic -----------
echo ""
echo "2) Forcing binary-only install (never build from source)"
if $PY -m pip install --only-binary :all: pygame 2>/dev/null; then
  if $PY -c "import pygame" >/dev/null 2>&1; then
    echo "✓ pygame installed from a prebuilt wheel."
    exit 0
  fi
else
  echo "   → No prebuilt wheel for $($PY --version 2>&1)."
  echo "     pygame classic only ships wheels for certain Python versions."
fi

# --- Step 3: report the exact Python version vs what pygame supports ---------
echo ""
echo "3) Version check"
$PY --version 2>&1
echo "   pygame 2.5.2 wheels target Python ≤3.13 (approx). If you're on a newer"
echo "   Python (3.13/3.14+), use pygame-ce in step 4 instead."

# --- Step 4: pygame-ce — drop-in replacement with wheels for newer Python ----
echo ""
echo "4) Trying pygame-ce (community edition — 'import pygame' works unchanged)"
if $PY -m pip install --user pygame-ce 2>/dev/null || $PY -m pip install pygame-ce 2>/dev/null; then
  if $PY -c "import pygame; print('   pygame', pygame.version.ver, 'OK')" 2>/dev/null; then
    echo "✓ Done. pygame-ce installed; existing 'import pygame' code runs as-is."
    exit 0
  fi
fi

# --- Step 5: pre-release wheel ----------------------------------------------
echo ""
echo "5) Trying pre-release wheel (pip install pygame --pre)"
if $PY -m pip install --user pygame --pre 2>/dev/null || $PY -m pip install pygame --pre 2>/dev/null; then
  if $PY -c "import pygame" >/dev/null 2>&1; then
    echo "✓ Done. pygame (pre-release) installed."
    exit 0
  fi
fi

# --- Step 6: last resort guidance --------------------------------------------
echo ""
echo "⚠ Still failing. Most likely your Python is too new for pygame's stable"
echo "   wheel AND no build toolchain is present for a source build."
echo ""
echo "   Safe next options (pick one):"
echo "   • Use a Python version pygame supports, e.g.:"
echo "       python3.12 -m venv .venv && . .venv/bin/activate && pip install pygame"
echo "   • Or keep your Python and use pygame-ce (step 4 already tried it):"
echo "       python3 -m pip install pygame-ce"
echo ""
echo "   Not fixed? Paste the FULL error (not just the last line) — the first"
echo "   line usually names the real problem (e.g. missing C compiler, network)."
exit 1
