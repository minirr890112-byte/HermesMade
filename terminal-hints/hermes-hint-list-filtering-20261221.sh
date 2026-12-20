#!/bin/sh
# hermes-hint-list-filtering-20261221.sh — filter a list by substring/suffix against a reference list
# Usage: ./hermes-hint-list-filtering-20261221.sh [--demo] [--card] [-f file.py | -e "code"]
# Safe for beginners • POSIX-compliant • Idempotent • read-only (never edits your files)
set -u

MODE="demo"
FILE=""
EXPR=""

# ---- argument parsing (POSIX sh, no [[ ]]) ----
while [ $# -gt 0 ]; do
  case "$1" in
    --demo)
      MODE="demo"; shift ;;
    --card|--cards|--reference)
      MODE="card"; shift ;;
    -f|--file)
      FILE="${2:-}"; MODE="coach"; shift 2 ;;
    -e|--eval|--code)
      EXPR="${2:-}"; MODE="coach"; shift 2 ;;
    -h|--help)
      MODE="help"; shift ;;
    *)
      echo "Unknown option: $1 (see --help)"; exit 1 ;;
  esac
done

# ---- probe for a WORKING python3 (macOS /usr/bin/python3 can be a broken Xcode stub) ----
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH. Install Python 3 first, then re-run."
  exit 1
fi

MODE="$MODE" FILE="$FILE" EXPR="$EXPR" "$PY" - <<'PYEOF'
import os, sys, ast

MODE = os.environ.get("MODE", "demo")
FILE = os.environ.get("FILE", "")
EXPR = os.environ.get("EXPR", "")

CARD = """\
LIST FILTERING CHEAT CARD
=========================

The real question (r/learnpython): "select items from a list by the TAIL END of
their strings, matching against a reference list" (e.g. pick 'alfa=OK' when
ref = ['OK', 'GOOD']).

# WRONG — exact whole-string membership only. 'alfa=OK' in ['OK'] is False.
result = [v for v in mylist if v in ref]

# RIGHT — test the SUFFIX with str.endswith() (accepts a tuple of suffixes)
result = [v for v in mylist if v.endswith(("OK", "GOOD"))]

# RIGHT — match a reference list with any()
result = [v for v in mylist if any(v.endswith(s) for s in ref)]   # any suffix
result = [v for v in mylist if any(s in v for s in ref)]          # any substring

# The "x AND y" case — TWO conditions on the same item
result = [v for v in mylist if ("A" in v) and v.endswith("B")]

Key ideas
  • v in ref            -> EXACT whole-string membership, NOT substring/suffix.
  • v.endswith(("a","b")) -> tuple form tests several suffixes at once.
  • any(gen)            -> True if ANY element matches (all() = every one).
  • [x for x in lst if cond] -> list comprehension == the filter loop.
"""

HELP = """\
Usage: %s [--demo] [--card] [-f file.py | -e "code"]

Modes:
  --demo           Run a live worked example (default).
  --card           Print the reference cheat card.
  -f file.py       Coach mode: scan a file for filtering anti-patterns.
  -e "code"        Coach mode: scan a one-line snippet.
  -h, --help       This message.

Safe for beginners: read-only, no files are modified, Python stdlib only.
""" % os.path.basename(sys.argv[0])


def demo():
    print("==> List filtering — live worked example\n")
    mylist = ["alfa=OK", "beta=GOOD", "gamma=BAD", "delta=OK"]
    ref = ["OK", "GOOD"]
    wrong = [v for v in mylist if v in ref]
    right_end = [v for v in mylist if v.endswith(("OK", "GOOD"))]
    right_any = [v for v in mylist if any(v.endswith(s) for s in ref)]
    print("  mylist =", mylist)
    print("  ref    =", ref)
    print("  WRONG  [v for v in mylist if v in ref]            ->", wrong)
    print("  RIGHT  [v for v in mylist if v.endswith(tuple)]    ->", right_end)
    print("  RIGHT  [v for v in mylist if any(v.endswith(s) ...)] ->", right_any)
    print("\n  Tip: 'in' is exact match. Use endswith()/startswith() or any(s in v ...) for substrings.")


class Finder(ast.NodeVisitor):
    def __init__(self):
        self.append_loops = []      # manual for/if/append filter loops
        self.filter_lambdas = []    # filter(lambda ...)
        self.exact_in_comps = []    # comprehension with 'if v in ref' (exact membership)

    def visit_For(self, node):
        for stmt in node.body:
            if isinstance(stmt, ast.If):
                for s in ast.walk(stmt):
                    if isinstance(s, ast.Call) and isinstance(s.func, ast.Attribute) \
                            and s.func.attr == "append":
                        self.append_loops.append(node.lineno)
                        break
        self.generic_visit(node)

    def visit_Call(self, node):
        if isinstance(node.func, ast.Name) and node.func.id == "filter" \
                and node.args and isinstance(node.args[0], ast.Lambda):
            self.filter_lambdas.append(node.lineno)
        self.generic_visit(node)

    def visit_ListComp(self, node):
        for g in node.generators:
            for cond in g.ifs:
                if isinstance(cond, ast.Compare) \
                        and any(isinstance(op, ast.In) for op in cond.ops) \
                        and any(isinstance(c, ast.Name) for c in cond.comparators):
                    self.exact_in_comps.append(node.lineno)
        self.generic_visit(node)


def coach(src, label):
    print("==> Coach — scanning %s\n" % label)
    try:
        tree = ast.parse(src)
    except SyntaxError as e:
        print("  ⚠ Could not parse: %s (line %s). Fix the syntax error first." % (e.msg, e.lineno))
        return
    f = Finder()
    f.visit(tree)

    hits = 0
    if f.append_loops:
        hits += len(f.append_loops)
        print("  • Line(s) %s: manual for/if/append loop found." % sorted(set(f.append_loops)))
        print("      Replace with a comprehension:  result = [x for x in seq if cond]")
    if f.filter_lambdas:
        hits += len(f.filter_lambdas)
        print("  • Line(s) %s: filter(lambda ...) found." % sorted(set(f.filter_lambdas)))
        print("      More readable as a comprehension:  [x for x in seq if cond]")
    if f.exact_in_comps:
        hits += len(f.exact_in_comps)
        print("  • Line(s) %s: comprehension using 'if v in ref' (EXACT match only)." % sorted(set(f.exact_in_comps)))
        print("      If you meant substring/suffix, use:  any(s in v for s in ref)  or  v.endswith((...))")
    if hits == 0:
        print("  ✓ No common filtering anti-patterns found.")
    else:
        print("\n  Run --card for the full reference, or --demo for a live example.")


if MODE == "help":
    print(HELP)
elif MODE == "card":
    print(CARD)
elif MODE == "coach":
    if FILE:
        try:
            with open(FILE, "r") as fh:
                coach(fh.read(), FILE)
        except OSError as e:
            print("✗ Cannot read %s: %s" % (FILE, e))
    elif EXPR:
        coach(EXPR, "<code>")
    else:
        print("coach mode needs -f file.py or -e \"code\" (see --help)")
else:
    demo()
PYEOF
