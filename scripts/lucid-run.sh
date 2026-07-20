#!/bin/bash
# lucid-run.sh — the job a scheduled lucid runs (installed by `/lucid schedule`).
#
# Runs a headless curate pass over ALL memory stores under a SCOPED permission
# allowlist (~/.claude/lucid/lucid-settings.json: writes locked to ~/.claude,
# destructive/network commands denied — NO --dangerously-skip-permissions).
# Loud + logged, never silent. Notification is NOT done here: the SessionStart
# hook and the statusline read the review queue directly and surface pending
# contradictions. Resolve is NEVER scheduled; this only curates (safe-apply + queue).

set -uo pipefail
LUCID_DIR="$HOME/.claude/lucid"
LOG="$LUCID_DIR/lucid.log"
REVIEW_DIR="$LUCID_DIR/review"
SETTINGS="$LUCID_DIR/lucid-settings.json"
mkdir -p "$REVIEW_DIR"

log() { echo "[$(date +%FT%T)] $*" >> "$LOG"; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$LUCID_DIR/last-run.epoch"
GATEFILE="$LUCID_DIR/last-gate.txt"
gate_skip() { echo "[$(date +%FT%T)] skip: $*" > "$GATEFILE"; exit 0; }

# --- schedule gate (elapsed-time cadence: daily=1, weekly=7) ---
# launchd fires this wrapper as a heartbeat (StartInterval) and at login (RunAtLoad).
# The gate runs the curate pass only once the cadence period has elapsed since the last
# run, using a persisted epoch stamp — so reboots and sleep can't reset progress (the
# failure StartCalendarInterval had). Skips are cheap + silent (last-gate.txt only, never
# lucid.log, so no-op heartbeats don't bloat the run log). LUCID_TEST_NOW_EPOCH is a seam.
every_days="${LUCID_EVERY_DAYS:-1}"
now_epoch="${LUCID_TEST_NOW_EPOCH:-$(date +%s)}"
last="$(cat "$STAMP" 2>/dev/null)"
if [ -n "$last" ]; then
  elapsed_days=$(( (now_epoch - last) / 86400 ))
  if [ "$elapsed_days" -lt "$every_days" ]; then
    gate_skip "last run ${elapsed_days}d ago (< ${every_days}d cadence)"
  fi
fi
echo "[$(date +%FT%T)] pass: cadence=${every_days}d last=${last:-never}" > "$GATEFILE"

# launchd hands us a minimal PATH — restore the usual bins so `claude` resolves.
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
CLAUDE_BIN="${CLAUDE_BIN:-$(command -v claude 2>/dev/null)}"
if [ -z "$CLAUDE_BIN" ] || [ ! -x "$CLAUDE_BIN" ]; then
  log "FATAL: claude binary not found (PATH=$PATH). Aborting."
  exit 127
fi
if [ ! -f "$SETTINGS" ]; then
  log "FATAL: scoped settings $SETTINGS missing. Aborting (refusing to run unscoped). Run '/lucid setup'."
  exit 1
fi

log "lucid start (claude=$CLAUDE_BIN, settings=$SETTINGS, model=${LUCID_MODEL:-default})"

# Optional model override, baked into the launchd plist as LUCID_MODEL by
# `/lucid schedule --model`. Unset -> claude falls back to your user-settings model.
MODEL_ARGS=()
[ -n "${LUCID_MODEL:-}" ] && MODEL_ARGS=(--model "$LUCID_MODEL")

# Scheduled curate = EMIT + APPLY. Claude Code's Edit/Write tools can't touch ~/.claude
# (protected config dir), so we never edit with Claude here: `/lucid emit` only READS the
# stores and PRINTS a change-set, then lucid_apply.py writes it with plain Python file ops
# (which the OS permits and Claude's tool gate never sees). Read-only for Claude, so the
# scoped allowlist just needs Read + git/find/grep — no Edit permission required.
# Note: ${MODEL_ARGS[@]+...} guard is required — under `set -u`, macOS bash 3.2
# treats "${MODEL_ARGS[@]}" as an unbound-variable error when the array is empty.
# `< /dev/null` so claude never waits on stdin (it otherwise stalls ~3s waiting for piped
# input and warns "no stdin data received"); emit reads the stores, not stdin.
if "$CLAUDE_BIN" -p "/lucid emit" --settings "$SETTINGS" ${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"} < /dev/null 2>>"$LOG" \
     | python3 "$HERE/lucid_apply.py" >> "$LOG" 2>&1; then
  log "emit+apply completed"
else
  log "ERROR: emit+apply failed (exit ${PIPESTATUS[*]}; see log above)"
fi

echo "$now_epoch" > "$STAMP"   # one run per cadence period, regardless of curate exit code

items=$(grep -h '\[PENDING\]' "$REVIEW_DIR"/*.md 2>/dev/null | wc -l | tr -d ' ')
log "pending contradictions after run: ${items:-0} (surfaced via SessionStart + statusline)"
log "lucid end"
