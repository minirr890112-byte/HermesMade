#!/bin/sh
# hermes-hint-traceback-doctor-20261129.sh — decode a Python traceback into plain English
# Usage: ./hermes-hint-traceback-doctor-20261129.sh script.py   |   ./hermes-hint-traceback-doctor-20261129.sh -e "NameError: name 'x' is not defined"
# Safe for beginners • POSIX-compliant • Idempotent • Read-only (never edits your code)

set -u

# ---- usage banner ----
if [ "$#" -lt 1 ]; then
  echo "Usage:"
  echo "  $0 script.py          # run a script and explain whatever error it raises"
  echo "  $0 -e 'error text'    # explain a pasted error (e.g. the last line of a traceback)"
  echo "  $0 -l                 # list all errors this doctor can explain"
  exit 1
fi

# ---- prerequisite check ----
if ! command -v python3 >/dev/null 2>&1; then
  echo "✗ python3 is not installed or not on your PATH."
  echo "  Install it first: https://www.python.org/downloads/"
  exit 1
fi

DOCTOR=$(cat <<'PYEOF'
import sys, re, os, subprocess

# ---------------------------------------------------------------------------
# Plain-English explanations for the errors that beginners hit most often.
# Keyed by the exception TYPE (last line of a traceback), not the whole text.
# ---------------------------------------------------------------------------
EXPLAIN = {
    "NameError": (
        "You used a name (variable/function) before it was ever defined.\n"
        "  Fix: check for typos, make sure the variable is created before you use it,\n"
        "       and confirm the name is spelled the same way everywhere."
    ),
    "SyntaxError": (
        "Python could not parse your code — it is a grammar error, not a runtime bug.\n"
        "  Fix: look at the line number shown. Common causes: missing ':' after def/if/for,\n"
        "       mismatched ( ) [ ] { }, or a stray quote/apostrophe."
    ),
    "IndentationError": (
        "Your indentation (leading spaces) is inconsistent or unexpected.\n"
        "  Fix: use exactly 4 spaces per level, never mix tabs and spaces,\n"
        "       and make sure every block is indented the same amount."
    ),
    "ModuleNotFoundError": (
        "Python can't find a module you imported.\n"
        "  Fix: third-party module? -> pip install it (python3 -m pip install <name>).\n"
        "       your own file?   -> the file must be in the same folder you run from,\n"
        "                          or its folder must be on sys.path."
    ),
    "ImportError": (
        "An import failed — either the module isn't installed, or a name inside it\n"
        "doesn't exist (e.g. 'from math import squrt' when it's really 'sqrt').\n"
        "  Fix: check the spelling of the imported name, or install the missing package."
    ),
    "TypeError": (
        "You used a value of the wrong type for an operation.\n"
        "  Fix: read the message — it usually says exactly what's wrong,\n"
        "       e.g. can't add str + int -> convert with int() / str()."
    ),
    "ValueError": (
        "A value has the right type but an invalid value (e.g. int('abc')).\n"
        "  Fix: check the data you are passing in, and validate it before using it."
    ),
    "IndexError": (
        "You asked for an index that doesn't exist in a list/string.\n"
        "  Fix: remember lists are 0-based; index -1 is the LAST item.\n"
        "       Check the length with len() before indexing."
    ),
    "KeyError": (
        "You looked up a key that isn't in a dict.\n"
        "  Fix: check the spelling of the key, or use d.get('key') to avoid the crash."
    ),
    "AttributeError": (
        "You called a method/attribute that the object doesn't have.\n"
        "  Fix: check the object's type (type(x)) and the correct method name; typos are the #1 cause."
    ),
    "ZeroDivisionError": (
        "You divided by zero.\n"
        "  Fix: guard the divisor: if b != 0: result = a / b"
    ),
    "FileNotFoundError": (
        "The file path you gave doesn't exist.\n"
        "  Fix: check the spelling, the folder, and that you're running from the directory you think you are.\n"
        "       Tip: use an absolute path or print(os.getcwd()) to see where Python is looking."
    ),
    "EOFError": (
        "Python hit the end of the input/file before it expected to.\n"
        "  Fix: if using input(), you may be running where stdin is closed (e.g. an IDE).\n"
        "       If writing a list/dict/brackets, check you closed every ( [ {."
    ),
    "RecursionError": (
        "A function calls itself with no way to stop.\n"
        "  Fix: make sure your recursive function has a base case that returns."
    ),
    "PermissionError": (
        "Your script tried to read/write a file or dir it isn't allowed to.\n"
        "  Fix: check the path (is it a directory?), close the file if it's open, and don't use sudo."
    ),
    "KeyboardInterrupt": (
        "You pressed Ctrl+C to stop the program — that's normal, not a bug."
    ),
}

def last_error_line(traceback_text):
    lines = [l.rstrip() for l in traceback_text.splitlines() if l.strip()]
    for l in reversed(lines):
        l = l.strip()
        if l and not l.startswith(("File ", "Traceback", ">>>", "...", "^")):
            return l
    return ""

def user_file_line(traceback_text):
    # the last 'File "..." , line N, in ...' that points at the user's own code
    pat = re.compile(r'File "([^"]+)", line (\d+)')
    matches = pat.findall(traceback_text)
    if not matches:
        return None
    path, lineno = matches[-1]
    return path, lineno

def explain(error_type, message):
    if error_type in EXPLAIN:
        return EXPLAIN[error_type]
    return ("This error type isn't in the doctor's handbook yet, but the message is the clue:\n"
            "  " + message + "\n"
            "  Fix: search the exact message online, or paste it into an LLM/forum.")

def diagnose(text):
    err = last_error_line(text)
    loc = user_file_line(text)
    if not err:
        print("No traceback detected. The script may have run without raising an error.")
        return 0
    # "TypeError: msg"
    if ":" in err:
        err_type, _, msg = err.partition(":")
    else:
        err_type, msg = err, ""
    print("=" * 68)
    print("TRACEBACK DOCTOR")
    print("=" * 68)
    print("Error : " + err_type.strip())
    if msg.strip():
        print("Detail: " + msg.strip())
    if loc:
        print("Where : " + loc[0] + "  (line " + loc[1] + ")")
    print("-" * 68)
    print(explain(err_type.strip(), msg.strip()))
    print("-" * 68)
    print("Golden rule: the LAST line of a traceback is the actual error.")
    print("Read it from the bottom up — the top lines are just the call path.")
    return 0

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "-l":
        for k in sorted(EXPLAIN):
            print("  " + k)
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "-e":
        diagnose(" ".join(sys.argv[2:]))
        sys.exit(0)
    if len(sys.argv) > 1:
        script = sys.argv[1]
        if not os.path.exists(script):
            print("✗ file not found: " + script)
            sys.exit(1)
        # run the script and capture everything
        r = subprocess.run([sys.executable, script], capture_output=True, text=True)
        if r.returncode == 0:
            print("✓ " + script + " ran with no errors.")
            if r.stdout.strip():
                print("---- output ----")
                print(r.stdout)
        else:
            # show stdout if any, then diagnose stderr
            if r.stdout.strip():
                print("---- program output before the error ----")
                print(r.stdout)
            diagnose(r.stderr)
        sys.exit(r.returncode)
    diagnose(sys.stdin.read())
PYEOF
)

# ---- dispatch ----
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
