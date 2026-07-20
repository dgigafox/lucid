---
name: schedule
description: Schedule, inspect, or remove automatic lucid curation via a launchd job (macOS). Args — "daily" or "weekly" to install, "status" to inspect, "off" to unschedule; optional "--model <name>" pins the scheduled pass's model. Only curate is scheduled; resolve is always manual. Triggers on "/lucid:schedule", "schedule memory curation", "automate lucid", "unschedule lucid", "lucid schedule status".
---

# lucid schedule — automatic curate (launchd) with status/off subactions

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` for the plugin-root / `$SKILL_DIR`
conventions. Compute the plugin root once: `PLUGIN_ROOT="$(cd "$SKILL_DIR/../.." && pwd)"`.

**Route on the first arg:**
- `status` → run the **schedule-status** block below.
- `off` (or `unschedule`) → run the **unschedule** block below.
- `daily` / `weekly` → install with that cadence.
- **bare** (no arg) → **ask** the user with `AskUserQuestion` (one question, `header` `"Cadence"`,
  options `Daily` = "Curate once a day" and `Weekly` = "Curate once a week"). Use their pick; do
  NOT default silently.
- **anything else** (`every 4pm`, `monthly`, `hourly`, a typo, …) → **install nothing.** Say only
  `daily` and `weekly` are supported (lucid uses `StartInterval`, so there's no time-of-day), then
  ask the same `AskUserQuestion` daily/weekly prompt and proceed with their pick.

`--model <name>` may appear anywhere in the args; it pins the scheduled pass's model
(`fable`/`sonnet`/`opus`/`haiku` or a full id — passed straight to `claude`). No `--model` →
inherits your user-settings model. It lives in the plist's `LUCID_MODEL` env var, so `off` removes
it too.

---

## Install (`daily` | `weekly`)

Installs an **idempotent** launchd job (label `com.claude.lucid`) that runs
`$PLUGIN_ROOT/scripts/lucid-run.sh` — a headless curate pass via **emit + apply**: `claude -p
"/lucid:emit"` reads the stores and prints a change-set (no edits), and `lucid_apply.py` writes it
with plain Python (the only way to mutate files under the protected `~/.claude` tree). **Only
curate is scheduled; resolve stays manual** (a scheduler can't drive the picker). You learn of
queued contradictions via the SessionStart + statusline notifier.

**How the trigger works.** The plist uses `StartInterval` (hourly heartbeat) + `RunAtLoad` — NOT
`StartCalendarInterval`. On a laptop, `StartCalendarInterval` silently misses its fire when the
Mac is asleep at the target time. Instead the job fires **at login (`RunAtLoad`) and hourly while
the Mac is on (`StartInterval`)**, and the wrapper's gate decides whether enough time has elapsed
to actually run. There is deliberately **no time-of-day**. The cadence lives in the
`LUCID_EVERY_DAYS` env var (`1` = daily, `7` = weekly), and the elapsed-time stamp survives reboots
and sleep.

| Arg | `LUCID_EVERY_DAYS` |
|-----|--------------------|
| `daily` | `1` |
| `weekly` | `7` |

1. **Idempotency check FIRST — never create a duplicate:**
   ```bash
   PLIST="$HOME/Library/LaunchAgents/com.claude.lucid.plist"
   if [ -f "$PLIST" ] || launchctl list 2>/dev/null | grep -q com.claude.lucid; then
     echo "Already scheduled:"; launchctl list | grep com.claude.lucid
     echo "cadence: every $(/usr/libexec/PlistBuddy -c 'Print :EnvironmentVariables:LUCID_EVERY_DAYS' "$PLIST" 2>/dev/null) day(s)"
     echo "model: $(/usr/libexec/PlistBuddy -c 'Print :EnvironmentVariables:LUCID_MODEL' "$PLIST" 2>/dev/null || echo 'default (your user settings)')"
     echo "Run '/lucid:schedule off' to remove (then re-run to change cadence or model)."
     exit 0     # STOP — do not install a second job
   fi
   ```
2. Ensure `~/.claude/lucid/lucid-settings.json` exists — else run `/lucid:setup` first.
3. Resolve the absolute claude path NOW (the interactive shell's PATH is right; launchd's isn't):
   `CLAUDE_BIN="$(command -v claude)"` — abort if empty.
4. Write `$PLIST`, baking `PLUGIN_ROOT/scripts/lucid-run.sh` as the program, plus `CLAUDE_BIN` +
   `HOME` + resolved `LUCID_EVERY_DAYS` (and `LUCID_MODEL` **only when `--model` was given**) into
   EnvironmentVariables, using `StartInterval` + `RunAtLoad`:
   ```xml
   <?xml version="1.0" encoding="UTF-8"?>
   <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
   <plist version="1.0"><dict>
     <key>Label</key><string>com.claude.lucid</string>
     <key>ProgramArguments</key>
       <array><string>/bin/bash</string><string>PLUGIN_ROOT/scripts/lucid-run.sh</string></array>
     <key>EnvironmentVariables</key>
       <dict><key>CLAUDE_BIN</key><string>CLAUDE_BIN_VALUE</string>
             <key>HOME</key><string>HOME_VALUE</string>
             <key>LUCID_EVERY_DAYS</key><string>EVERY_DAYS_VALUE</string>
             <!-- add the next line ONLY when --model was passed; omit it otherwise -->
             <key>LUCID_MODEL</key><string>MODEL_VALUE</string></dict>
     <key>StartInterval</key><integer>3600</integer>
     <key>RunAtLoad</key><true/>
     <key>StandardOutPath</key><string>HOME_VALUE/.claude/lucid/launchd.out.log</string>
     <key>StandardErrorPath</key><string>HOME_VALUE/.claude/lucid/launchd.err.log</string>
   </dict></plist>
   ```
   (Substitute `PLUGIN_ROOT`, `CLAUDE_BIN_VALUE`, `HOME_VALUE`, `EVERY_DAYS_VALUE`, `MODEL_VALUE`
   with the real values — `EVERY_DAYS_VALUE` is `1` or `7`. When no `--model` was given, delete the
   `LUCID_MODEL` key/line entirely.)
5. Load: `launchctl load "$PLIST"`. `RunAtLoad` means the first heartbeat fires immediately; with
   no prior stamp the gate runs one curate pass right away (confirms the job works), then holds to
   the cadence.
6. Report clearly that scheduling will **run now** (an immediate first curate on setup) and then
   repeat **every 24 hours** (daily) or **every 7 days** (weekly) thereafter — measured from each
   actual run, running the next time the Mac is on/awake once that period has elapsed. Also report
   the model (or "default" when unpinned), that resolve stays manual, and how you'll be notified.

---

## schedule-status (`status`)

```bash
PLIST="$HOME/Library/LaunchAgents/com.claude.lucid.plist"
launchctl list | grep com.claude.lucid || echo "not scheduled"
echo "cadence: every $(/usr/libexec/PlistBuddy -c 'Print :EnvironmentVariables:LUCID_EVERY_DAYS' "$PLIST" 2>/dev/null) day(s)  (heartbeat $(/usr/libexec/PlistBuddy -c 'Print :StartInterval' "$PLIST" 2>/dev/null)s)"
echo "model: $(/usr/libexec/PlistBuddy -c 'Print :EnvironmentVariables:LUCID_MODEL' "$PLIST" 2>/dev/null || echo 'default (your user settings)')"
LAST="$(cat "$HOME/.claude/lucid/last-run.epoch" 2>/dev/null)"
echo "last actual run: $([ -n "$LAST" ] && date -r "$LAST" '+%F %T' || echo 'never')"
echo "last gate: $(cat "$HOME/.claude/lucid/last-gate.txt" 2>/dev/null || echo '(none yet)')"
tail -5 "$HOME/.claude/lucid/lucid.log" 2>/dev/null
echo "pending: $(grep -h '\[PENDING\]' "$HOME/.claude/lucid/review/"*.md 2>/dev/null | wc -l | tr -d ' ')"
```

`last actual run` is the cadence stamp (a real curate); `last gate` is the most recent heartbeat's
decision (why it ran or skipped). The heartbeat firing is not itself a run.

---

## unschedule (`off`)

```bash
PLIST="$HOME/Library/LaunchAgents/com.claude.lucid.plist"
launchctl unload "$PLIST" 2>/dev/null || launchctl bootout "gui/$(id -u)/com.claude.lucid" 2>/dev/null
rm -f "$PLIST" "$HOME/.claude/lucid/last-run.epoch" "$HOME/.claude/lucid/last-gate.txt"
echo "unscheduled (job script, settings, git history, and logs are kept)"
```
