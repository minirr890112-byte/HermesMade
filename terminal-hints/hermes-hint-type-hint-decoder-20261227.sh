#!/bin/sh
# =============================================================================
#  hermes-hint-type-hint-decoder-20261227.sh
#
#  A read-only "decoder" for a recurring r/learnpython pain (Dec 2026):
#  running into type annotations (`x: int = 5`, `float | None`, `-> str`)
#  in code you didn't write, and not knowing what they mean, whether they
#  are enforced, or how to answer mypy/Pyright complaints about them.
#
#  Source signals (r/learnpython, 2026-12-14..16):
#   - "funny use of a colon in some code"  -> `DAY_END_HOLD: float | None = None`
#   - "What are good reasons to favor typing.Literal over an Enum?"
#   - "Pyright flags operator.truediv"     -> static-checker false positive
#
#  SAFE / READ-ONLY : installs nothing, edits nothing, needs no sudo.
#  IDEMPOTENT       : prints only; no files, no state.
#
#  Usage:
#    $0                 -> print the reference (annotations explained)
#    $0 -d "CODE LINE"  -> decode a pasted annotation line
#    $0 -e "ERR TEXT"   -> map a mypy/Pyright error to a plain-English fix
#    $0 -c file.py      -> list the annotations found in a file
#    $0 -h              -> this help
# =============================================================================

set -u

SELF="$0"

print_help() {
    printf '%s\n' \
        "Usage:" \
        "  $SELF                 reference table (type-hint syntax explained)" \
        "  $SELF -d \"CODE LINE\"   decode a pasted annotation line" \
        "  $SELF -e \"ERR TEXT\"    map a mypy/Pyright error to a fix" \
        "  $SELF -c file.py       list annotations found in a file" \
        "  $SELF -h               this help"
}

platform_detect() {
    case "$(uname -s)" in
        Darwin) printf 'macOS' ;;
        Linux)  printf 'Linux' ;;
        *BSD)   printf 'BSD' ;;
        MINGW*|MSYS*|CYGWIN*) printf 'Windows (Git-Bash/MSYS)' ;;
        *)      printf 'unknown' ;;
    esac
}

python_discover() {
    # Try candidates in order; VERIFY each actually runs (skips the broken
    # macOS /usr/bin/python3 Xcode-license shim, which prints a license error
    # and exits non-zero instead of running Python).
    for c in python3 python3.14 python3.13 python3.12 python3.11 python3.10 python; do
        if command -v "$c" >/dev/null 2>&1; then
            if "$c" -c 'import sys' >/dev/null 2>&1; then
                printf '%s' "$c"
                return 0
            fi
        fi
    done
    printf '%s' 'python3'
    return 1
}

# ---- flag parsing: every value-capturing flag MUST also set MODE ----
MODE="ref"
ARG=""
while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)           MODE="help";   shift ;;
        -d|--decode)         ARG="${2:-}";  MODE="decode"; shift 2 ;;
        -e|--error)          ARG="${2:-}";  MODE="error";  shift 2 ;;
        -c|--check)          ARG="${2:-}";  MODE="check";  shift 2 ;;
        *)                   ARG="${ARG:-}${ARG:+ }$1"; shift ;;
    esac
done

[ "$MODE" = "help" ] && { print_help; exit 0; }

PY="$(python_discover)"

printf '\n'
printf '%s\n' "== Type-hint decoder =="
printf '%-22s %s\n' "Platform detected:" "$(platform_detect)"
printf '%-22s %s\n' "Python found:" "$PY"
printf '\n'

# ---- embedded stdlib-only Python engine (reference/decode/error/check) ----
DOCTOR=$(cat <<'PYEOF'
import sys, re

BRIEF = {
    "int": "integer number",
    "float": "decimal number",
    "str": "text string",
    "bool": "True/False",
    "list": "list",
    "dict": "dictionary (key -> value)",
    "tuple": "tuple",
    "set": "set",
    "bytes": "bytes",
    "None": "None (no value)",
}

def brief(t):
    t = t.strip()
    if t in BRIEF:
        return BRIEF[t]
    if t == "None":
        return "None ('no value' placeholder)"
    if re.fullmatch(r"Literal\[(.*?)\]", t):
        return "Literal[%s] (only these exact values)" % t[len("Literal["):-1]
    return t

def explain_type(t):
    t = t.strip()
    if not t:
        return "(no annotation)"
    if t == "None":
        return "None -> 'no value' (used for optional/placeholder)"
    if t in BRIEF:
        return "%s -> %s" % (t, BRIEF[t])
    m = re.fullmatch(r"Optional\[\s*(.+?)\s*\]", t)
    if m:
        return "Optional[%s] -> either %s or None (older spelling of '%s | None')" % (m.group(1), m.group(1), m.group(1))
    parts = [p.strip() for p in re.split(r"[|]", t)]
    if len(parts) > 1 and all(parts):
        return "union -> this value can be one of: " + ", ".join(brief(p) for p in parts)
    m = re.fullmatch(r"(list|dict|tuple|set|frozenset)\[\s*(.*?)\s*\]", t)
    if m:
        kind, inner = m.group(1), m.group(2).strip()
        if kind == "dict":
            k, _, v = inner.partition(",")
            return "dict -> %s keys mapped to %s values" % (brief(k), brief(v))
        return "%s -> a %s containing %s" % (t, kind, brief(inner))
    m = re.fullmatch(r"Callable\[\[\s*(.*?)\s*\]\s*,\s*(.*?)\s*\]", t)
    if m:
        return "Callable -> a function taking (%s) and returning %s" % (m.group(1).strip() or "nothing", brief(m.group(2)))
    m = re.fullmatch(r"Literal\[(.*?)\]", t)
    if m:
        return "Literal[%s] -> only exactly these value(s) are allowed" % m.group(1)
    return "'%s' -> a type/class name (or a forward reference)" % t

RUNTIME_NOTE = (
    "  IMPORTANT: this is a HINT only. Python does NOT enforce it at runtime --\n"
    "  you could still assign a wrong type and no error would be raised. Only a\n"
    "  static checker (mypy / Pyright / pylance) reads annotations to warn you."
)

def do_reference():
    print("== 1. The three ways type hints appear ==")
    print()
    print("  x: int = 5               # variable annotation: 'x' is declared an int")
    print("  y: float | None = None   # union: 'y' is a float or None, starts as None")
    print("  def f(a: str) -> int:    # parameter 'a: str', return type '-> int'")
    print()
    print("== 2. Common syntax, decoded ==")
    print()
    for line, meaning in [
        ("x: int",            "variable 'x' is annotated as an int"),
        ("x: int = 5",        "same, with a default value of 5"),
        ("x: float | None",   "x can be a float OR None (Python 3.10+)"),
        ("x: Optional[float]", "same as 'float | None' (older spelling)"),
        ("x: list[str]",      "a list whose items are strings"),
        ("x: dict[str, int]", "a dict with str keys and int values"),
        ("x: tuple[int, ...]", "a tuple of ints (the '...' means any length)"),
        ("x: Callable[[int], str]", "a function taking an int and returning a str"),
        ("x: Literal['a','b']", "only the exact values 'a' or 'b' are allowed"),
        ("-> None",           "the function returns nothing (None)"),
    ]:
        print("  %-26s -> %s" % (line, meaning))
    print()
    print("== 3. The rules that confuse everyone ==")
    print()
    print("  1) Hints are OPTIONAL and NOT enforced. Python stays dynamically typed;")
    print("     annotations are metadata that mypy/Pyright read, not the interpreter.")
    print("  2) 'x: int = 5' -- the ': int' is the annotation; it does not convert")
    print("     or check the value 5. It is documentation for tools and humans.")
    print("  3) 'float | None' uses the '|' union operator (Python 3.10+). On older")
    print("     Python you must write 'Optional[float]' from the 'typing' module.")
    print("  4) ALL_CAPS (e.g. DAY_END_HOLD) is only a naming convention for")
    print("     constants -- the interpreter treats it like any other variable.")
    print("  5) '-> None' means the function returns nothing; you can still write a")
    print("     bare 'return' (or omit return entirely).")
    print()
    print(RUNTIME_NOTE)
    print()

def do_decode(line):
    line = line.strip()
    print("Decoded:  %s" % line)
    print()
    if not line:
        print("  (empty -- pass a line like:  DAY_END_HOLD: float | None = None)")
        return
    # function definition
    m = re.match(r"^\s*(?:async\s+)?def\s+(\w+)\s*\((.*?)\)\s*(?:->\s*(.*?))?\s*:\s*$", line)
    if m:
        name, params, ret = m.group(1), m.group(2), m.group(3)
        print("  This is a FUNCTION definition: '%s(...)'." % name)
        if params.strip():
            print("  Parameters (name: type):")
            for p in [x.strip() for x in params.split(",") if x.strip()]:
                if ":" in p:
                    pn, pt = p.split(":", 1)
                    print("    %-16s -> %s" % (pn.strip(), explain_type(pt)))
                else:
                    print("    %-16s -> (no annotation)" % p)
        if ret:
            print("  Return type '-> %s' : %s" % (ret.strip(), explain_type(ret)))
        print()
        print(RUNTIME_NOTE)
        return
    # variable with default:  NAME : TYPE = VALUE
    m = re.match(r"^\s*([A-Za-z_]\w*)\s*:\s*(.+?)\s*=\s*(.+)\s*$", line)
    if m:
        name, ann, val = m.group(1), m.group(2).strip(), m.group(3).strip()
        caps = name == name.upper()
        print("  NAME       : %s%s" % (name, "  (all-caps = naming convention for a constant)" if caps else ""))
        print("  ANNOTATION : %s" % ann)
        print("        -> %s" % explain_type(ann))
        print("  DEFAULT    : %s" % val)
        print()
        print("  Meaning: '%s' is declared as type '%s' and starts as %s." % (name, ann, val))
        print(RUNTIME_NOTE)
        return
    # bare annotation:  NAME : TYPE
    m = re.match(r"^\s*([A-Za-z_]\w*)\s*:\s*(.+)\s*$", line)
    if m:
        name, ann = m.group(1), m.group(2).strip()
        print("  NAME       : %s" % name)
        print("  ANNOTATION : %s" % ann)
        print("        -> %s" % explain_type(ann))
        print()
        print("  Meaning: '%s' is declared as type '%s'." % (name, ann))
        print(RUNTIME_NOTE)
        return
    print("  Could not parse that line. Try a variable annotation or function")
    print("  signature, e.g.:  -d \"x: float | None = None\"  or  -d \"def f(a: int) -> str:\"")

ERROR_TABLE = [
    ("incompatible return value type", "your function returns a value that does not match its '-> TYPE'. Change the return value or fix the annotation."),
    ("not supported for types", "you used an operator (like / + < ==) on two values whose types do not combine that way. Check both operands' real types."),
    ("'nonetype' object is not callable", "you tried to CALL something that is None -- usually a function that returned nothing, or a missing 'return'."),
    ("not callable", "you tried to call something that is not a function. Check the variable actually holds a callable."),
    ("cannot access attribute", "the checker thinks the object has no such attribute. It may be None, the wrong type, or the attribute only exists at runtime."),
    ("has incompatible type", "you passed a value of the wrong type into a function/assignment. Convert it first or loosen the annotation."),
    ("is not defined", "NameError: the name is misspelled, used before assignment, or lives in a different scope."),
    ("possibly none", "the value might be None. Guard it first with:  if x is not None:  before using x."),
    ("possibly unbound", "the variable may be used before it is assigned on every path. Initialize it before the branch."),
    ("unknown type", "the checker cannot resolve the type -- usually a missing import or a typo in the annotation."),
    ("expression is of type", "the expression's actual type differs from what the annotation expects."),
    ("cannot be assigned to", "you are assigning a value whose type the checker does not accept for that variable/parameter."),
]

def do_error(text):
    low = text.lower()
    print("Checker message:  %s" % text.strip())
    print()
    for key, fix in ERROR_TABLE:
        if key in low:
            print("  Match: '%s'" % key)
            print("  Fix  : %s" % fix)
            print()
            print("  Tip  : mypy/Pyright errors are warnings about types, not runtime")
            print("         failures. Your code often still runs; the checker is asking")
            print("         you to make the types line up (or to fix a real bug it caught).")
            return
    print("  No specific rule matched. Try one of:")
    print("    -e \"Incompatible return value type\"")
    print("    -e \"'NoneType' object is not callable\"")
    print("    -e \"Operator ... not supported for types\"")

def do_check(path):
    try:
        src = open(path, "r", encoding="utf-8").read()
    except OSError as e:
        print("  Could not read '%s': %s" % (path, e))
        return
    try:
        import ast
        tree = ast.parse(src)
    except SyntaxError as e:
        print("  Could not parse '%s': %s" % (path, e))
        return
    found = 0
    for node in ast.walk(tree):
        if isinstance(node, ast.AnnAssign):
            tgt = ast.unparse(node.target)
            ann = ast.unparse(node.annotation)
            val = ast.unparse(node.value) if node.value is not None else "(no default)"
            print("  line %d: %s : %s = %s   -> %s" % (node.lineno, tgt, ann, val, explain_type(ann)))
            found += 1
        elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            ret = ast.unparse(node.returns) if node.returns else None
            anns = []
            a = node.args
            allargs = list(a.posonlyargs) + list(a.args) + list(a.kwonlyargs)
            for arg in allargs:
                if arg.annotation is not None:
                    anns.append("%s: %s" % (arg.arg, ast.unparse(arg.annotation)))
            if anns or ret:
                print("  def %s(%s)%s" % (
                    node.name,
                    ", ".join(anns) or "(no annotated params)",
                    " -> %s" % ret if ret else "",
                ))
                found += 1
    if found == 0:
        print("  No type annotations found in '%s'." % path)
        print("  (Python runs fine without them -- they are entirely optional.)")

def main(argv):
    mode = argv[1] if len(argv) > 1 else "ref"
    arg = argv[2] if len(argv) > 2 else ""
    if mode == "decode":
        do_decode(arg)
    elif mode == "error":
        do_error(arg)
    elif mode == "check":
        do_check(arg)
    else:
        do_reference()

if __name__ == "__main__":
    main(sys.argv)
PYEOF
)

"$PY" -c "$DOCTOR" "$MODE" "$ARG"

printf '\n%s\n' "== End =="
