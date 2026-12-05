#!/bin/sh
# hermes-hint-dependency-conflict-20261206.sh — fix "I installed a new package and it broke my project"
# Usage: ./hermes-hint-dependency-conflict-20261206.sh [package-name]
#
# Root cause (r/learnpython, Dec 2026): installing a NEW package can silently
# upgrade an EXISTING dependency (numpy / pandas / etc.) to a new major version,
# breaking code that worked minutes earlier. This script diagnoses what changed
# and shows how to pin and roll back — without changing anything itself.
#
# Safe for beginners • POSIX-compliant • Read-only (never installs/uninstalls) • No sudo
set -u

echo "==> Python dependency doctor — 'a new package broke my project'"

# Locate a working Python interpreter (python3 > python > py launcher)
PY=""
for c in python3 python py; do
  if command -v "$c" >/dev/null 2>&1; then PY="$c"; break; fi
done
if [ -z "$PY" ]; then
  echo "✗ No Python found on PATH. Install it first: https://python.org/downloads/"
  exit 1
fi
echo "→ Interpreter: $PY ($("$PY" --version 2>&1))"

# 1) Are you inside a virtual environment? (root cause of most silent upgrades)
if [ -n "${VIRTUAL_ENV:-}" ]; then
  echo "✓ Inside a virtual environment: $VIRTUAL_ENV (correct setup)"
else
  echo "⚠ NOT inside a virtual environment."
  echo "  Installing into the global/system Python is why one new package can change"
  echo "  versions that other projects depend on."
fi

# 2) Detect broken / incompatible dependencies
echo ""
echo "→ Step 1 — check for broken dependencies (pip check):"
if "$PY" -m pip check 2>/dev/null; then
  echo "  ✓ No broken dependencies reported."
else
  echo "  ⚠ Conflicts found — the lines above name the packages and required version ranges."
fi

# 3) Show current versions of the packages most often bumped by silent upgrades
echo ""
echo "→ Step 2 — current versions of version-sensitive packages:"
found=0
for pkg in numpy pandas matplotlib scipy scikit-learn tensorflow torch; do
  v=$("$PY" -m pip show "$pkg" 2>/dev/null | awk '/^Version:/{print $2}')
  if [ -n "$v" ]; then
    printf "    %-14s %s\n" "$pkg" "$v"
    found=1
  fi
done
[ "$found" -eq 0 ] && echo "  (none of the common ones installed — check yours with: $PY -m pip show <package>)"

# 4) Show what pip would upgrade next time you install anything
echo ""
echo "→ Step 3 — what pip wants to change (outdated packages):"
"$PY" -m pip list --outdated 2>/dev/null | head -20 || \
  echo "  (could not query PyPI — offline? skip this step)"

# 5) The actual fix: pin + roll back
echo ""
echo "→ Step 4 — the fix:"
echo "  a) Capture the versions that WORK so they can't drift:"
echo "       $PY -m pip freeze > requirements.txt"
echo "  b) Roll a specific package back to the version that worked:"
echo "       $PY -m pip install '<pkg>==<version>'"
echo "       e.g. $PY -m pip install 'numpy==1.26.4' 'pandas==2.1.4'"
echo "  c) Going forward, only upgrade deps when you ask for it:"
echo "       $PY -m pip install --upgrade-strategy only-if-needed -r requirements.txt"
echo ""
echo "  Root cause: pip's default 'eager' upgrade strategy bumps existing dependencies"
echo "  whenever you add something new. Two habits prevent the breakage:"
echo "     1) Always install inside a venv:"
echo "        $PY -m venv .venv && source .venv/bin/activate"
echo "     2) Keep a pinned requirements.txt and reinstall from it."

echo ""
echo "✓ Done. This script only diagnoses and prints commands — nothing was installed,"
echo "  uninstalled, or modified."
