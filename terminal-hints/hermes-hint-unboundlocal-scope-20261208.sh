#!/bin/sh
# hermes-hint-unboundlocal-scope-20261208.sh — fix "UnboundLocalError: local variable 'x' referenced before assignment"
# Usage: ./hermes-hint-unboundlocal-scope-20261208.sh script.py   |   ./hermes-hint-unboundlocal-scope-20261208.sh -e "UnboundLocalError: local variable 'queue' referenced before assignment"
# Safe for beginners • POSIX-compliant • Idempotent • Read-only (never edits your code)

set -u

if [ "$#" -lt 1 ]; then
  echo "Usage:"
  echo "  $0 script.py          # statically find UnboundLocalError risks in a file"
  echo "  $0 -e 'error text'    # explain a pasted UnboundLocalError"
  echo "  $0 -l                 # list the fix patterns"
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "✗ python3 is not installed or not on your PATH."
  echo "  Install it first: https://www.python.org/downloads/"
  exit 1
fi

DOCTOR=$(cat <<'PYEOF'
import sys, os, ast

BANNER = "=" * 64

EXPLAIN = """
UnboundLocalError happens when you READ a variable in a function
BEFORE assigning to it -- AND that same name is assigned somewhere
else in the function.

The surprising rule: if you assign to a name ANYWHERE inside a function,
Python treats that name as LOCAL for the WHOLE function (it does not
fall back to the global/module variable). Reading it before the
assignment therefore has no value yet -> UnboundLocalError.

Three fixes (pick one):

 1. Don't shadow the outer name -- rename the local variable:
        queue = []           # global
        def worker():
            q = []           # local, new name  -> no conflict
            ...

 2. Use `global` (module-level) or `nonlocal` (enclosing function):
        def worker():
            global queue     # 'queue' refers to the global one
            queue = queue + [item]

 3. Pass it in / return it (the cleanest, avoids globals entirely):
        def worker(queue):
            queue = queue + [item]
            return queue

Most common cause in the wild: a counter or list defined at the top of a
script, then a function does `x = x + 1` or `x.append(...)` while another
line reads `x` first. `x = x + 1` is the classic: the right-hand `x` is read
before the left-hand assignment completes the local binding.
"""

def list_patterns():
    print(BANNER)
    print("UNBOUNDLOCAL DOCTOR -- fix patterns")
    print(BANNER)
    print(EXPLAIN.strip())
    print(BANNER)
    print("Remember: assignment ANYWHERE in a function = local EVERYWHERE.")
    return 0

def explain_error(msg):
    print(BANNER)
    print("UNBOUNDLOCAL DOCTOR")
    print(BANNER)
    print("You hit: " + msg.strip())
    print(EXPLAIN.strip())
    print(BANNER)
    print("Quick check: search the function for the FIRST line that ASSIGNS")
    print("to that name (x = ... , for x in ..., with ... as x, def x, import x).")
    print("Every read of that name ABOVE that line is the crash site.")
    return 0

# ---------------------------------------------------------------------------
# Static scan: find names that are assigned somewhere in a function but read
# before the first assignment. Walks statements in Python evaluation order
# (right-hand side of `=` is read BEFORE the left-hand side is written).
# ---------------------------------------------------------------------------
class Scanner:
    def __init__(self, func_name):
        self.func = func_name
        self.assigned = set()   # names assigned anywhere in this function
        self.risks = []         # (func, name, lineno)

    def check(self, name, lineno):
        if name in self.assigned and name not in self.bound and not self.flagged.get(name):
            self.risks.append((self.func, name, lineno))
            self.flagged[name] = True

    def read(self, node):
        for sub in ast.walk(node):
            if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Load):
                self.check(sub.id, sub.lineno)

    def bind(self, targets):
        for t in (targets if isinstance(targets, list) else [targets]):
            for sub in ast.walk(t):
                if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Store):
                    self.bound.add(sub.id)

    def walk_body(self, body):
        for s in body:
            self.walk(s)

    def walk(self, s):
        a = self.assigned
        if isinstance(s, ast.Assign):
            self.read(s.value)               # RHS first
            for t in s.targets:
                for sub in ast.walk(t):
                    if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Load):
                        self.check(sub.id, sub.lineno)
            self.bind(s.targets)
        elif isinstance(s, ast.AnnAssign):
            if s.value is not None:
                self.read(s.value)
            self.bind(s.target)
        elif isinstance(s, ast.AugAssign):   # x += 1 reads x then writes x
            self.read(s.value)
            for sub in ast.walk(s.target):
                if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Load):
                    self.check(sub.id, sub.lineno)
            self.bind(s.target)
        elif isinstance(s, ast.NamedExpr):   # walrus: value read, target written
            self.read(s.value)
            self.bind(s.target)
        elif isinstance(s, ast.For):
            self.read(s.iter)
            self.bind(s.target)
            self.walk_body(s.body)
            self.walk_body(s.orelse)
        elif isinstance(s, ast.While):
            self.read(s.test)
            self.walk_body(s.body)
            self.walk_body(s.orelse)
        elif isinstance(s, ast.If):
            self.read(s.test)
            self.walk_body(s.body)
            self.walk_body(s.orelse)
        elif isinstance(s, ast.With):
            for item in s.items:
                self.read(item.context_expr)
                if item.optional_vars:
                    self.bind(item.optional_vars)
            self.walk_body(s.body)
        elif isinstance(s, ast.Try):
            self.walk_body(s.body)
            for h in s.handlers:
                if h.name:
                    self.bound.add(h.name)
                self.walk_body(h.body)
            self.walk_body(s.orelse)
            self.walk_body(s.finalbody)
        elif isinstance(s, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            self.bound.add(s.name)           # nested scope; its own names handled separately
        elif isinstance(s, (ast.Import, ast.ImportFrom)):
            for n in s.names:
                self.bound.add((n.asname or n.name).split(".")[0])
        elif isinstance(s, ast.Delete):
            pass
        elif isinstance(s, (ast.Global, ast.Nonlocal)):
            pass                             # bound externally, handled at entry
        elif isinstance(s, ast.Return):
            if s.value is not None:
                self.read(s.value)
        elif isinstance(s, ast.Expr):
            self.read(s.value)
        elif isinstance(s, ast.Assert):
            self.read(s.test)
        else:
            # generic fallback: any Load of an assigned name counts as a risk
            for sub in ast.walk(s):
                if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Load):
                    self.check(sub.id, sub.lineno)

def scan_function(node):
    sc = Scanner(node.name)
    # names assigned anywhere in this function (Store, import, nested def/class)
    for sub in ast.walk(node):
        if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Store):
            sc.assigned.add(sub.id)
        elif isinstance(sub, (ast.Import, ast.ImportFrom)):
            for n in sub.names:
                sc.assigned.add((n.asname or n.name).split(".")[0])
        elif isinstance(sub, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            sc.assigned.add(sub.name)
    # global/nonlocal names are bound externally, so remove from local-assigned
    for sub in ast.walk(node):
        if isinstance(sub, ast.Global):
            sc.assigned -= set(sub.names)
        elif isinstance(sub, ast.Nonlocal):
            sc.assigned -= set(sub.names)
    # parameters and global/nonlocal names are bound at function entry
    sc.bound = set(a.arg for a in node.args.args + node.args.kwonlyargs)
    if node.args.vararg:
        sc.bound.add(node.args.vararg.arg)
    if node.args.kwarg:
        sc.bound.add(node.args.kwarg.arg)
    for sub in ast.walk(node):
        if isinstance(sub, ast.Global):
            sc.bound.update(sub.names)
        elif isinstance(sub, ast.Nonlocal):
            sc.bound.update(sub.names)
    sc.flagged = {}
    sc.walk_body(node.body)
    return sc.risks

def find_risks(path):
    try:
        src = open(path, encoding="utf-8").read()
    except OSError as e:
        print("✗ could not read " + path + ": " + str(e))
        return 1
    try:
        tree = ast.parse(src, filename=path)
    except SyntaxError as e:
        print("✗ not valid Python (syntax error) at line " + str(e.lineno) + ": " + (e.msg or ""))
        return 1

    risks = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            risks.extend(scan_function(node))

    dedup = {}
    for fn, name, lineno in risks:
        dedup.setdefault((fn, name), lineno)
    if not dedup:
        print("✓ no obvious UnboundLocalError risk found in " + path)
        print("  (If you still get the error, the read-before-assign may be data-dependent,")
        print("   e.g. inside an `if` that only sometimes runs. See `" + os.path.basename(sys.argv[0]) + " -l`.)")
        return 0
    print(BANNER)
    print("UNBOUNDLOCAL DOCTOR -- potential risks in " + path)
    print(BANNER)
    for (fn, name), lineno in sorted(dedup.items(), key=lambda kv: kv[1]):
        print("  line %-4d  function %-20s reads '%s' before assignment" % (lineno, fn + "()", name))
    print(BANNER)
    print("Fix: rename the local, add `global`/`nonlocal`, or pass it in / return it.")
    print("Full explanation: `" + os.path.basename(sys.argv[0]) + " -l`")
    return 0

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "-l":
        sys.exit(list_patterns())
    if len(sys.argv) > 1 and sys.argv[1] == "-e":
        sys.exit(explain_error(" ".join(sys.argv[2:]) if len(sys.argv) > 2 else "UnboundLocalError"))
    if len(sys.argv) > 1:
        sys.exit(find_risks(sys.argv[1]))
    sys.exit(explain_error(sys.stdin.read().strip() or "UnboundLocalError"))
PYEOF
)

if [ "$1" = "-l" ]; then
  python3 -c "$DOCTOR" -l
  exit 0
fi

if [ "$1" = "-e" ]; then
  shift
  python3 -c "$DOCTOR" -e "$@"
  exit 0
fi

python3 -c "$DOCTOR" "$@"
