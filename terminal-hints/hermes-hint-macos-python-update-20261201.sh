#!/bin/sh
# hermes-hint-macos-python-update-20261201.sh — Update Python on macOS the right way
# (no more "there is no simple command to update Python" confusion)
# Usage:  ./hermes-hint-macos-python-update-20261201.sh
# Safe for beginners • POSIX-compliant • Read-only diagnostic (prints commands, installs nothing) • No sudo
set -u

OS="$(uname -s)"
if [ "$OS" != "Darwin" ]; then
    echo "This hint targets macOS. Detected OS: $OS"
    echo "For other platforms, try hermes-hint-python-setup.sh"
    exit 0
fi

echo "==> macOS Python Update — the right way (per install source)"
echo ""

# ---- 0. Prerequisite sanity ----  (no `sudo` anywhere in this script)
if [ "$(id -u)" -eq 0 ]; then
    echo "⚠ Running as root — this is unnecessary. Run as your normal user."
fi

# ---- 1. Detect the current interpreter + version ---- 
P3="$(command -v python3 2>/dev/null || true)"
if [ -z "$P3" ]; then
    echo "✗ python3 not found on PATH."
    echo "  Install it first — see: hermes-hint-macos-python-install-20260929.sh"
    exit 1
fi

VER="$(python3 --version 2>&1 || true)"
echo "── Current state ──"
echo "  python3   -> $P3"
echo "  version   -> ${VER:-unknown}"
echo ""

# ---- 2. Pick the correct update command by install source ---- 
echo "── How to update, based on WHERE your Python lives ──"
echo ""

case "$P3" in
    /usr/bin/python3)
        echo "  [x] Apple Command-Line-Tools stub (not a real Python)."
        echo "      There is nothing useful to 'update' here — install a real Python:"
        echo "        curl -LsSf https://astral.sh/uv/install.sh | sh && uv python install 3.12"
        echo "      Or download the official installer: https://www.python.org/downloads/"
        ;;

    /opt/homebrew/*|/usr/local/*|*/homebrew/*)
        echo "  [✓] Homebrew Python — this is the 'no simple command' case solved:"
        echo "        brew update"
        echo "        brew upgrade python3        # or pin a major: brew upgrade python@3.13"
        echo "      Then confirm: python3 --version"
        echo "      (If you also want pip clean: python3 -m pip install --upgrade pip)"
        ;;

    /Library/Frameworks/Python.framework/*)
        echo "  [✓] python.org framework installer — Python cannot self-update."
        echo "      Download the latest macOS installer and run it (it overwrites in place):"
        echo "        1. https://www.python.org/downloads/"
        echo "        2. Run the .pkg, then: python3 --version"
        echo "      (Do NOT try 'pip install --upgrade python' — pip upgrades packages, not the interpreter.)"
        ;;

    */.pyenv/*|*pyenv*)
        echo "  [✓] pyenv-managed Python — update pyenv, then install the new version:"
        echo "        brew upgrade pyenv"
        echo "        pyenv install --list | tail   # pick the newest 3.13.x"
        echo "        pyenv install 3.13.x && pyenv global 3.13.x"
        ;;

    */.local/*|*uv*|*.local/bin/python3*)
        echo "  [✓] uv / standalone Python — one command:"
        echo "        uv python install 3.13"
        echo "        uv python pin 3.13           # inside your project"
        ;;

    *)
        echo "  [?] Unknown install source. Safest universal route:"
        echo "        brew update && brew upgrade python3"
        echo "      or use uv (recommended in 2026):"
        echo "        curl -LsSf https://astral.sh/uv/install.sh | sh && uv python install 3.13"
        ;;
esac

echo ""
echo "── Why 'update Python' feels impossible on macOS ──"
echo "  * macOS no longer ships Python (removed in macOS 12.3 Monterey)."
echo "  * /usr/bin/python3 is only a stub that triggers an old 3.9 CLT install."
echo "  * There is no single 'python update' command — the correct command"
echo "    depends on HOW Python was originally installed."
echo ""
echo "── After updating, verify ──"
echo "  python3 --version        # expect 3.12.x / 3.13.x"
echo "  command -v python3       # should NOT be /usr/bin/python3"
echo ""
echo "Done. Start every project in a venv: python3 -m venv .venv && source .venv/bin/activate"
