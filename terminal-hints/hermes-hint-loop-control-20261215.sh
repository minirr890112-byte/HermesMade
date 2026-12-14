#!/bin/sh
# hermes-hint-loop-control-20261215.sh — break vs continue: see & fix your loop-control bugs
# Usage: ./hermes-hint-loop-control-20261215.sh [--demo] [--card] [-f file.py | -e "code"]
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

# ---- run the embedded stdlib-only engine (quoted heredoc: shell won't expand $ or backticks) ----
"$PY" - "$MODE" "$FILE" "$EXPR" <<'PYEOF'
import sys, ast, textwrap

def hr(title):
    print()
    print("=" * 66)
    print("  " + title)
    print("=" * 66)

def demo():
    hr("DEMO 1 — break vs continue inside a for loop")
    print("break    -> leave the loop IMMEDIATELY, skip all remaining items")
    print("continue -> skip to the NEXT item (finish this one early, keep looping)")
    print()
    print("for n in range(5):")
    print("    if n == 2:")
    print("        continue   # skip n==2, keep going")
    print("    print('continue demo ->', n)")
    for n in range(5):
        if n == 2:
            continue
        print("    continue demo ->", n)
    print()
    print("for n in range(5):")
    print("    if n == 2:")
    print("        break      # stop the WHOLE loop at n==2")
    print("    print('break demo    ->', n)")
    for n in range(5):
        if n == 2:
            break
        print("    break demo    ->", n)
    print()
    print("NOTICE: 'continue' printed 0,1,3,4 (skipped only 2).")
    print("        'break'    printed 0,1   (stopped forever at 2).")

    hr("DEMO 2 — 'continue' as the LAST line of a loop is a no-op")
    print("If the loop has nothing after it, 'continue' does NOTHING")
    print("(there is nothing left to skip). This is the #1 beginner bug:")
    print()
    print("while f < q:")
    print("    f += 1")
    print("    if f == q:")
    print("        ...")
    print("        continue   # <- pointless: loop would restart here anyway")
    print()
    print("Fix: use 'break' to EXIT, or just delete the trailing 'continue'.")

    hr("DEMO 3 — break/continue in a NESTED loop only affect the INNER loop")
    for i in range(1, 4):
        for j in range(1, 4):
            if j == 2:
                continue  # skips only the inner j==2, outer i keeps going
            print(f"    i={i} j={j}")
    print("    ^ 'continue' inside the inner loop skipped only j==2 for each i.")
    print("      The outer loop (i) was NEVER skipped.")

    hr("DEMO 4 — 'while True' without a break runs FOREVER")
    print("while True:          # no way out unless you 'break'")
    print("    ...")
    print("    if done:")
    print("        break        # <- this break is what stops it")
    print()
    print("(demo not executed on purpose — it would hang!)")

    hr("DEMO 5 — forgot to reset your counter? (the exact bug from r/learnpython)")
    print("This prints the square of the first 3 whole numbers WRONG")
    print("because f is not reset between outer iterations:")
    print()
    for q in range(1, 4):
        f = 0          # <-- comment this line out to see the bug
        total = 0
        while f < q:
            total += q
            f += 1
        print(f"    q={q} -> total={total}")
    print()
    print("If you forget 'f = 0' (and 'total = 0') inside the outer loop,")
    print("the counter keeps its OLD value and the inner loop never runs again.")

def card():
    hr("break vs continue — the 30-second reference card")
    print("BREAK    : 'I'm out.'  Stop the loop entirely. Execution jumps to")
    print("           the line AFTER the loop. Remaining items are skipped.")
    print("CONTINUE : 'Next!'     Skip the REST of THIS iteration only, then")
    print("           move to the next item (or re-check the while condition).")
    print("PASS     : 'Nothing.'  A placeholder that does literally nothing.")
    print("           (Not a loop-control keyword — just an empty statement.)")
    print()
    print("Rules of thumb:")
    print("  1. 'break'    = exit the loop completely")
    print("  2. 'continue' = skip to the next iteration")
    print("  3. A 'continue' on the last line of a loop is a no-op -> delete it")
    print("  4. break/continue only affect the INNERMOST loop they sit in")
    print("  5. A 'while True' loop MUST contain a 'break' somewhere, or it")
    print("     never ends (Ctrl+C to stop a runaway script)")
    print("  6. For 'while' loops that count up, reset the counter INSIDE the")
    print("     outer loop — otherwise the inner loop won't run next time")

def scan_stmt(stmt, info):
    """Count direct break/continue in a loop body, stopping at nested loops."""
    if isinstance(stmt, ast.Break):
        info["breaks"] += 1
    elif isinstance(stmt, ast.Continue):
        info["continues"] += 1
    elif isinstance(stmt, (ast.For, ast.While)):
        pass  # nested loop: analyzed separately at depth+1
    else:
        for child in ast.iter_child_nodes(stmt):
            scan_stmt(child, info)

def analyze_single(loop, kind, depth):
    info = {"kind": kind, "lineno": loop.lineno, "depth": depth,
            "breaks": 0, "continues": 0, "last_continue": False,
            "while_true": False}
    if kind == "while":
        info["while_true"] = (isinstance(loop.test, ast.Constant)
                              and loop.test.value is True)
    body = list(loop.body)
    if body and isinstance(body[-1], ast.Continue):
        info["last_continue"] = True
    for s in body:
        scan_stmt(s, info)
    return info

def find_loops(tree):
    loops = []
    def walk(node, loop_depth):
        if isinstance(node, ast.For):
            loops.append(analyze_single(node, "for", loop_depth))
            for child in node.body:
                walk(child, loop_depth + 1)
        elif isinstance(node, ast.While):
            loops.append(analyze_single(node, "while", loop_depth))
            for child in node.body:
                walk(child, loop_depth + 1)
        else:
            for child in ast.iter_child_nodes(node):
                walk(child, loop_depth)
    walk(tree, 0)
    return loops

def coach(code):
    hr("Loop-control coach — scanning your code")
    try:
        tree = ast.parse(code)
    except SyntaxError as e:
        print(f"✗ Could not parse your code: {e}")
        return 1
    loops = find_loops(tree)
    if not loops:
        print("No for/while loops found in your code.")
        return 0
    for L in loops:
        indent = "  " * L["depth"]
        tag = "while" if L["kind"] == "while" else "for "
        print(f"{indent}[{tag}] line {L['lineno']}  (nesting depth {L['depth']})")
        if L["while_true"] and L["breaks"] == 0:
            print(f"{indent}  ⚠  'while True' with no 'break' -> infinite loop. Add a break.")
        if L["last_continue"]:
            print(f"{indent}  ⚠  'continue' is the LAST line of this loop -> it does nothing. Delete it or use 'break'.")
        if L["depth"] > 0 and (L["breaks"] or L["continues"]):
            print(f"{indent}  ℹ  break/continue here only affect the INNERMOST loop, not the outer one.")
        if L["breaks"] == 0 and L["continues"] == 0 and not L["while_true"] and not L["last_continue"]:
            print(f"{indent}  ✓  looks fine (no break/continue to worry about)")
        else:
            print(f"{indent}  ·  found {L['breaks']} break(s), {L['continues']} continue(s)")
    print()
    print("Reference: break = exit the loop entirely | continue = skip to next item")
    print("For the classic 'while f < q' bug: reset f (and any accumulators) INSIDE")
    print("the outer loop, before the inner loop starts.")
    return 0

def help_text():
    print("Usage: ./hermes-hint-loop-control-20261215.sh [OPTIONS]")
    print("")
    print("Modes:")
    print("  --demo              (default) run annotated break-vs-continue demos")
    print("  --card              print the 30-second reference card")
    print("  -f file.py          scan a Python file and flag loop-control bugs")
    print("  -e \"code\"           scan inline code (quote it)")
    print("  -h, --help          show this help")
    print("")
    print("Examples:")
    print("  ./hermes-hint-loop-control-20261215.sh --card")
    print("  ./hermes-hint-loop-control-20261215.sh -f my_script.py")
    print("  ./hermes-hint-loop-control-20261215.sh -e \"while True: pass\"")
    return 0

def main(argv):
    mode = argv[0] if len(argv) > 0 else "demo"
    if mode == "demo":
        demo(); return 0
    if mode == "card":
        card(); return 0
    if mode == "help":
        return help_text()
    if mode == "coach":
        fname = argv[1] if len(argv) > 1 else ""
        expr = argv[2] if len(argv) > 2 else ""
        code = ""
        if fname:
            try:
                code = open(fname, encoding="utf-8", errors="replace").read()
                print(f"(reading {fname})")
            except OSError as e:
                print(f"✗ Could not read {fname}: {e}")
                return 1
        elif expr:
            code = expr
        else:
            print("✗ coach mode needs -f file.py or -e \"code\". See --help.")
            return 1
        return coach(code)
    print(f"Unknown mode: {mode}"); return 1

# shell passes: python3 - MODE FILE EXPR
if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PYEOF
