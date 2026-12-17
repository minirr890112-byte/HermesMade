#!/bin/sh
# hermes-hint-dict-keyerror-20261218.sh — diagnose & fix KeyError from dict.pop(), del, and key renaming
# Usage:
#   ./hermes-hint-dict-keyerror-20261218.sh your_script.py [more.py ...]
#   ./hermes-hint-dict-keyerror-20261218.sh --guide     # print the safe-pattern cheat sheet
# Safe for beginners • POSIX-compliant • Read-only (never modifies your files) • Python stdlib only
#
# Root cause (r/learnpython, Dec 2026): beginners mutate/rename dictionary keys and
# hit KeyError. Two recurring flavours seen this scan:
#   1. "How do I change both the value and the key in a dictionary?" — the rename
#      pattern d[new] = d.pop(old) blows up with KeyError if `old` is absent.
#   2. "d.pop(old_key) raises a KeyError faster than my motivation on a monday" —
#      dict.pop(key) without a default raises when the key is missing.
# This script scans your .py files with the AST (not regex) and flags every risky
# dict operation with the exact line number and the safe replacement. It changes
# NOTHING on disk.
set -u

# --- 0. Find a working Python 3 (macOS /usr/bin/python3 is sometimes a broken stub) ---
PY=""
for c in python3 python3.12 python3.11 python3.13 python3.14 python; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH."
  echo "  Install from https://python.org, then re-run this script."
  exit 1
fi

echo "==> dict KeyError doctor — flag risky pop()/del/rename before you run"
echo ""

# --- no-args guide mode ---
if [ "$#" -lt 1 ] || [ "$1" = "--guide" ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
  "$PY" - <<'GUIDE'
print("""SAFE DICT PATTERNS — cheat sheet
----------------------------------
1) Remove a key you are NOT sure exists:
     BAD : d.pop('key')            # KeyError if 'key' missing
     GOOD: d.pop('key', None)      # returns None instead of raising

2) Delete a key you are NOT sure exists:
     BAD : del d['key']            # KeyError if 'key' missing
     GOOD: if 'key' in d: del d['key']

3) Read a key you are NOT sure exists:
     BAD : v = d['key']            # KeyError if 'key' missing
     GOOD: v = d.get('key', None)  # default if absent

4) Rename a key while KEEPING its position (your original question):
     BAD : d['new'] = d.pop('old')          # whole line fails if 'old' missing
     GOOD:
       old = d.pop('old', None)
       if old is not None:
           d['new'] = old
     NOTE: plain dicts don't guarantee order for the *first* insertion, but in
     CPython (3.7+) insertion order is preserved, so this keeps the value in place.

Run this script on a file to scan it:
    ./hermes-hint-dict-keyerror-20261218.sh your_script.py
""")
GUIDE
  exit 0
fi

# --- scan mode ---
"$PY" - "$@" <<'PYEOF'
import sys, ast, os

def has_default(call):
    # pop(key, default) -> safe; pop(key, **{}) unlikely; count positional args
    return len(call.args) >= 2 or any(k.arg == 'default' for k in call.keywords)

def is_pop_call(node):
    return (isinstance(node, ast.Call)
            and isinstance(node.func, ast.Attribute)
            and node.func.attr == 'pop')

issues = []          # (file, line, col, kind, message, fix)

class DictDoctor(ast.NodeVisitor):
    def __init__(self, fname):
        self.fname = fname
        self.rename_pops = set()   # (lineno, col) of pop() already covered by a rename fix

    def visit_Call(self, node):
        # dict.pop(key) without a default -> KeyError risk (list.pop(index) is a
        # rare false positive; we note "if this is a dict" in the message).
        key = (node.lineno, node.col_offset)
        if key in self.rename_pops:
            return   # already flagged (more specifically) as a rename
        if is_pop_call(node) and len(node.args) >= 1 and not has_default(node):
            issues.append((self.fname, node.lineno, node.col_offset,
                           "pop()", ".pop(key) without a default raises KeyError if 'key' is missing",
                           "d.pop(key, None)  # returns None instead of raising"))
        self.generic_visit(node)

    def visit_Delete(self, node):
        for t in node.targets:
            if isinstance(t, ast.Subscript) and isinstance(t.value, ast.Name):
                issues.append((self.fname, t.lineno, t.col_offset,
                               "del", "del d[key] raises KeyError if 'key' is missing",
                               "if 'key' in d: del d['key']"))
        self.generic_visit(node)

    def visit_Assign(self, node):
        # rename pattern: d[new] = d.pop(old) -> fails before assignment if 'old' missing
        if (len(node.targets) == 1
                and isinstance(node.targets[0], ast.Subscript)
                and is_pop_call(node.value)
                and len(node.value.args) >= 1
                and not has_default(node.value)):
            # mark this pop() call so visit_Call skips the redundant generic flag
            self.rename_pops.add((node.value.lineno, node.value.col_offset))
            issues.append((self.fname, node.lineno, node.col_offset,
                           "rename", "d[new] = d.pop(old) loses the whole line if 'old' is missing",
                           "old = d.pop('old', None)\n    if old is not None: d['new'] = old"))
        self.generic_visit(node)

files = sys.argv[1:]
seen_any = False
for f in files:
    if not os.path.isfile(f):
        print(f"✗ Skipping (not a file): {f}")
        continue
    try:
        src = open(f, encoding='utf-8').read()
    except Exception as e:
        print(f"✗ Could not read {f}: {e}")
        continue
    try:
        tree = ast.parse(src, filename=f)
    except SyntaxError as e:
        print(f"⚠ {f}: syntax error, can't scan ({e})")
        continue
    before = len(issues)
    DictDoctor(f).visit(tree)
    if len(issues) == before:
        print(f"✓ {f}: no risky dict patterns found")

if not issues:
    print("\n==> Clean. No dict KeyError landmines detected.")
    sys.exit(0)

print(f"\n==> Found {len(issues)} risky dict operation(s):\n")
for (f, ln, col, kind, msg, fix) in issues:
    print(f"  {f}:{ln}:{col}  [{kind}]")
    print(f"     {msg}")
    print(f"     FIX: {fix}\n")

print("These are the places most likely to throw KeyError. Apply the fixes above\n"
      "(or re-run with `--guide` for the cheat sheet). Nothing was changed on disk.")
sys.exit(1)
PYEOF
