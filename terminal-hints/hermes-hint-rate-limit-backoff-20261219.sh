#!/bin/sh
# hermes-hint-rate-limit-backoff.sh — stop getting blocked by HTTP 429 / Cloudflare while scraping
# Usage:
#   ./hermes-hint-rate-limit-backoff.sh                # print the fix pattern + explain Retry-After
#   ./hermes-hint-rate-limit-backoff.sh --demo         # live demo against https://example.com
#   ./hermes-hint-rate-limit-backoff.sh -u <URL>       # fetch one URL with polite backoff + retries
# Safe for beginners • POSIX-compliant • Idempotent • No sudo
set -u

# Find a *working* Python 3 (the macOS /usr/bin/python3 stub can lie — it aborts
# with exit 69 when the Xcode license is unaccepted even though `command -v` finds it).
PY=""
for c in python3 python python3.13 python3.12 python3.11 python3.14 python3.10; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
if [ -z "$PY" ]; then
  echo "✗ No working Python 3 found. Install it first: https://www.python.org/downloads/"
  exit 1
fi

MODE="guide"
URL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --demo)        MODE="demo"; shift ;;
    -u|--url)      URL="${2:-}"; MODE="fetch"; shift 2 ;;
    -h|--help)     MODE="guide"; shift ;;
    *) echo "unknown arg: $1 (try --demo or -u <URL>)"; exit 1 ;;
  esac
done

"$PY" - "$MODE" "$URL" <<'PYEOF'
import sys, time, urllib.request, urllib.error

UA = "Mozilla/5.0 (compatible; my-first-scraper/1.0; polite-backoff; contact: you@example.com)"
MAX_RETRIES = 5
BASE_DELAY = 1.0

def fetch(url, retries=MAX_RETRIES):
    """GET with exponential backoff + Retry-After respect. Returns (status, body)."""
    for attempt in range(retries + 1):
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=15) as r:
                return r.status, r.read(2000).decode("utf-8", "replace")
        except urllib.error.HTTPError as e:
            if e.code == 429 or e.code == 503:
                ra = e.headers.get("Retry-After")
                wait = float(ra) if ra and ra.isdigit() else BASE_DELAY * (2 ** attempt)
                print(f"  back-off HTTP {e.code} (attempt {attempt+1}/{retries}) - "
                      f"{'Retry-After says ' + str(wait) + 's' if ra else 'no Retry-After header'}; "
                      f"waiting {wait:.1f}s...", file=sys.stderr)
                time.sleep(min(wait, 60))
                continue
            print(f"  error HTTP {e.code} - this is a real error, not a rate limit.", file=sys.stderr)
            return e.code, ""
        except urllib.error.URLError as e:
            wait = BASE_DELAY * (2 ** attempt)
            print(f"  network error (attempt {attempt+1}/{retries}): {e.reason}; "
                  f"waiting {wait:.1f}s...", file=sys.stderr)
            time.sleep(min(wait, 30))
    return 429, ""

GUIDE = """==> The fix: be polite, and respect Retry-After

When you hammer a site you get HTTP 429 "Too Many Requests" (Cloudflare often shows
a challenge page instead). Three rules stop 90% of blocks:

1. Set a REAL User-Agent. Browsers and polite bots identify themselves; the default
   python-urllib UA is an instant red flag. Include a contact so an admin can reach you.

2. Honor the Retry-After header. When you get a 429, the response tells you exactly
   how long to wait - use that number, don't guess.

3. Back off exponentially (and cap your rate). Start at ~1s, double after each 429,
   and never fire requests in a tight loop. Add time.sleep() between pages.

Pattern (requests, the most common library):

    import requests, time
    s = requests.Session()
    s.headers["User-Agent"] = "your-app/1.0 (contact: you@example.com)"
    for page in range(1, 6):
        r = s.get(f"https://example.com/page/{page}")
        if r.status_code == 429:
            wait = int(r.headers.get("Retry-After", 5))
            print(f"rate-limited, waiting {wait}s")
            time.sleep(wait); continue
        r.raise_for_status()
        time.sleep(1.5)              # respectful rate between pages
    print("done - no bans, no captchas.")

If you need to get PAST Cloudflare (login-gated or JS-challenged pages), plain requests
won't work - use a real browser via playwright/selenium, or the site's public API if it
has one. Scraping behind a bot-wall without permission is the fastest way to get blocked
for good.

Run this script with --demo to watch polite backoff in action.
"""

def main():
    mode, url = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "")
    if mode == "guide":
        print(GUIDE)
        return 0
    target = url if url else "https://example.com"
    print(f"==> Polite fetch: {target}")
    status, body = fetch(target)
    if status == 200:
        print(f"OK HTTP 200 - preview: {body.strip()[:300]}")
    else:
        print(f"ended with HTTP {status} after retries. Check the target URL and your network.")
    return 0 if status == 200 else 1

if __name__ == "__main__":
    sys.exit(main())
PYEOF
