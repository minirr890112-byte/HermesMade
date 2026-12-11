#!/bin/sh
# hermes-hint-req-to-pyproject-20261212.sh — migrate requirements.txt -> pyproject.toml (PEP 621)
# Usage: ./hermes-hint-req-to-pyproject-20261212.sh [requirements.txt] [--dry-run] [--force]
# Safe for beginners • POSIX-compliant • Idempotent • never overwrites without --force
set -u

echo "==> requirements.txt -> pyproject.toml migrator (PEP 621)"

# Find a working Python 3 (guards against the macOS /usr/bin/python3 stub trap)
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
[ -z "$PY" ] && { echo "✗ no working Python 3 found on PATH"; exit 1; }

DOCTOR=$(cat <<'PYEOF'
import sys, os, re, shutil

def tom_str(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')

def parse_requirements(path):
    deps, skipped = [], []
    try:
        lines = open(path, encoding="utf-8").read().splitlines()
    except OSError as e:
        print(f"✗ cannot read {path}: {e}")
        return None, None
    for raw in lines:
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("-"):
            skipped.append(line)
            continue
        line = re.sub(r"\s+#.*$", "", line).strip()
        if line:
            deps.append(line)
    return deps, skipped

def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    dry_run = ("--dry-run" in argv) or ("-n" in argv)
    force = ("--force" in argv) or ("-f" in argv)

    req_path = args[0] if args else "requirements.txt"
    if not os.path.exists(req_path):
        print(f"✗ no {req_path} found in current directory")
        print("  hint: pass a path, e.g. ./hermes-hint-req-to-pyproject-20261212.sh path/to/requirements.txt")
        return 1

    deps, skipped = parse_requirements(req_path)
    if deps is None:
        return 1
    if not deps:
        print(f"✗ {req_path} has no parseable dependencies")
        return 1

    name = os.path.basename(os.getcwd()) or "my-project"
    name = re.sub(r"[^A-Za-z0-9._-]", "-", name).strip(".-") or "my-project"

    out = []
    out.append("[project]")
    out.append(f'name = "{tom_str(name)}"')
    out.append('version = "0.1.0"')
    out.append('description = "Migrated from requirements.txt"')
    out.append('requires-python = ">=3.9"')
    out.append("dependencies = [")
    for d in deps:
        out.append(f'    "{tom_str(d)}",')
    out.append("]")
    out.append("")
    out.append("[build-system]")
    out.append('requires = ["setuptools>=68"]')
    out.append('build-backend = "setuptools.build_meta"')
    text = "\n".join(out) + "\n"

    if dry_run:
        print("==> DRY RUN — would generate pyproject.toml:")
        print(text)
        return 0

    if os.path.exists("pyproject.toml") and not force:
        print("⚠ pyproject.toml already exists. Re-run with --force to back it up and overwrite.")
        return 1

    if os.path.exists("pyproject.toml"):
        shutil.copy2("pyproject.toml", "pyproject.toml.bak")
        print("→ backed up existing pyproject.toml -> pyproject.toml.bak")

    with open("pyproject.toml", "w", encoding="utf-8") as f:
        f.write(text)

    print(f"✓ wrote pyproject.toml with {len(deps)} dependencies")
    for s in skipped:
        print(f"  ⚠ skipped (not auto-migrated): {s}")
    print("")
    print("Next steps:")
    if shutil.which("uv"):
        print("  → uv detected: run `uv sync` to install + create uv.lock")
    else:
        print("  → install uv:  python3 -m pip install uv   (or curl -LsSf https://astral.sh/uv/install.sh | sh)")
        print("  → then:        uv sync")
    print("  → verify:      python3 -c \"import <pkg>\" for each dependency")
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PYEOF
)

"$PY" -c "$DOCTOR" "$@"
