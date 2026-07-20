#!/bin/bash
# Tests lucid_apply.py: applies a change-set to a temp store (git + review queue), and
# verifies path-traversal rejection, dedup on re-run, and the no-sentinel no-op.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
APPLY="$HERE/lucid_apply.py"
fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails+1)); }

SLUG="-Users-test-Projects-demo"

setup() {
  TMP="$(mktemp -d)"; export HOME="$TMP"
  STORE="$TMP/.claude/projects/$SLUG/memory"
  mkdir -p "$STORE" "$TMP/.claude/lucid/git" "$TMP/.claude/lucid/review"
  printf 'old content\n' > "$STORE/keep.md"
  printf 'superseded\n'  > "$STORE/dead.md"
  printf '# index\n'     > "$STORE/MEMORY.md"
}

changeset() {   # emit a sentinel-wrapped change-set (with surrounding noise) for $STORE
cat <<JSON
prose the model might add before
<<<LUCID_CHANGESET_V1
{"version":1,"stores":[{"slug":"$SLUG","store":"$STORE",
"writes":[{"file":"keep.md","content":"new content\n"},{"file":"MEMORY.md","content":"# index\n- keep\n"}],
"deletes":["dead.md"],
"contradictions":[{"fact":"user name","entries":[{"file":"a.md","text":"Darren","written":"2026-07-18"},{"file":"b.md","text":"John","written":"2026-07-19"}],"recency_hint":"b.md newer","proposed":"Darren"}],
"summary":"1 edit, 1 delete"}]}
LUCID_CHANGESET_V1>>>
prose after
JSON
}

# 1 + 2: writes/deletes applied
setup
changeset | python3 "$APPLY" >/dev/null 2>&1
[ "$(cat "$STORE/keep.md")" = "new content" ] && pass "write applied" || fail "write not applied"
[ ! -f "$STORE/dead.md" ] && pass "delete applied" || fail "delete not applied"

# 3: contradiction queued to review file
grep -q '\[PENDING\] user name' "$TMP/.claude/lucid/review/$SLUG.md" && pass "contradiction queued" || fail "contradiction not queued"

# 4: safe-curation git commit created in the bare repo
GITDIR="$TMP/.claude/lucid/git/$SLUG.git"
git --git-dir="$GITDIR" --work-tree="$STORE" -C "$STORE" log --oneline 2>/dev/null | grep -qi 'safe curation' \
  && pass "safe-curation commit made" || fail "no safe-curation commit"

# 5: re-run must NOT duplicate the [PENDING] block
changeset | python3 "$APPLY" >/dev/null 2>&1
n=$(grep -c '\[PENDING\] user name' "$TMP/.claude/lucid/review/$SLUG.md")
[ "$n" -eq 1 ] && pass "contradiction not duplicated on re-run" || fail "contradiction duplicated ($n)"

# 6: path traversal rejected (file with a slash must not escape the store)
setup
cat <<JSON | python3 "$APPLY" >/dev/null 2>&1
<<<LUCID_CHANGESET_V1
{"version":1,"stores":[{"slug":"$SLUG","store":"$STORE","writes":[{"file":"../escape.md","content":"x"}],"deletes":[],"contradictions":[]}]}
LUCID_CHANGESET_V1>>>
JSON
[ ! -f "$TMP/.claude/projects/$SLUG/escape.md" ] && pass "path traversal rejected" || fail "path traversal NOT rejected"

# 7: bogus store path outside ~/.claude/projects is refused
setup
OUTSIDE="$TMP/not-projects"; mkdir -p "$OUTSIDE"
cat <<JSON | python3 "$APPLY" >/dev/null 2>&1
<<<LUCID_CHANGESET_V1
{"version":1,"stores":[{"slug":"x","store":"$OUTSIDE","writes":[{"file":"y.md","content":"x"}],"deletes":[],"contradictions":[]}]}
LUCID_CHANGESET_V1>>>
JSON
[ ! -f "$OUTSIDE/y.md" ] && pass "store outside projects refused" || fail "store outside projects NOT refused"

# 8: no sentinel -> no-op, exit 0
echo "just some text, no changeset here" | python3 "$APPLY" >/dev/null 2>&1 && pass "no-sentinel exits 0" || fail "no-sentinel should exit 0"

echo; [ "$fails" -eq 0 ] && echo "ALL PASS" || { echo "$fails FAILED"; exit 1; }
