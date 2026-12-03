#!/bin/sh
# hermes-hint-pandas-merge-keyerror-20261204.sh — diagnose "KeyError" when merging/joining pandas DataFrames
# Usage:
#   ./hermes-hint-pandas-merge-keyerror-20261204.sh left.csv right.csv
#   ./hermes-hint-pandas-merge-keyerror-20261204.sh left.csv right.csv customer_id customerId
# Safe for beginners • POSIX-compliant • Read-only (never modifies your files)
#
# Root cause (r/learnpython, Dec 2026): "Pandas scripts I copied together for weekly
# reports keep breaking — one export renamed a column and the merge threw a KeyError."
# pd.merge() raises KeyError when the column name passed to on=/left_on=/right_on=
# does not exist (or is spelled/cased differently) in one of the two DataFrames.
# This script compares the two CSVs' columns and pinpoints the mismatch BEFORE you
# re-run the merge.

set -u

LEFT="${1:-}"
RIGHT="${2:-}"
LEFT_KEY="${3:-}"
RIGHT_KEY="${4:-}"

if [ -z "$LEFT" ] || [ -z "$RIGHT" ]; then
  echo "==> pandas merge KeyError diagnostic"
  echo "    Usage: $0 left.csv right.csv [left_key] [right_key]"
  echo "    Lists each file's columns and flags why pd.merge() raised KeyError"
  echo "    (renamed column, whitespace, case mismatch, dtype surprise)."
  exit 1
fi
if [ ! -f "$LEFT" ];  then echo "✗ Left file not found: $LEFT";  exit 1; fi
if [ ! -f "$RIGHT" ]; then echo "✗ Right file not found: $RIGHT"; exit 1; fi

# Locate a working Python interpreter (macOS may need bare `python`, Windows `py`)
PY=""
for c in python3 python py; do
  if command -v "$c" >/dev/null 2>&1; then PY="$c"; break; fi
done
if [ -z "$PY" ]; then
  echo "✗ No Python 3 found. Install it first: https://python.org"
  exit 1
fi

"$PY" -c "import pandas" 2>/dev/null || {
  echo "✗ pandas is not installed."
  echo "  Fix: $PY -m pip install pandas"
  exit 1
}

"$PY" - "$LEFT" "$RIGHT" "$LEFT_KEY" "$RIGHT_KEY" <<'PY'
import sys, difflib
import pandas as pd

left_p  = sys.argv[1]
right_p = sys.argv[2]
left_key  = sys.argv[3] or None
right_key = sys.argv[4] or None

def show(name, df):
    print(f"\n{name}: {df.shape[0]} rows x {df.shape[1]} cols")
    for i, c in enumerate(df.columns):
        print(f"   [{i}] {c!r}  (dtype {df[c].dtype})")

ldf = pd.read_csv(left_p)
rdf = pd.read_csv(right_p)

print("=" * 60)
print("PANDAS MERGE KeyError DIAGNOSTIC")
print("=" * 60)
show(f"LEFT  ({left_p})", ldf)
show(f"RIGHT ({right_p})", rdf)

L, R = set(ldf.columns), set(rdf.columns)
common     = sorted(L & R)
left_only  = sorted(L - R)
right_only = sorted(R - L)

print("\n" + "=" * 60)
print("COLUMN MISMATCH (the usual KeyError culprit)")
print("=" * 60)
print(f"  Common columns : {len(common)}")
print(f"  Only in LEFT   : {left_only}")
print(f"  Only in RIGHT  : {right_only}")

if left_only or right_only:
    print("\n  -> Possible renamed columns (close-but-not-equal names):")
    found = False
    for a in left_only:
        for b in right_only:
            ratio = difflib.SequenceMatcher(None, a.lower(), b.lower()).ratio()
            if ratio >= 0.6:
                print(f"     {a!r} (left)  ~  {b!r} (right)  [{ratio:.0%} similar]")
                found = True
    if not found:
        print("     (none obviously similar)")

if left_key and right_key:
    print("\n" + "=" * 60)
    print("KEY CHECK")
    print("=" * 60)
    for lbl, key, cols in (("left_on",  left_key,  ldf.columns),
                           ("right_on", right_key, rdf.columns)):
        if key in cols:
            print(f"  ok  {lbl}={key!r} exists")
        else:
            print(f"  !!  {lbl}={key!r} NOT FOUND in {'left' if lbl == 'left_on' else 'right'} file")
            guess = difflib.get_close_matches(key, list(cols), n=3, cutoff=0.6)
            if guess:
                print(f"      Did you mean: {guess}")

print("\n" + "=" * 60)
print("HOW TO FIX")
print("=" * 60)
print("""  pd.merge(left, right, left_on='<left col>', right_on='<right col>', how='inner')

  - If a column was renamed, pass the OLD name to left_on= and the NEW name to right_on=.
  - Watch for invisible differences: 'CustomerID' vs 'CustomerId' vs 'Customer ID'.
  - Strip stray whitespace from headers:  df.columns = df.columns.str.strip()
  - If the merge should share one key, that key must exist in BOTH files (see mismatch above).""")
PY

echo ""
echo "Done. Re-run your merge with the correct left_on=/right_on= names shown above."
