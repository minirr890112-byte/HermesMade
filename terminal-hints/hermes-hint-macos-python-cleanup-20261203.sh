#!/bin/sh
# hermes-hint-macos-python-cleanup-20261203.sh
# Purpose: Safely identify & remove old Python 3 versions on macOS — nothing is deleted for you.
# Usage:   sh hermes-hint-macos-python-cleanup-20261203.sh
# Safe for beginners • POSIX-compliant • Print-only (lists + shows the SAFE uninstall commands) • No sudo auto-run

set -u

echo "==> macOS Python Cleanup — find old versions & the safe way to remove them"

# 1. Platform check
OS="$(uname -s)"
if [ "$OS" != "Darwin" ]; then
    echo "✗ This hint targets macOS. Detected: $OS"
    echo "  On Linux, manage versions with your package manager or pyenv."
    exit 1
fi

# 2. What is currently active? (so you never remove the one in use)
echo ""
echo "── Currently active ──"
ACTIVE="$(command -v python3 2>/dev/null || true)"
if [ -n "$ACTIVE" ]; then
    echo "  python3  -> $ACTIVE"
    echo "  version  -> $(python3 --version 2>&1 || echo unknown)"
else
    echo "  python3  -> (not found)"
fi

# 3. Enumerate every installed Python 3.x (nothing deleted — this is a read-only inventory)
echo ""
echo "── Installed Python 3.x (inventory only) ──"

echo "  • python.org framework installs:"
if ls -d /Library/Frameworks/Python.framework/Versions/3.* >/dev/null 2>&1; then
    ls -d /Library/Frameworks/Python.framework/Versions/3.* 2>/dev/null | sed 's|.*/Versions/|      |'
else
    echo "      (none found)"
fi

echo "  • Homebrew Python versions:"
if command -v brew >/dev/null 2>&1; then
    brew list --versions 2>/dev/null | grep -i '^python' || echo "      (none found)"
else
    echo "      (brew not installed)"
fi

echo "  • pyenv versions:"
if command -v pyenv >/dev/null 2>&1; then
    pyenv versions 2>/dev/null || echo "      (none found)"
else
    echo "      (pyenv not installed)"
fi

echo "  • uv-managed Pythons:"
if command -v uv >/dev/null 2>&1; then
    uv python list 2>/dev/null | sed 's/^/      /' || echo "      (none found)"
else
    echo "      (uv not installed)"
fi

# 4. Safe removal commands — keyed to install source (you run these yourself, nothing auto-runs)
echo ""
echo "── Safe removal, by install source ──"
echo ""
echo "  ✓ Homebrew (recommended — clean & reversible):"
echo "      brew uninstall python@3.9        # replace with the exact old version above"
echo ""
echo "  ✓ pyenv (safest for keeping multiple versions):"
echo "      pyenv uninstall 3.9.18           # replace with the exact old version above"
echo ""
echo "  ✓ uv:"
echo "      uv python uninstall 3.9          # replace with the old minor version above"
echo ""
echo "  ⚠ python.org framework (manual — do NOT just rm the folder):"
echo "      There is no clean uninstall command. Leave old frameworks alone (each is ~100MB,"
echo "      harmless), OR use the official removal steps at python.org. If you must remove one,"
echo "      ALSO delete its symlinks in /usr/local/bin (e.g. python3.9, pip3.9) afterwards, and"
echo "      re-run this script to confirm. Verify the version is NOT used by any venv first:"
echo "        find ~ -name 'pyvenv.cfg' -maxdepth 4 -exec grep -l '3.9' {} \\;   # lists venvs pinned to 3.9"

# 5. Hard rules
echo ""
echo "── Never remove ──"
echo "  ✗ /usr/bin/python3  — Apple's Command-Line-Tools stub; macOS tooling depends on it."
echo "  ✗ The version your active venvs point to (check with the pyvenv.cfg command above)."
echo "  ✗ The 'currently active' version listed at the top of this output."

echo ""
echo "✓ Done. For the related 'how do I UPDATE Python on macOS' question, see:"
echo "    hermes-hint-macos-python-update-20261201.sh"
echo "  Pro tip: switch to pyenv or uv now and cleanup becomes a one-liner forever."
