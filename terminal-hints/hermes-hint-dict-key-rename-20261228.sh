#!/bin/sh
# hermes-hint-dict-key-rename-20261228.sh — How to rename a dictionary key (and change values) safely
# Source pain: r/learnpython "How do I change both the value and the key in a dictionary?"
# Usage:
#   ./hermes-hint-dict-key-rename-20261228.sh                      # print reference (default)
#   ./hermes-hint-dict-key-rename-20261228.sh -d "old_key=new_key" # show the exact fix for a rename
#   ./hermes-hint-dict-key-rename-20261228.sh -f script.py          # scan a file for the unsafe in-loop rename bug
#   ./hermes-hint-dict-key-rename-20261228.sh -e 'code...'          # check an inline snippet
# Safe for beginners • POSIX-compliant • Idempotent • Read-only (never edits your files) • No sudo
set -u

# Locate a working Python 3 (guards against the macOS Xcode-license /usr/bin stub).
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.10 python3.9; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH." >&2
  exit 1
fi

exec "$PY" - "$@" <<'PYEOF'
import sys, re, os

REFERENCE = """\
HOW TO RENAME A DICTIONARY KEY (and change values) in Python
============================================================
Dictionary KEYS are immutable — you cannot edit a key "in place".
You create the NEW key and remove the OLD one. Here are the safe ways.

1) Simple rename (order does NOT matter — new key moves to the END):
       d = {"name": "Ada", "age": 36}
       d["full_name"] = d.pop("name")     # -> {"age": 36, "full_name": "Ada"}

2) Rename while PRESERVING insertion order (rebuild the dict):
       d = {("full_name" if k == "name" else k): v for k, v in d.items()}

3) Change a VALUE (just assign — this is the easy part):
       d["age"] = 37                       # value changes, key stays

4) Rename MANY keys at once (mapping table):
       renames = {"name": "full_name", "addr": "address"}
       d = {renames.get(k, k): v for k, v in d.items()}

THE BUG THIS PREVENTS
---------------------
Doing the rename inside a `for k in d:` loop raises:
       RuntimeError: dictionary changed size during iteration
The dict cannot grow/shrink while you iterate it. Either iterate over a
copy (`for k in list(d):`) or — cleaner — build a NEW dict as shown above.
"""

def rename_demo(old, new):
    d = {"name": "Ada", "age": 36, "city": "London"}
    # demonstrate against a demo dict so we never touch the user's data
    if old in d:
        if list(d).index(old) == len(d) - 1:
            d[new] = d.pop(old)
        else:
            d = {(new if k == old else k): v for k, v in d.items()}
    print("demo dict after rename %r -> %r:" % (old, new))
    for k, v in d.items():
        print("   %-12r: %r" % (k, v))
    print("\nUse this pattern in your own code:\n"
          "    d = {(new if k == old else k): v for k, v in d.items()}  # order-preserving\n"
          "    # or, if order doesn't matter:\n"
          "    # d[new] = d.pop(old)")

# -- detect the unsafe "mutate dict inside iteration" pattern in a snippet --
UNSAFE = re.compile(
    r"for\s+(\w+)\s+in\s+(?!list\(|tuple\(|set\(|sorted\(|reversed\()"
    r"(\w+)\s*:\s*\n\s*(?:del\s+\2|(\2)\s*\.\s*(?:pop|update|__setitem__)\s*\()",
    re.MULTILINE)

def scan(text, source):
    found = False
    for m in UNSAFE.finditer(text):
        found = True
        var, d = m.group(1), m.group(2)
        print("⚠ %s: you appear to mutate dict '%s' while iterating it with 'for %s in %s:'."
              % (source, d, var, d))
        print("  This raises 'RuntimeError: dictionary changed size during iteration'.")
        print("  Fix: iterate over a copy ->  for %s in list(%s):   OR build a new dict." % (var, d))
        print("  Correct key-rename idiom:  d = {(new if k==old else k): v for k,v in d.items()}\n")
    if not found:
        print("✓ %s: no unsafe in-loop dict mutation detected." % source)
    return found

def main():
    args = sys.argv[1:]
    if not args:
        print(REFERENCE)
        return 0
    if args[0] == "-d" and len(args) >= 2:
        spec = args[1]
        if "=" not in spec:
            print("✗ -d expects OLD=NEW (e.g. -d 'name=full_name')", file=sys.stderr)
            return 2
        old, new = spec.split("=", 1)
        print(REFERENCE)
        print("-" * 60)
        rename_demo(old, new)
        return 0
    if args[0] == "-f" and len(args) >= 2:
        path = args[1]
        if not os.path.isfile(path):
            print("✗ file not found: %s" % path, file=sys.stderr)
            return 2
        return 1 if scan(open(path).read(), path) else 0
    if args[0] == "-e" and len(args) >= 2:
        return 1 if scan(args[1], "<inline>") else 0
    print(REFERENCE)
    print("-" * 60)
    print("Unknown flags (ignored). Valid: [-d OLD=NEW] [-f file.py] [-e 'code']")
    return 0

if __name__ == "__main__":
    sys.exit(main())
PYEOF
