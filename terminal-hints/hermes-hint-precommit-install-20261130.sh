#!/bin/sh
# hermes-hint-precommit-install-20261130.sh — Fix pre-commit hooks that never run because `pre-commit install` was never executed
# Usage: ./hermes-hint-precommit-install-20261130.sh [path/to/repo]
# Safe for beginners • POSIX-compliant • Idempotent • No sudo

repo="${1:-.}"

echo "==> pre-commit doctor — 'my hooks are configured but never fire on commit'"
echo

# --- 1. Find the config file ------------------------------------------------
cfg=""
if [ -f "$repo/.pre-commit-config.yaml" ]; then
  cfg="$repo/.pre-commit-config.yaml"
elif [ -f "$repo/.pre-commit-config.yml" ]; then
  cfg="$repo/.pre-commit-config.yml"
else
  echo "✗ No .pre-commit-config.yaml found in '$repo'."
  echo
  echo "  If you haven't set up pre-commit yet, create a starter config with:"
  echo "      pre-commit sample-config > .pre-commit-config.yaml"
  exit 1
fi
echo "✓ Found config: $cfg"

# --- 2. Locate pre-commit ---------------------------------------------------
PC=""
if command -v pre-commit >/dev/null 2>&1; then
  PC="pre-commit"
elif command -v python3 >/dev/null 2>&1 && python3 -m pre_commit --version >/dev/null 2>&1; then
  PC="python3 -m pre_commit"
else
  echo "✗ pre-commit is not installed."
  echo
  echo "  Install it first:"
  if [ "$(uname)" = "Darwin" ]; then
    echo "      brew install pre-commit"
  else
    echo "      pip install --user pre-commit"
    echo "      # or: pipx install pre-commit"
  fi
  exit 1
fi
echo "✓ pre-commit found ($PC)"

# --- 3. Confirm we're in a git repo -----------------------------------------
cd "$repo" || { echo "✗ Cannot enter '$repo'"; exit 1; }
if [ ! -d .git ]; then
  echo "✗ '$repo' is not a git repository (no .git directory)."
  echo "  Run 'git init' first, then re-run this script."
  exit 1
fi

# --- 4. The actual root cause: git hook never wired up ----------------------
hook=".git/hooks/pre-commit"
if [ -x "$hook" ] && grep -q "pre-commit" "$hook" 2>/dev/null; then
  echo "✓ Git pre-commit hook is already installed — nothing to do."
else
  echo "✗ ROOT CAUSE: your .pre-commit-config.yaml is committed, but the git"
  echo "  hook was never installed. Every clone/checkout runs NO checks."
  echo
  echo "  Fixing now:"
  # shellcheck disable=SC2086  # intentional word-splitting of $PC
  $PC install
  echo
  echo "✓ pre-commit hook installed. Commits will now run your linters/formaters."
fi

# --- 5. Optional: wire up non-default hook types (e.g. commit-msg) ----------
if grep -q "commit-msg" "$cfg" 2>/dev/null; then
  cm=".git/hooks/commit-msg"
  if [ -x "$cm" ] && grep -q "pre-commit" "$cm" 2>/dev/null; then
    echo "✓ commit-msg hook already installed."
  else
    echo "→ Config references commit-msg hooks; installing that hook type too..."
    # shellcheck disable=SC2086
    $PC install --hook-type commit-msg
  fi
fi

# --- 6. Surface pre-existing violations (optional, not blocking) ------------
echo
echo "→ Tip: to check the whole repo for violations that would now block commits:"
echo "      $PC run --all-files"
echo
echo "✓ Done. Your hooks are now active. Re-running this script is safe (idempotent)."
