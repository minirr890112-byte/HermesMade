#!/bin/sh
# hermes-hint-dict-iteration-20261222.sh — Fix "RuntimeError: dictionary changed size during iteration"
# Usage: ./hermes-hint-dict-iteration-20261222.sh [-d "ERR"] [-f file.py] [-e "code"] [no args = reference]
# Safe for beginners • POSIX-compliant • Idempotent • Read-only (never edits your files)
set -u

# ---------------------------------------------------------------------------
# Locate a working Python 3.  `command -v python3` alone is NOT enough: on
# macOS, /usr/bin/python3 is a shim that aborts with the Xcode-license error,
# so we must actually probe (`-c 'import sys'`) and fall back through
# candidates rather than trust PATH order.
# ---------------------------------------------------------------------------
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14 python3.10; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found on PATH." >&2
  exit 1
fi

exec "$PY" - "$@" <<'PYEOF'
import sys, ast

# =========================================================================
#  A read-only "doctor" for the recurring r/learnpython pain:
#
#      RuntimeError: dictionary changed size during iteration
#
#  Source (r/learnpython, Dec 2026): "How do I change both the value and the
#  key in a dictionary?" — beginners loop over d.items()/d and try to rename
#  or delete keys mid-loop, which Python forbids because a dict's size must
#  not change while it is being walked.
#
#  This tool (a) recognises the exact error text, (b) statically finds the
#  mutation-inside-a-loop pattern and the d[new] = d.pop(old) rename pattern
#  in your code, and (c) prints safe, insertion-order-aware fixes.
# =========================================================================

REFERENCE = r"""
THE ERROR
    RuntimeError: dictionary changed size during iteration

WHAT IT MEANS
    You added or removed a key from a dict while a `for` loop was walking it.
    Python tracks the dict's size during iteration; changing it raises
    RuntimeError (and in 3.12+ it can also manifest as a KeyError or silently
    skip keys, because .items() is a live view).

THE WRONG WAY (the classic bug)
    d = {"year": 1994, "title": "foo"}
    for k in d:                      # live iteration
        if k == "year":
            d["release_year"] = d.pop(k)   # RuntimeError! changed size

THREE SAFE FIXES

    # 1. Iterate over a SNAPSHOT (list(d)) — smallest change, keeps order
    for k in list(d):
        if k == "year":
            d["release_year"] = d.pop(k)

    # 2. Build a NEW dict — cleanest when you are transforming many keys
    d = {("release_year" if k == "year" else k): v for k, v in d.items()}

    # 3. Rename a key directly (ONLY safe OUTSIDE a loop)
    d["release_year"] = d.pop("year")

NOTE on order (Python 3.7+ dicts preserve insertion order)
    Fix #3 moves the renamed key to the END.  If position matters, rebuild
    with an explicit key list (fix #2).  Also: dict.pop() / del / d[k] = v
    are all FINE outside a loop — the bug is only doing them mid-iteration.

RELATED TRAPS
    - Same RuntimeError on sets: mutate a set inside `for x in s` -> use
      `for x in list(s)` or build a new set.
    - d.items()/d.keys()/d.values() are LIVE views; snapshot with list(...).
    - Adding a NEW key (d[new] = v) inside the loop is just as illegal as
      deleting one — both change the size.
"""

ERROR_RE = r"RuntimeError:\s*dictionary changed size during iteration"

MUT_ATTRS = ("pop", "popitem", "update", "clear")

def iterated_name(iter_node):
    """Return the base dict name a `for` loop walks, or None."""
    if isinstance(iter_node, ast.Name):
        return iter_node.id
    if isinstance(iter_node, ast.Call):
        f = iter_node.func
        if (isinstance(f, ast.Attribute)
                and f.attr in ("items", "keys", "values")
                and isinstance(f.value, ast.Name)):
            return f.value.id
    return None

def is_mut_call(node, name):
    return (isinstance(node, ast.Call)
            and isinstance(node.func, ast.Attribute)
            and isinstance(node.func.value, ast.Name)
            and node.func.value.id == name
            and node.func.attr in MUT_ATTRS)

def is_pop_call(node, name):
    return is_mut_call(node, name) and node.func.attr == "pop"

class Doctor(ast.NodeVisitor):
    """Finds (a) mutation-of-the-iterated-dict inside a for loop, and
    (b) the composite `d[new] = d.pop(old)` rename pattern.

    Pitfall handled: the rename pattern is a COMPOSITE of two sub-patterns
    (a Subscript assignment AND a .pop() call on the RHS).  Without care it
    would be reported twice — once by the generic pop()/mutation rule and
    once by the rename rule.  We mark the RHS pop() location as `covered`
    *before* generic_visit descends into it, so the generic rule skips it.
    """
    def __init__(self, fname):
        self.fname = fname
        self.issues = []
        self.covered = set()          # (lineno, col) already flagged specifically

    def _add(self, kind, msg, node):
        key = (node.lineno, getattr(node, "col_offset", 0))
        if key in self.covered:
            return
        self.covered.add(key)
        self.issues.append((kind, node.lineno, msg))

    # -- composite rule: d[new] = d.pop(old)  (safe standalone, BUG in a loop)
    def visit_Assign(self, node):
        if (len(node.targets) == 1
                and isinstance(node.targets[0], ast.Subscript)
                and isinstance(node.targets[0].value, ast.Name)):
            name = node.targets[0].value.id
            if is_pop_call(node.value, name):
                # mark the RHS pop() BEFORE generic_visit descends into it
                self.covered.add((node.value.lineno, node.value.col_offset))
                self._add("rename",
                          f"`{name}[new] = {name}.pop(old)` renames a key "
                          f"(moves it to the end). Fine OUTSIDE a loop, but "
                          f"inside `for ... in {name}` it raises RuntimeError "
                          f"— iterate over list({name}) instead.",
                          node)
        self.generic_visit(node)

    # -- component rule: d.pop()/d.update()/d.clear()/d.popitem()
    def visit_Call(self, node):
        if is_mut_call(node, node.func.value.id if isinstance(node.func, ast.Attribute) else ""):
            # only flag when NOT already covered by the rename composite rule
            key = (node.lineno, getattr(node, "col_offset", 0))
            if key not in self.covered:
                self._add("mutate",
                          f"`{node.func.value.id}.{node.func.attr}()` mutates a "
                          f"dict. Safe alone; a RuntimeError if done while "
                          f"iterating that same dict.",
                          node)
        self.generic_visit(node)

    # -- for loop: mutation of the SAME dict being iterated
    def visit_For(self, node):
        name = iterated_name(node.iter)
        if name:
            scanner = BodyScanner(name, self)
            for stmt in node.body:
                scanner.visit(stmt)
        self.generic_visit(node)

class BodyScanner(ast.NodeVisitor):
    """Walk ONE loop body for mutations of `name`, skipping nested scopes."""
    def __init__(self, name, doctor):
        self.name = name
        self.doctor = doctor

    def _no_descend(self, node):   # new scope / nested loop -> handled elsewhere
        return None
    visit_FunctionDef = visit_AsyncFunctionDef = visit_Lambda = visit_ClassDef = _no_descend
    def visit_For(self, node): return   # nested loop: its own visit_For handles it

    def visit_Call(self, node):
        if is_mut_call(node, self.name):
            self.doctor._add("loop-mutate",
                             f"`{self.name}.{node.func.attr}()` changes the dict "
                             f"while `for ... in {self.name}` is iterating it "
                             f"-> RuntimeError. Iterate over list({self.name}) "
                             f"or build a new dict.",
                             node)
        self.generic_visit(node)

    def visit_Delete(self, node):
        for t in node.targets:
            if isinstance(t, ast.Subscript) and isinstance(t.value, ast.Name) and t.value.id == self.name:
                self.doctor._add("loop-mutate",
                                 f"`del {self.name}[...]` changes the dict while "
                                 f"`for ... in {self.name}` is iterating it -> "
                                 f"RuntimeError. Iterate over list({self.name}).",
                                 node)
        self.generic_visit(node)

    def visit_Assign(self, node):
        for t in node.targets:
            if isinstance(t, ast.Subscript) and isinstance(t.value, ast.Name) and t.value.id == self.name:
                self.doctor._add("loop-mutate",
                                 f"`{self.name}[...] = ...` adds/changes a key "
                                 f"while iterating {self.name} -> RuntimeError. "
                                 f"Iterate over list({self.name}) or build a "
                                 f"new dict.",
                                 node)
        self.generic_visit(node)


def diagnose(err_text):
    import re
    if re.search(ERROR_RE, err_text, re.I):
        print("✓ MATCHED: this is the classic 'dictionary changed size during iteration' bug.\n")
        print(REFERENCE)
        return 0
    print("✗ No 'dictionary changed size during iteration' signature found in that text.\n")
    print("  Common look-alikes:")
    print("    - KeyError            -> a key is missing; check spelling / .get(key)")
    print("    - set changed size    -> same fix, but for sets: iterate list(s)")
    print("  Re-run with the exact error text between quotes.")
    return 1


def scan_source(text, label):
    try:
        tree = ast.parse(text)
    except SyntaxError as e:
        print(f"✗ {label}: not valid Python — {e}")
        return 2
    doc = Doctor(label)
    doc.visit(tree)
    if not doc.issues:
        print(f"✓ {label}: no mutation-during-iteration or rename pattern found.")
        return 0
    print(f"⚠ {label}: {len(doc.issues)} issue(s) found:\n")
    for i, (kind, lineno, msg) in enumerate(doc.issues, 1):
        print(f"  [{i}] line {lineno} ({kind}): {msg}")
    print("\n" + REFERENCE)
    return 1


def main(argv):
    args = list(argv)
    if not args or args[0] in ("-h", "--help"):
        print("hermes-hint-dict-iteration — fix 'dictionary changed size during iteration'\n")
        print("Usage:")
        print("  $0                      print the reference (error + safe fixes)")
        print("  $0 -d \"ERR TEXT\"         diagnose a pasted error message")
        print("  $0 -f file.py            scan a file for the mutation pattern")
        print("  $0 -e \"CODE\"             scan a snippet (quoted)")
        print("  $0 -h                    this help")
        return 0
    if args[0] in ("-d", "--diagnose"):
        return diagnose(" ".join(args[1:]) or sys.stdin.read())
    if args[0] in ("-f", "--file"):
        if len(args) < 2:
            print("✗ -f needs a file path"); return 2
        try:
            with open(args[1], "r", encoding="utf-8") as fh:
                src = fh.read()
        except OSError as e:
            print(f"✗ cannot read {args[1]}: {e}"); return 2
        return scan_source(src, args[1])
    if args[0] in ("-e", "--eval"):
        if len(args) < 2:
            print("✗ -e needs a quoted snippet"); return 2
        return scan_source(args[1], "<snippet>")
    # unknown arg: still show the reference (harmless, idempotent)
    print(REFERENCE)
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PYEOF
