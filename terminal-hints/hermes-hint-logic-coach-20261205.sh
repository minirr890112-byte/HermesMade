#!/bin/sh
# hermes-hint-logic-coach-20261205.sh — turn "I can't code this" into a step-by-step plan (S.P.A.D.E. method)
# Usage: ./hermes-hint-logic-coach-20261205.sh [-p "problem text" | -p "$(pbpaste)"] | [--practice] | [--method]
# Safe for beginners • POSIX-compliant • Idempotent • No sudo, no side effects

PROBLEM=""
MODE="coach"

# ---- argument parsing (POSIX sh) ----
while [ $# -gt 0 ]; do
  case "$1" in
    -p|--problem)
      PROBLEM="${2:-}"; shift 2 ;;
    --practice)
      MODE="practice"; shift ;;
    --method|--card)
      MODE="method"; shift ;;
    -h|--help)
      MODE="help"; shift ;;
    *)
      echo "Unknown option: $1 (see --help)"; exit 1 ;;
  esac
done

banner() {
  printf '%s\n' "=============================================================="
  printf '%s\n' "  LOGIC COACH — from 'I'm stuck' to a working first version"
  printf '%s\n' "=============================================================="
  printf '%s\n' ""
}

print_method() {
  cat <<'EOF'
S.P.A.D.E. — the 5-step method to turn ANY problem into code
------------------------------------------------------------
  S  STATE   Restate the problem in your own words. What goes IN,
             and what must come OUT? (Inputs -> Outputs)
  P  PLAN    Write pseudocode: tiny numbered steps in plain English.
             Do NOT write code yet. If you can't plan it, you don't
             understand it yet.
  A  ACT     Code only the FIRST step. Run it. Does it print what
             you expect? If not, stop and fix that one step first.
  D  DEBUG   One error at a time. Read the LAST line of the traceback
             first — that's usually the real cause.
  E  EXAMINE Test edge cases: empty input, wrong type, duplicates,
             very large / very small values, unexpected characters.

The #1 mistake: writing all the code at once, then debugging a
50-line mess. Instead: code 3 lines, run, code 3 lines, run.
EOF
  echo ""
}

worksheet() {
  if [ -n "$PROBLEM" ]; then
    printf '  PROBLEM: %s\n\n' "$PROBLEM"
  else
    printf '  (No problem given — run with  -p "your problem here" )\n\n'
  fi
  cat <<'EOF'
FILL THIS OUT — it takes 3 minutes and unblocks you:
------------------------------------------------------------
  S — STATE (in your own words):
      Input(s)  : ______________________________________
      Output(s) : ______________________________________

  P — PLAN (pseudocode, one tiny step per line):
      1. _______________________________________________
      2. _______________________________________________
      3. _______________________________________________
      4. _______________________________________________

  A — ACT: which single line/step will you write FIRST?
      _______________________________________________

  E — EXAMINE (edge cases to test after it runs):
      [ ] empty input        [ ] wrong type
      [ ] duplicates         [ ] very large input
      [ ] unexpected chars   [ ] negative / zero
------------------------------------------------------------
EOF
  echo ""
}

starter_template() {
  if command -v python3 >/dev/null 2>&1; then
    cat <<'EOF'
STARTER TEMPLATE — copy this, fill in the blanks, run it:
------------------------------------------------------------
def solve(???):
    """State your goal here."""
    # Step 1: (your first tiny step)
    result = None
    return result

# --- quick test ---
print(solve("example"))   # expect: <what should print?>
------------------------------------------------------------
Run it with:  python3 your_file.py
If the output is wrong, fix ONLY the step you just wrote.
EOF
  else
    echo "(python3 not found — open your editor and follow the plan above)"
  fi
  echo ""
}

practice_problem() {
  seed=$(date +%s)
  n=$(awk -v s="$seed" 'BEGIN{srand(s); printf "%d", int(rand()*10)+1}')
  echo "PRACTICE PROBLEM #$n (hint ladder: try to solve, reveal a hint only if stuck)"
  echo "----------------------------------------------------------------------------"
  case "$n" in
    1)
      echo "Write a function that returns a string reversed."
      echo "  HINT 1: strings can be sliced. Look up string slicing syntax."
      echo "  HINT 2: s[::-1] gives the reverse. Can you explain why?"
      echo "  HINT 3: also try a loop: build a new string one character at a time."
      ;;
    2)
      echo "Write a function that counts the vowels in a string."
      echo "  HINT 1: define the set of vowels first (aeiou)."
      echo "  HINT 2: loop over each character and test membership."
      echo "  HINT 3: remember case — lowercase the input before checking."
      ;;
    3)
      echo "Write a function that returns the largest number in a list (without max())."
      echo "  HINT 1: keep a variable to track the biggest-so-far."
      echo "  HINT 2: initialize it to the first element, then loop over the rest."
      echo "  HINT 3: think about what happens if the list is empty."
      ;;
    4)
      echo "Write the classic FizzBuzz: 1..100, 'Fizz' for multiples of 3, 'Buzz' for 5, 'FizzBuzz' for both."
      echo "  HINT 1: check the 'both' case FIRST (divisible by 15)."
      echo "  HINT 2: the modulo operator % tells you if a number divides evenly."
      echo "  HINT 3: order of if/elif matters — most specific condition first."
      ;;
    5)
      echo "Write a function that checks if a string is a palindrome."
      echo "  HINT 1: compare the string to its reverse."
      echo "  HINT 2: remember to normalize case and ignore spaces first."
      echo "  HINT 3: a two-pointer approach avoids building a second string."
      ;;
    6)
      echo "Write a function that sums all even numbers from 0 up to N (inclusive)."
      echo "  HINT 1: range() has a 'step' parameter."
      echo "  HINT 2: range(0, n+1, 2) yields only even numbers."
      echo "  HINT 3: or use a generator expression: sum(x for x in range(n+1) if x % 2 == 0)."
      ;;
    7)
      echo "Write a function that computes the factorial of n."
      echo "  HINT 1: factorial(0) is 1 (base case)."
      echo "  HINT 2: factorial(n) = n * factorial(n-1)."
      echo "  HINT 3: an iterative version uses a running product in a loop."
      ;;
    8)
      echo "Write a function that returns the second-largest number in a list."
      echo "  HINT 1: first, solve 'largest number' (problem #3)."
      echo "  HINT 2: track TWO variables: largest and second-largest."
      echo "  HINT 3: update second-largest only when you beat it but not the max."
      ;;
    9)
      echo "Write a function that counts how many times each word appears in a sentence."
      echo "  HINT 1: .split() turns a string into a list of words."
      echo "  HINT 2: a dictionary maps word -> count."
      echo "  HINT 3: use dict.get(word, 0) to handle words you haven't seen yet."
      ;;
    10)
      echo "Write a function that checks if a number is prime."
      echo "  HINT 1: handle n < 2 first (not prime)."
      echo "  HINT 2: you only need to test divisors up to sqrt(n)."
      echo "  HINT 3: if any divisor divides evenly, return False immediately."
      ;;
  esac
  echo ""
}

usage() {
  cat <<'EOF'
USAGE
  ./hermes-hint-logic-coach-20261205.sh -p "write a function that ..."
      Guided worksheet + starter template for YOUR problem.

  ./hermes-hint-logic-coach-20261205.sh --practice
      Random beginner problem with a 3-level hint ladder.

  ./hermes-hint-logic-coach-20261205.sh --method
      The S.P.A.D.E. method quick-reference card.
EOF
  echo ""
}

# ---- main ----
case "$MODE" in
  help)
    usage ;;
  practice)
    banner
    practice_problem
    echo "When done, run with --method to see the full S.P.A.D.E. method."
    echo "" ;;
  method)
    banner
    print_method ;;
  coach)
    banner
    worksheet
    print_method
    starter_template
    echo "REMEMBER: code 3 lines, run, code 3 lines, run. You've got this."
    echo "" ;;
esac

exit 0
