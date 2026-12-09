#!/bin/sh
# hermes-hint-circular-import-20261210.sh — detect & fix Python circular imports
# Usage: ./hermes-hint-circular-import-20261210.sh [path]    (default: current dir)
# Safe for beginners • POSIX-compliant • Idempotent • read-only (never edits your files)
set -u

DIR="${1:-.}"

echo "==> Circular-import doctor — scanning '$DIR' for import cycles"

# Pick a WORKING Python 3 (macOS /usr/bin/python3 can be a broken Xcode stub that exits 69)
PY=""
for c in python3 python python3.12 python3.11 python3.13 python3.14; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found. Install Python 3 first, then re-run."
  exit 1
fi
echo "  (using interpreter: $PY)"

# Embedded stdlib-only Python engine (quoted heredoc so the shell doesn't expand $ or backticks)
"$PY" - "$DIR" <<'PYEOF'
import sys, os, ast, collections

SKIP_DIRS = {".git", "__pycache__", "node_modules", ".venv", "venv", "env",
             "site-packages", ".mypy_cache", ".pytest_cache", ".tox", "build", "dist"}

def find_py(root):
    out = []
    for dp, dn, fn in os.walk(root):
        dn[:] = [d for d in dn if d not in SKIP_DIRS]
        for f in fn:
            if f.endswith(".py"):
                out.append(os.path.join(dp, f))
    return out

def top_name(path):
    return os.path.basename(path)[:-3]

def imports_in(path):
    try:
        src = open(path, encoding="utf-8", errors="ignore").read()
        tree = ast.parse(src)
    except Exception:
        return []
    res = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for a in node.names:
                res.append(a.name.split(".")[0])
        elif isinstance(node, ast.ImportFrom):
            if node.module:
                res.append(node.module.split(".")[0])
    return res

def scc_cycles(graph):
    # Tarjan strongly-connected components: a multi-node SCC == a cycle
    index, low, stack, on, idx, cycles = {}, {}, [], set(), [0], []
    def strong(v):
        index[v] = low[v] = idx[0]; idx[0] += 1
        stack.append(v); on.add(v)
        for w in graph.get(v, ()):
            if w not in index:
                strong(w); low[v] = min(low[v], low[w])
            elif w in on:
                low[v] = min(low[v], index[w])
        if low[v] == index[v]:
            comp = []
            while True:
                w = stack.pop(); on.discard(w); comp.append(w)
                if w == v:
                    break
            if len(comp) > 1:
                cycles.append(comp)
    for v in list(graph):
        if v not in index:
            strong(v)
    return cycles

def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    paths = find_py(root)
    if not paths:
        print("  (no .py files found under '%s')" % root)
        return 0
    names = {top_name(p) for p in paths}
    graph = collections.defaultdict(set)
    for p in paths:
        src = top_name(p)
        for imp in imports_in(p):
            if imp in names and imp != src:
                graph[src].add(imp)
    edges = sum(len(v) for v in graph.values())
    print("  Scanned %d .py files, %d import edges." % (len(paths), edges))
    cycles = scc_cycles(graph)
    if not cycles:
        print("  ✓ No circular imports detected. Your module layout is clean.")
        return 0
    print("  ✗ Found %d import cycle(s):" % len(cycles))
    for c in cycles:
        print("    cycle: " + " -> ".join(c) + " -> " + c[0])
    print("""
  How to fix a circular import (pick ONE):
  1. Move the shared code into a THIRD module (e.g. common.py) and import it from both.
  2. Or move one import INSIDE the function that uses it (defers the import until runtime).
  3. Or use TYPE_CHECKING for type-hint-only imports:
         from typing import TYPE_CHECKING
         if TYPE_CHECKING:
             from db import User
  Re-run this script after editing to confirm the cycle is gone.
""")
    return 0

if __name__ == "__main__":
    sys.exit(main())
PYEOF
