#!/bin/sh
# =============================================================================
#  hermes-hint-string-methods-regex-20261220.sh
#
#  A read-only "doctor" hint for a recurring r/learnpython pain:
#  using regular expressions (re) to do what Python's built-in string methods
#  already do.
#
#  Source (r/learnpython, Dec 2026): a beginner rewrote str.strip() as a regex
#  and hit a chain of classic bugs --
#    1. AttributeError: 'NoneType' object has no attribute 'group'
#    2. raw-string double-backslash confusion  (r'\\s' != r'\s')
#    3. unescaped special chars breaking character classes  ([, ], -, ^)
#    4. greedy .* matching more than expected
#
#  SAFE / READ-ONLY : installs nothing, edits nothing, needs no sudo.
#  IDEMPOTENT       : prints only; no files, no state.
#
#  Usage:
#    $0                  -> print the reference (built-ins vs regex + gotchas)
#    $0 -d "ERR TEXT"    -> diagnose a pasted error message
#    $0 -c "CODE SNIPPET"-> flag regex reinventions in a snippet
#    $0 -h               -> this help
# =============================================================================

set -u

SELF="$0"

print_help() {
    printf '%s\n' \
        "Usage:" \
        "  $SELF                  reference table (built-ins vs regex + gotchas)" \
        "  $SELF -d \"ERR TEXT\"    diagnose a pasted error message" \
        "  $SELF -c \"CODE SNIPPET\" flag regex reinventions in a snippet" \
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
    for c in python3 python py; do
        if command -v "$c" >/dev/null 2>&1; then
            printf '%s' "$c"
            return 0
        fi
    done
    printf '%s' 'python3'
    return 1
}

health_check() {
    PY="$(python_discover)"
    printf '\n'
    printf '%s\n' "== Health check =="
    printf '%-24s %s\n' "Platform detected:" "$(platform_detect)"
    printf '%-24s %s\n' "Shell:" "${SHELL:-sh}"
    printf '%-24s %s\n' "Python found:" "$PY"
    if command -v "$PY" >/dev/null 2>&1; then
        "$PY" - <<'PYEOF' 2>/dev/null
import sys
try:
    import re
    print("  re module         : OK (imports cleanly)")
except Exception as e:
    print("  re module         : FAILED:", e)
print("  Python version    :", sys.version.split()[0])
PYEOF
    else
        printf '%s\n' "  (Python not found on PATH - reference mode still works)"
    fi
    printf '%s\n' "== End health check =="
}

print_reference() {
    printf '\n%s\n' "== 1. Instead of regex, use the built-in string method =="
    printf '%s\n' \
        "" \
        "  You wrote (regex)                         Use instead" \
        "  ----------------------------------------  ------------------------------------" \
        "  re.sub(r'^\\s+|\\s+$', '', s)             s.strip()" \
        "  re.sub(r'^[xy]+|[xy]+$', '', s)          s.strip('xy')" \
        "  re.match(r'^prefix', s)                   s.startswith('prefix')" \
        "  re.search(r'suffix$', s)                  s.endswith('suffix')" \
        "  re.sub(r'foo', 'bar', s)                 s.replace('foo', 'bar')" \
        "  re.split(r',\\s*', s)                     s.split(', ')   (or s.split(','))" \
        "  re.findall(r'\\w+', s)                    s.split()" \
        "  re.sub(r'\\s+', ' ', s)                   ' '.join(s.split())" \
        "  re.search(r'\\bword\\b', s)               word in s.split()" \
        ""
    printf '%s\n' "== 2. Top regex gotchas and their fixes =="
    printf '%s\n' \
        "" \
        "  1) AttributeError: 'NoneType' object has no attribute 'group'" \
        "     re.search()/match() returned None because there was NO match." \
        "     Fix:  m = re.search(p, s)" \
        "           if m: print(m.group(1))   # guard before .group()" \
        "" \
        "  2) Raw-string double backslash" \
        "     r'\\\\s' is a literal backslash followed by 's', NOT whitespace." \
        "     Fix: write r'\\s' (single backslash inside a raw string)." \
        "" \
        "  3) Special chars breaking a character class" \
        "     Building rf'[{chars}]...' from user input breaks on ] - ^ \\ ." \
        "     Fix: use re.escape(chars) before inserting into the pattern." \
        "" \
        "  4) Greedy matching" \
        "     .* matches as much as possible and can swallow your target." \
        "     Fix: use non-greedy .*? or match a more specific pattern." \
        "" \
        "  5) Escapes eaten outside raw strings" \
        "     '\\s' in a normal string is just 's' (the backslash is consumed)." \
        "     Fix: always use raw strings r'...' for regular expressions." \
        "" \
        "  6) . does not match a newline" \
        "     Fix: pass re.DOTALL (or re.S) if you need . to span lines." \
        ""
}

diagnose() {
    ERR="$1"
    printf '\n%s\n' "== Diagnosing =="
    case "$ERR" in
        *"NoneType"*"group"*|*"NoneType' object has no attribute"*)
            printf '%s\n' \
                "MATCH: gotcha #1 - re.search()/match() returned None (no match)." \
                "Fix: check the result before calling .group():" \
                "    m = re.search(pattern, text)" \
                "    if m:" \
                "        print(m.group(1))" \
                "  (If you were trying to strip characters, use s.strip(chars) instead.)"
            ;;
        *"bad character range"*|*"unterminated character set"*|*"missing )"*|*"unbalanced parenthesis"*)
            printf '%s\n' \
                "MATCH: regex syntax error, often from unescaped special chars." \
                "Fix: escape user input with re.escape() before it enters a class," \
                "     and build the pattern with a raw string r'...'."
            ;;
        *"nothing to repeat"*|*"multiple repeat"*)
            printf '%s\n' \
                "MATCH: a quantifier (* + ? {m,n}) has nothing to apply to." \
                "Fix: check for a stray or doubled quantifier at the start of a group."
            ;;
        *"group"*)
            printf '%s\n' \
                "MATCH: a .group()/.groups() call failed. Verify the match is not None," \
                "     and that the group number you requested actually exists in the pattern."
            ;;
        *)
            printf '%s\n' \
                "No exact signature matched. Paste the FULL last line of the traceback" \
                "  (the 'SomeError: message' part) for a precise fix, or run:" \
                "    python3 -c 'import re'   # confirm re imports cleanly" \
                ""
            ;;
    esac
    printf '%s\n' "== End diagnose =="
}

check_snippet() {
    SNIP="$1"
    printf '\n%s\n' "== Checking snippet for regex reinventions =="
    if printf '%s' "$SNIP" | grep -q 're\.'; then
        if printf '%s' "$SNIP" | grep -q 'strip'; then
            printf '%s\n' "  NOTE: you are using re.* near 'strip'. Built-in s.strip(chars)" \
                          "        already strips characters from both ends."
        fi
        if printf '%s' "$SNIP" | grep -q 'startswith\|endswith\|\.replace\|\.split'; then
            printf '%s\n' "  NOTE: built-in string methods (.startswith/.endswith/.replace/.split)" \
                          "        may be simpler and clearer than an equivalent regex."
        fi
        if printf '%s' "$SNIP" | grep -q '\.group('; then
            printf '%s\n' "  WATCH: you call .group() - guard it: m = re.search(...); if m: m.group(1)"
        fi
        printf '%s\n' "  (run '$SELF' with no args for the full built-in vs regex reference)"
    else
        printf '%s\n' "  No re.* usage detected in snippet. Good - no regex reinvention here."
    fi
    printf '%s\n' "== End check =="
}

case "${1:-}" in
    -h|--help|help)
        print_help
        ;;
    -d|--diagnose)
        if [ -z "${2:-}" ]; then
            printf '%s\n' "Error: -d needs an error message. Example:" \
                          "  $SELF -d \"AttributeError: 'NoneType' object has no attribute 'group'\""
            exit 1
        fi
        health_check
        diagnose "$2"
        ;;
    -c|--check)
        if [ -z "${2:-}" ]; then
            printf '%s\n' "Error: -c needs a code snippet (quote it). Example:" \
                          "  $SELF -c \"m = re.sub(r'x', '', s)\""
            exit 1
        fi
        health_check
        check_snippet "$2"
        ;;
    "")
        health_check
        print_reference
        ;;
    *)
        printf '%s\n' "Unknown option: $1"
        print_help
        exit 1
        ;;
esac

printf '\n%s\n' "Quick summary: prefer built-in string methods over regex for simple tasks;"
printf '%s\n' "  - strip chars  -> s.strip(chars)"
printf '%s\n' "  - check prefix -> s.startswith(x)   | suffix -> s.endswith(x)"
printf '%s\n' "  - replace text -> s.replace(a, b)   | split -> s.split(sep)"
printf '%s\n' "  - if you DO use regex: raw strings r'...', guard .group(), re.escape() user input."
exit 0
