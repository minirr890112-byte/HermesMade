#!/bin/sh
# hermes-hint-code-sanity-linter.sh — catch syntax errors & likely typos in your Python BEFORE you run it
# Usage: ./hermes-hint-code-sanity-linter.sh your_script.py [more.py ...]
# Safe for beginners • POSIX-compliant • Idempotent • Python stdlib only (no pip install)
set -u

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <your_script.py> [more .py files...]"
  echo "Example: $0 my_script.py"
  exit 1
fi

# Probe for a WORKING python3 (macOS /usr/bin/python3 is sometimes a broken stub)
PY=""
for c in python3 python3.12 python3.11 python3.13 python3.14 python; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
[ -z "$PY" ] && { echo "✗ No working Python 3 found on PATH."; exit 1; }

echo "==> Beginner code sanity linter — checks syntax + likely typos before you run"
echo ""

"$PY" - "$@" <<'PYEOF'
import sys, os, ast, difflib, builtins

# Curated list of real attribute/method names beginners commonly typo.
KNOWN = {
    # turtle
    "forward","backward","left","right","goto","setpos","setposition","penup","pendown",
    "pensize","pencolor","fillcolor","begin_fill","end_fill","circle","dot","stamp","speed",
    "shape","color","setx","sety","xcor","ycor","heading","setheading","home","clear","reset",
    "write","up","down","width","shapesize","turtlesize","listen","onkey","onkeypress",
    "onscreenclick","exitonclick","mainloop","done","update","tracer","bgcolor","title","setup",
    "screensize","numinput","textinput","addshape","register_shape","bye","direction",
    "hideturtle","showturtle","isdown","isvisible","clone","st","pd","pu","ht","rt","lt","fd","bk",
    # tkinter
    "config","configure","pack","grid","place","get","set","insert","delete","bind","after",
    "destroy","withdraw","deiconify","update_idletasks","geometry","resizable","iconbitmap",
    "wm_state","add_command","add_cascade","add_separator","cget","invoke","winfo","focus",
    "focus_set","grab_set","tag_configure","tag_bind","itemconfigure","coords","bbox","move",
    "scale","find","index","selection",
    # str / list / dict / set
    "append","extend","remove","pop","sort","reverse","count","clear","copy","items","keys",
    "values","get","update","setdefault","popitem","upper","lower","strip","lstrip","rstrip",
    "split","rsplit","join","replace","find","rfind","index","startswith","endswith","isdigit",
    "isalpha","isalnum","isspace","islower","isupper","format","encode","decode","zfill",
    "ljust","rjust","center","partition","rpartition","title","capitalize","swapcase","add",
    "discard","union","intersection","difference","issubset","issuperset",
    # file I/O
    "read","readline","readlines","write","writelines","seek","tell","flush","fileno",
    "readable","writable","truncate",
    # requests
    "json","text","status_code","content","headers","raise_for_status","url","params",
    # pandas
    "read_csv","read_excel","read_json","read_html","to_csv","to_excel","to_json","head","tail",
    "describe","groupby","merge","concat","dropna","fillna","drop","rename","astype","apply",
    "value_counts","sort_values","iloc","loc","at","iat","shape","columns","dtypes","isna",
    "notna","unique","nunique","pivot","melt","set_index","reset_index",
    # numpy
    "array","arange","linspace","zeros","ones","empty","full","eye","reshape","transpose",
    "dot","sum","mean","max","min","argmax","argmin","std","var","astype","dtype","size","ndim",
    "flatten","ravel","concatenate","stack","vstack","hstack","where",
    # general
    "start","run","close","open","save","load","execute","commit","cursor","fetchall",
    "fetchone","fetchmany","connect","sleep","time","now","strftime","strptime","datetime",
    "date","timedelta","randint","randrange","random","choice","shuffle","uniform","sample",
    "sqrt","pow","floor","ceil","abs","round","len","min","max","sum","sorted","reversed",
    "enumerate","zip","map","filter","format","print","input","int","float","str","bool",
    "list","dict","set","tuple","type","isinstance","hasattr","getattr","setattr","dir","vars",
    "help","exit","quit",
}
BUILTINS = set(dir(builtins))

def osa_distance(a, b):
    # Optimal String Alignment (Damerau-Levenshtein): adjacent transposition = 1 edit
    if len(a) < len(b):
        a, b = b, a
    m, n = len(a), len(b)
    d = [[0] * (n + 1) for _ in range(m + 1)]
    for i in range(m + 1):
        d[i][0] = i
    for j in range(n + 1):
        d[0][j] = j
    for i in range(1, m + 1):
        for j in range(1, n + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
            if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
                d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1)
    return d[m][n]

def fuzzy_closest(name, pool):
    if name in pool:
        return None
    if len(name) < 4:
        return None
    maxd = 1 if len(name) <= 5 else 2  # short words: 1 edit; longer: 2 edits
    best, bestd = None, maxd + 1
    for cand in pool:
        if abs(len(cand) - len(name)) > maxd:
            continue
        d = osa_distance(name, cand)
        if d < bestd:
            best, bestd = cand, d
    return best

def collect(tree):
    defined = set()        # any bare name known (assigned / def / import)
    stored_names = set()   # bare names ASSIGNED (store/del)
    loaded_names = []      # (name, lineno) bare reads
    stored_attrs = set()   # attribute names ASSIGNED (e.g. head.direction = ...)
    loaded_attrs = []      # (attr, lineno) attribute reads
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            defined.add(node.name); stored_names.add(node.name)
        elif isinstance(node, ast.Name):
            if isinstance(node.ctx, (ast.Store, ast.Del)):
                defined.add(node.id); stored_names.add(node.id)
            else:
                loaded_names.append((node.id, node.lineno))
        elif isinstance(node, ast.arg):
            defined.add(node.arg); stored_names.add(node.arg)
        elif isinstance(node, ast.Import):
            for a in node.names:
                n = (a.asname or a.name).split(".")[0]
                defined.add(n); stored_names.add(n)
        elif isinstance(node, ast.ImportFrom):
            for a in node.names:
                if a.name != "*":
                    n = a.asname or a.name
                    defined.add(n); stored_names.add(n)
        elif isinstance(node, (ast.Global, ast.Nonlocal)):
            defined.update(node.names)
        elif isinstance(node, ast.Attribute):
            if isinstance(node.ctx, (ast.Store, ast.Del)):
                stored_attrs.add(node.attr)
            else:
                loaded_attrs.append((node.attr, node.lineno))
    return defined, stored_names, loaded_names, stored_attrs, loaded_attrs

def lint_file(path):
    issues = 0
    try:
        src = open(path, encoding="utf-8", errors="replace").read()
    except OSError as e:
        print(f"✗ {path}: could not read ({e})")
        return 1
    try:
        tree = ast.parse(src, filename=path)
    except SyntaxError as e:
        print(f"✗ {path}:{e.lineno}: SYNTAX ERROR — {e.msg}")
        if e.text:
            print(f"      {e.text.rstrip()}")
            if e.offset:
                print(f"      {' ' * (e.offset - 1)}^ here")
        return 1
    defined, stored_names, loaded_names, stored_attrs, loaded_attrs = collect(tree)
    read_names = {n for n, _ in loaded_names}
    read_attrs = {a for a, _ in loaded_attrs}
    attr_pool = KNOWN | stored_attrs

    suggested_attrs = set()
    suggested_names = set()

    # 2a) READ attribute typo (obj.mispelled -> unknown)
    for attr, lineno in loaded_attrs:
        if attr in KNOWN or attr in stored_attrs:
            continue
        guess = fuzzy_closest(attr, attr_pool)
        if guess:
            print(f"⚠  {path}:{lineno}: '.{attr}' looks like a typo — did you mean '.{guess}'?")
            issues += 1
            suggested_attrs.add(guess)

    # 3a) READ bare-name typo (name used but never defined)
    for name, lineno in loaded_names:
        if name in defined or name in BUILTINS:
            continue
        guess = fuzzy_closest(name, defined)
        if guess:
            print(f"⚠  {path}:{lineno}: name '{name}' is never defined — did you mean '{guess}'?")
            issues += 1
            suggested_names.add(guess)

    # 2b) WRITE attribute typo (obj.mispelled = x, but you READ obj.correct)
    for attr in sorted(stored_attrs):
        if attr in read_attrs or attr in KNOWN or attr in suggested_attrs:
            continue
        guess = fuzzy_closest(attr, read_attrs)
        if guess:
            print(f"⚠  {path}: you assign '.{attr}' but never read it — did you mean '.{guess}'?")
            issues += 1

    # 3b) WRITE bare-name typo (assigned but never read)
    for name in sorted(stored_names):
        if name in read_names or name in BUILTINS or name in suggested_names:
            continue
        guess = fuzzy_closest(name, read_names)
        if guess:
            print(f"⚠  {path}: you assign '{name}' but never use it — did you mean '{guess}'?")
            issues += 1

    if issues == 0:
        print(f"✓ {path}: no syntax errors or likely typos found.")
    return 0 if issues == 0 else 1

def main(files):
    missing = [f for f in files if not os.path.isfile(f)]
    for f in missing:
        print(f"✗ {f}: file not found (skipped)")
    targets = [f for f in files if os.path.isfile(f)]
    if not targets:
        return 1
    total = 0
    for f in targets:
        total += lint_file(f)
    print("")
    if total:
        print("Fix the lines above, then run your script again.")
    return 1 if total else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PYEOF
