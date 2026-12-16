#!/bin/sh
# hermes-hint-pip-safety-20261217.sh — verify pip packages are safe (typosquats, CVEs, version pinning)
# Usage: ./hermes-hint-pip-safety-20261217.sh [pkg1 pkg2 ...]
# Safe for beginners • POSIX-compliant • Idempotent • Read-only (installs nothing)
#
# Answers the recurring beginner question: "Are these packages safe to pip install
# on a work PC?" — covers typosquatting, known vulnerabilities, dependency
# consistency, and version pinning. No sudo, no destructive operations.
set -u

echo "==> pip-safety — verify your Python packages are safe & pinned"

# --- 0. Find a working Python 3 (not just the macOS Xcode stub) ---
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH."
  echo "  Install from https://python.org, then re-run this script."
  exit 1
fi
echo "→ Using interpreter: $PY ($("$PY" --version 2>&1))"

# --- 1. Dependency consistency ---
echo
echo "==> 1/4 Dependency check (pip check)"
if "$PY" -m pip check 2>&1; then
  echo "  ✓ No broken requirements."
fi

# --- 2. Package identity (who/what is actually installed) ---
echo
echo "==> 2/4 Package identity (pip show) — look for a real Home-page, Author & License"
PKGS=${*:-"streamlit pdfplumber requests pandas"}
for p in $PKGS; do
  echo
  echo "  ── $p ──"
  INFO=$("$PY" -m pip show "$p" 2>/dev/null) || { echo "  ⚠ not installed: $p"; continue; }
  echo "$INFO" | command grep -E "^(Name|Version|Home-page|Author|License|Location):"
  NAME=$(echo "$INFO" | command sed -n 's/^Name: //p')
  if [ -n "$NAME" ] && [ "$NAME" != "$p" ]; then
    echo "  ⚠ TYPOSQUAT CHECK: you typed '$p' but the installed package is '$NAME'."
    echo "     Confirm you did not install a lookalike. Canonical page: https://pypi.org/project/$NAME/"
  fi
done

# --- 3. Known vulnerabilities ---
echo
echo "==> 3/4 Known vulnerabilities (pip-audit)"
if command -v pip-audit >/dev/null 2>&1; then
  pip-audit
else
  echo "  pip-audit not installed. Install the official PyPA vulnerability scanner with:"
  echo "    $PY -m pip install pip-audit"
  echo "  then run: $PY -m pip_audit"
fi

# --- 4. Pin exact versions ---
echo
echo "==> 4/4 Pin exact versions (freeze)"
"$PY" -m pip freeze
echo "  → To lock these exact versions for reproducible installs:"
echo "      $PY -m pip freeze > requirements.lock.txt"
echo "    Reinstall exactly this set later with: $PY -m pip install -r requirements.lock.txt"

# --- Guidance for the original 4 questions ---
echo
echo "==> Answers for 'is this safe on a work PC?'"
echo "  • Typosquatting: install by the EXACT canonical name; verify 'pip show' Name matches what you typed."
echo "  • Telemetry: Streamlit sends anonymous usage stats by default — disable with:"
echo "      streamlit run app.py --browser.gatherUsageStats false"
echo "    (or set: [browser] gatherUsageStats = false in ~/.streamlit/config.toml)"
echo "  • Data leaving your machine: only 'requests' opens network connections;"
echo "    pdfplumber / pandas / streamlit operate locally unless your code calls the network."
echo "  • Sensitive files: keep everything in a venv, never commit data to git,"
echo "    and review each package's Home-page + maintainer on PyPI before trusting it."

echo
echo "✓ Done. If pip-audit flags anything, upgrade with: $PY -m pip install --upgrade <pkg>"
