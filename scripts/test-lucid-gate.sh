#!/bin/bash
# Exercises the schedule gate in lucid-run.sh with a stub claude + temp HOME.
# Cadence is elapsed-time: LUCID_EVERY_DAYS=1 (daily) or 7 (weekly).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
WRAP="$HERE/lucid-run.sh"
NOW=1000000000            # fixed "now" epoch for deterministic tests
DAY=86400
fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails+1)); }

setup() {
  TMP="$(mktemp -d)"
  export HOME="$TMP"
  mkdir -p "$TMP/.claude/lucid/review"
  : > "$TMP/.claude/lucid/lucid-settings.json"     # wrapper requires this
  STUB="$TMP/claude"                                 # stub claude marks that it ran
  printf '#!/bin/bash\ntouch "%s/.claude/lucid/RAN"\n' "$TMP" > "$STUB"
  chmod +x "$STUB"; export CLAUDE_BIN="$STUB"
  unset LUCID_EVERY_DAYS LUCID_MODEL LUCID_TEST_NOW_EPOCH
}
ran()   { [ -f "$HOME/.claude/lucid/RAN" ]; }
stamp() { cat "$HOME/.claude/lucid/last-run.epoch" 2>/dev/null; }

# 1. daily, no prior run -> run (first ever) + stamp = now
setup; export LUCID_EVERY_DAYS="1" LUCID_TEST_NOW_EPOCH="$NOW"
bash "$WRAP"; { ran && [ "$(stamp)" = "$NOW" ]; } && pass "daily first-run runs + stamps" || fail "daily first-run should run + stamp"

# 2. daily, last run 23h ago -> skip
setup; export LUCID_EVERY_DAYS="1" LUCID_TEST_NOW_EPOCH="$NOW"
echo "$(( NOW - 23*3600 ))" > "$HOME/.claude/lucid/last-run.epoch"
bash "$WRAP"; ran && fail "daily 23h-ago should NOT run" || pass "daily <1d skips"

# 3. daily, last run 25h ago -> run
setup; export LUCID_EVERY_DAYS="1" LUCID_TEST_NOW_EPOCH="$NOW"
echo "$(( NOW - 25*3600 ))" > "$HOME/.claude/lucid/last-run.epoch"
bash "$WRAP"; ran && pass "daily >=1d runs" || fail "daily 25h-ago should run"

# 4. weekly, last run 3 days ago -> skip
setup; export LUCID_EVERY_DAYS="7" LUCID_TEST_NOW_EPOCH="$NOW"
echo "$(( NOW - 3*DAY ))" > "$HOME/.claude/lucid/last-run.epoch"
bash "$WRAP"; ran && fail "weekly 3d-ago should NOT run" || pass "weekly <7d skips"

# 5. weekly, last run 8 days ago -> run + restamp
setup; export LUCID_EVERY_DAYS="7" LUCID_TEST_NOW_EPOCH="$NOW"
echo "$(( NOW - 8*DAY ))" > "$HOME/.claude/lucid/last-run.epoch"
bash "$WRAP"; { ran && [ "$(stamp)" = "$NOW" ]; } && pass "weekly >=7d runs + restamps" || fail "weekly 8d-ago should run + restamp"

echo; [ "$fails" -eq 0 ] && echo "ALL PASS" || { echo "$fails FAILED"; exit 1; }
