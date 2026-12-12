#!/bin/sh
# hermes-hint-datetime-utcnow-20261213.sh — Fix "DeprecationWarning: datetime.datetime.utcnow() is deprecated"
# Usage: ./hermes-hint-datetime-utcnow-20261213.sh [--check|--fix] [path-or-file.py]
#   (default) scan the current directory and REPORT deprecated datetime calls
#   --fix     migrate them to timezone-aware equivalents (writes .bak backups)
# Safe for beginners • POSIX-compliant • Idempotent • No sudo • Python stdlib only
set -u

# Locate a working Python 3 (guards against the macOS Xcode-license /usr/bin stub).
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH." >&2
  exit 1
fi

exec "$PY" - "$@" <<'PYEOF'
import os, re, sys

# Deprecated since Python 3.12: these return naive UTC datetimes and are slated for removal.
# The correct, timezone-aware replacements are shown to the user.
PATTERNS = [
    (re.compile(r"\bdatetime\.datetime\.utcnow\s*\("),           "datetime.datetime.utcnow()",           "datetime.datetime.now(datetime.timezone.utc)"),
    (re.compile(r"\bdatetime\.datetime\.utcfromtimestamp\s*\("), "datetime.datetime.utcfromtimestamp()", "datetime.datetime.fromtimestamp(..., datetime.timezone.utc)"),
    (re.compile(r"(?<![\w.])datetime\.utcnow\s*\("),             "datetime.utcnow()",                    "datetime.now(timezone.utc)"),
    (re.compile(r"(?<![\w.])datetime\.utcfromtimestamp\s*\("),   "datetime.utcfromtimestamp()",          "datetime.fromtimestamp(..., timezone.utc)"),
]

def iter_py(path):
    if os.path.isfile(path):
        yield path
    else:
        for root, dirs, files in os.walk(path):
            dirs[:] = [d for d in dirs if d not in ('.git', '.venv', 'venv', '__pycache__', 'node_modules', 'env')]
            for f in files:
                if f.endswith('.py'):
                    yield os.path.join(root, f)

def find_hits(text):
    hits = []
    for lineno, line in enumerate(text.splitlines(), 1):
        for rx, label, _repl in PATTERNS:
            for m in rx.finditer(line):
                hits.append((lineno, m.start() + 1, label))
    hits.sort()
    return hits

def ensure_timezone_import(text):
    """If a bare `datetime.utcnow()` form is present, make sure `timezone` is imported."""
    m = re.search(r"from\s+datetime\s+import\s+([^\n]+)", text)
    if not m:
        return text
    names = [n.strip() for n in m.group(1).split(",") if n.strip()]
    if "timezone" in names:
        return text
    names.append("timezone")
    names.sort()
    return text.replace(m.group(0), "from datetime import " + ", ".join(names), 1)

def apply_fix(text):
    """Apply replacements. Bare-form fixes also add the `timezone` import when needed."""
    out = text
    # 1. utcnow() — safe, empty argument list, direct token replacement (consume the empty parens).
    out = re.sub(r"\bdatetime\.datetime\.utcnow\s*\(\s*\)", "datetime.datetime.now(datetime.timezone.utc)", out)
    out = re.sub(r"(?<![\w.])datetime\.utcnow\s*\(\s*\)", "datetime.now(timezone.utc)", out)
    # 2. utcfromtimestamp() — only auto-fix when the argument is simple (no nested parens/commas).
    def fix_fts_qualified(m):
        arg = m.group(1).strip()
        if not arg or re.search(r"[(),]", arg):
            return m.group(0)  # too complex — leave for manual fix
        return f"datetime.datetime.fromtimestamp({arg}, datetime.timezone.utc)"
    def fix_fts_bare(m):
        arg = m.group(1).strip()
        if not arg or re.search(r"[(),]", arg):
            return m.group(0)
        return f"datetime.fromtimestamp({arg}, timezone.utc)"
    out = re.sub(r"\bdatetime\.datetime\.utcfromtimestamp\(\s*([^()]*?)\s*\)", fix_fts_qualified, out)
    out = re.sub(r"(?<![\w.])datetime\.utcfromtimestamp\(\s*([^()]*?)\s*\)", fix_fts_bare, out)
    return out

def main(argv):
    fix = "--fix" in argv
    args = [a for a in argv if not a.startswith("--")]
    target = args[0] if args else "."

    if not os.path.exists(target):
        print(f"✗ path not found: {target}")
        return 1

    files = list(iter_py(target))
    total_hits = 0
    fixed_files = 0

    for path in sorted(files):
        try:
            with open(path, "r", encoding="utf-8") as fh:
                text = fh.read()
        except (OSError, UnicodeDecodeError):
            continue

        hits = find_hits(text)
        if not hits:
            continue

        total_hits += len(hits)
        print(f"\n📄 {path}")

        for lineno, col, label in hits:
            print(f"   ⚠ line {lineno}:{col} — {label} is deprecated (Python 3.12+)")

        if fix:
            new_text = apply_fix(text)
            if text == new_text:
                print("   → complex argument; see suggested replacements above for a manual edit.")
                continue
            # Add the timezone import only if a bare form was present in the original.
            if re.search(r"(?<![\w.])datetime\.(utcnow|utcfromtimestamp)\s*\(", text):
                new_text = ensure_timezone_import(new_text)
            backup = path + ".bak"
            with open(backup, "w", encoding="utf-8") as fh:
                fh.write(text)
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(new_text)
            fixed_files += 1
            print(f"   ✅ migrated (backup: {backup})")

    print()
    if total_hits == 0:
        print("✓ No deprecated datetime.utcnow()/utcfromtimestamp() calls found.")
        return 0

    print(f"Found {total_hits} deprecated call(s).")
    if not fix:
        print("\n💡 Fix it now:")
        print("   • datetime.datetime.utcnow()  →  datetime.datetime.now(datetime.timezone.utc)")
        print("   • datetime.utcnow()           →  datetime.now(timezone.utc)   (add `timezone` to `from datetime import ...`)")
        print("   • datetime.datetime.utcfromtimestamp(t) → datetime.datetime.fromtimestamp(t, datetime.timezone.utc)")
        print(f"\n   Re-run with --fix to migrate automatically:")
        print(f"   ./{os.path.basename(__file__)} --fix {target}")
    else:
        print(f"✅ Migrated {fixed_files} file(s). Backups saved as .bak — delete them once you've confirmed.")

    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PYEOF
