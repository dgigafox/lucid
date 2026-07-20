---
name: lucid
description: Manually curate native Claude Code memory stores — dedup and reconcile in place (git-versioned for recovery), while holding value-contradictions for your review instead of auto-resolving them. User-invocable from any directory. Subcommands via args: (none)=curate, resolve, history, restore, setup, schedule, schedule-status, unschedule. Triggers on "/lucid", "curate memory", "lucid memory", "clean up memory store".
---

# lucid — manual memory curation

A local, manual analog of Anthropic's Managed-Agents "dreaming": read a native memory
store, tidy it, and version every change in git so nothing is ever lost.

**Two tiers of change, by risk:**
- **Safe hygiene** (merge exact/near duplicates, drop entries a newer one clearly
  supersedes *without conflict*, fix formatting, rebuild `MEMORY.md`) → **applied in place
  automatically.**
- **Contradictions** (two entries assert *different values for the same fact* — e.g. name is
  "Darren" vs "John") → **never auto-resolved.** They are queued to a review file and left
  untouched in memory until the user resolves them via `/lucid resolve`.

Everything is git-versioned, so any lucid run is fully reversible.

---

## Resolve the target store

Native memory stores live at `~/.claude/projects/<slug>/memory/`, where `<slug>` is the
project's absolute working-directory path with every `/` replaced by `-`.

Parse the skill args (first token may be a subcommand: `resolve`, `history`, `restore`,
`setup`, `schedule`, `schedule-status`, `unschedule`, `emit`; otherwise it is a store selector
for curate). `--model <name>` is honored **only by `schedule`** (it pins the scheduled pass's
model). If `--model` is passed to interactive curate/resolve, ignore it and note once:
"--model only applies to scheduled runs; interactive /lucid uses your current session model —
switch it with /model." Machine-specific scripts live in this skill's own `scripts/` directory —
its absolute path is shown as "Base directory for this skill" on invocation; call it
`$SKILL_DIR` below:

- **No selector** → target the **current project**: `SLUG="$(echo "$PWD" | sed 's#[/.]#-#g')"`.
  Claude Code's store slug maps both `/` **and** `.` to `-`, so `/Users/me/.claude/x` →
  `-Users-me--claude-x`. Replacing only `/` misses every dotted path (e.g. anything under
  `.claude`) and would falsely report "no memory store here".
- **A name** (e.g. `jobs`) → match only stores that **actually contain memory files**. A bare
  name also matches worktrees and subdir sessions that have **no** memories — ignore those:
  ```bash
  find "$HOME/.claude/projects" -maxdepth 2 -type d -name memory -path "*<name>*" | while read d; do
    [ -n "$(ls "$d"/*.md 2>/dev/null)" ] && echo "$d"
  done
  ```
  If exactly one populated store matches, use it. If several, list them and ask which. If none,
  say so and stop.
- **`--all`** → iterate every populated `~/.claude/projects/*/memory/` directory, running the
  chosen operation on each independently.

Then set the slug **directly** — do NOT build it via unquoted word-splitting (e.g. `set -- $x`).
The shell here is **zsh**, which does not word-split unquoted variables, so that injects a
leading space and corrupts every path. Use absolute paths; run each `git` with `-C "$STORE"`:

```bash
STORE="$HOME/.claude/projects/$SLUG/memory"
GITDIR="$HOME/.claude/lucid/git/$SLUG.git"
REVIEW="$HOME/.claude/lucid/review/$SLUG.md"
GIT() { git --git-dir="$GITDIR" --work-tree="$STORE" -C "$STORE" "$@"; }
mkdir -p "$HOME/.claude/lucid/git" "$HOME/.claude/lucid/review"
[ -d "$GITDIR" ] || git init --bare "$GITDIR" >/dev/null   # first run bootstraps history
```

`.git` never lives inside the memory dir — the bare repo sits under `~/.claude/lucid/git/`,
so the store stays pure `.md` files.

If `$STORE` does not exist or has no `.md` files, report "no memory store here" and stop.

---

## Subcommand: curate  (default — `/lucid`, `/lucid <name>`, `/lucid --all`)

For each target store:

1. **Checkpoint.** Snapshot the current state before touching anything:
   ```bash
   GIT add -A && GIT commit -m "checkpoint: pre-lucid $(date +%F_%T)" || true
   ```
   (`|| true` because a clean tree has nothing to commit — that's fine.)

2. **Read the whole store.** Read every `.md` file in `$STORE`. Do not skim — you need the
   full set to spot cross-file duplication and contradictions.

3. **Classify** each issue you find as SAFE or CONTRADICTION:
   - SAFE: exact/near-duplicate facts; an entry a newer one plainly supersedes with no
     conflicting claim; stale phrasing; malformed frontmatter; a missing/outdated `MEMORY.md`.
   - CONTRADICTION: two entries make **incompatible claims about the same fact** (differing
     values, a reversed decision, a changed config). **When unsure whether two entries truly
     conflict, treat it as a CONTRADICTION** — over-flagging is cheap; a silent wrong merge is not.

4. **Apply SAFE changes in place** with Edit/Write on the files in `$STORE`: merge duplicates
   into the better-worded single fact, remove cleanly-superseded entries, fix frontmatter, and
   rebuild `MEMORY.md` so its index matches the files present. Never drop information that
   isn't preserved in a surviving entry.

5. **Commit the safe pass:**
   ```bash
   GIT add -A && GIT commit -m "lucid: safe curation $(date +%F)" || true
   ```

6. **Queue contradictions — do NOT edit the conflicting files.** One block **per fact** — a
   fact may have two *or more* conflicting entries, so list every one. Append to `$REVIEW`
   using this block format (create the file with a header if absent):
   ```markdown
   ## [PENDING] <short fact label>   (queued <date>)
   - `<fileA>` → "<verbatim entry A>"   (written <date>)
   - `<fileB>` → "<verbatim entry B>"   (written <date>)
   - …one line per conflicting entry; there may be more than two…
   - Recency hint: <which entry is newest, from git log / frontmatter — a hint, not a verdict>
   - Proposed: <your best guess + one line why>
   ```
   The block is keyed by the **fact**, not by a pair of values: if three entries disagree on the
   same fact, they go in **one** block with three lines — never three separate blocks.

7. **Report** to the user: how many safe changes were applied (with a one-line summary), and
   how many contradictions were queued. If any were queued, tell them to run
   `/lucid resolve <name>` to decide. Point them at `/lucid history <name>` to see the diff.

---

## Subcommand: resolve  (`/lucid resolve [<name>]`)

1. Read `$REVIEW`. If missing or it has no `[PENDING]` blocks, say "nothing to resolve" and stop.

2. **Refresh each fact against the live store first.** A block was queued at curate time, but the
   store may have drifted since — a new conflicting entry may have arrived, or a queued entry may
   have been deleted. For each `[PENDING]` block, re-read the files for that **fact** and rebuild
   its value set = the queued entries **plus** any current store entries asserting the same fact,
   **deduped by value** (identical values collapse — the contradiction is the *fact*, not the raw
   text). Drop entries that no longer exist. If fewer than two distinct values remain, the
   contradiction is moot — mark the block `[RESOLVED]` (obsolete) and skip it. Sort the survivors
   newest-first (git log / frontmatter).

   Then present each contradiction with the **`AskUserQuestion`** tool — **one question per
   contradiction**, batched **up to 4 questions per call** (the UI renders them as tabs the user
   moves between). If more than 4 are pending, make successive calls of 4 until all are covered.

   Build each contradiction's question like this:
   - `question`: "Which value is current for <fact>?"
   - `header`: a short (≤12-char) label for the fact, e.g. `"User name"`.
   - `multiSelect`: false (single winner → enables the `preview` pane).
   - `options` (2–4; the tool auto-appends an "Other" free-text choice) — show at most the
     **newest 3 distinct values**:
     1. The **newest** value **first**, with `label` = the value and `"(Recommended)"` appended;
        `description` = source file + when written; **`preview`** = the entry's *verbatim* text.
     2. The next-newest value(s) — same shape; `preview` = that entry's verbatim text.
     3. *(only when exactly two values exist and a sensible combination applies)* `"Merge both"`
        with the merged text in its `preview`.
     4. **Last option** — `label`: `"Chat about this"` (append ` — N older value(s) exist` when
        the fact has **more than 3** distinct values); `description`: "Discuss before deciding;
        leave this one unresolved for now" — and when there are older values, list them here so
        nothing is hidden.

   The `preview` panes let the conflicting entries sit side-by-side for comparison. **Never
   pre-decide by recency** — "(Recommended)" is only a hint; the selection is the user's. The
   full value list always stays in `$REVIEW`, so values beyond the top 3 are never lost — the
   "Chat about this" slot surfaces them on request.

3. Apply each answer with Edit/Write on the memory files: keep the chosen value and **remove
   every other entry for that fact** — the whole group, including any values folded in by the
   step-2 re-scan — then update `MEMORY.md` if an index line changed. "Remove the rest" means the
   entire fact's group, not just one competitor, so a late-arriving third value is cleared too
   rather than left behind as a fresh, unflagged contradiction.
   - If the user chose **"Chat about this"** for an item, do NOT resolve it — discuss it in
     chat and leave its `[PENDING]` block intact for a later pass.
   - If they chose **"Other"** and typed a custom value, use that verbatim (still removing every
     other entry for that fact).

4. Mark each handled block `[RESOLVED]` (record the chosen outcome) in `$REVIEW`; leave any
   deferred items `[PENDING]`.

5. Once all decisions are applied, commit:
   ```bash
   GIT add -A && GIT commit -m "lucid: resolved contradiction(s) $(date +%F)" || true
   ```

6. Report each resolution, and note any items deferred to discussion.

---

## Subcommand: history  (`/lucid history [<name>]`)

Show the store's lucid history and let the user inspect any change:
```bash
GIT log --oneline --decorate -20
```
To show what a specific lucid run changed: `GIT show <sha>`. To see the current uncommitted drift
since the last lucid: `GIT status` and `GIT diff`.

---

## Subcommand: restore  (`/lucid restore [<name>] [<sha>]`)

Roll a store back to a previous snapshot.

1. If no `<sha>` given, run `GIT log --oneline -20` and ask the user which snapshot to restore
   (default offer: the pre-lucid checkpoint just before the most recent `lucid:` commit).
2. Confirm the choice, then restore the working tree to that snapshot and commit the rollback:
   ```bash
   GIT checkout <sha> -- .
   GIT add -A && GIT commit -m "lucid: restored to <sha> $(date +%F)" || true
   ```
3. Report what was restored. The store is now that snapshot; forward history is preserved (you
   can roll forward again with another restore).

---

## Subcommand: setup  (`/lucid setup`)

One-time per machine, idempotent. Generates the scoped permission file from the template and
prepares runtime dirs (all runtime state lives under `~/.claude/lucid/`, never in the skill):

```bash
mkdir -p "$HOME/.claude/lucid/git" "$HOME/.claude/lucid/review"
sed "s#__HOME__#$HOME#g" "$SKILL_DIR/scripts/lucid-settings.template.json" \
    > "$HOME/.claude/lucid/lucid-settings.json"
echo "generated ~/.claude/lucid/lucid-settings.json"
```

To wire the notifier surfaces, add to `~/.claude/settings.json` (see `README.md` for exact JSON):
- **SessionStart** hook → `python3 "$SKILL_DIR/scripts/lucid_pending.py" --format session`
- **statusLine** → `python3 "$SKILL_DIR/scripts/statusline.py"` (shows `model · dir (branch) · 🌙 N`)

---

## Subcommand: emit  (`/lucid emit` — headless; used by the scheduler)

The non-interactive analog of curate, built for the scheduled runner. **Claude Code's
Edit/Write tools cannot modify anything under `~/.claude`** (it's a protected config dir, and
in `-p` mode the "modify config files" prompt can't be answered — so edits auto-deny). So the
scheduled pass never edits with Claude: `emit` **only reads** the stores and **prints a
change-set**, which `scripts/lucid_apply.py` then applies with plain Python file writes + git
(ordinary user file ops, which the OS allows and Claude's tool gate never sees).

**`emit` MUST NOT edit any file, rebuild `MEMORY.md` in place, or write the review queue — it
only prints.** Steps:

1. Resolve every populated store (as with `--all`).
2. For each store, read all `.md` and classify SAFE vs CONTRADICTION exactly as curate does.
3. Build a change-set: for SAFE fixes give the **full new content** of each changed file
   (merged duplicates, fixed frontmatter, superseded entries removed) plus the rebuilt
   `MEMORY.md`; list files to delete; list contradictions (do **not** resolve them).
4. Output **only** the change-set, wrapped EXACTLY in these sentinels, nothing before or after:
   ```
   <<<LUCID_CHANGESET_V1
   {json}
   LUCID_CHANGESET_V1>>>
   ```

Schema (`version` must be `1`):
```json
{"version":1,"stores":[{
  "slug":"<store slug>","store":"<absolute path to .../memory>",
  "writes":[{"file":"<basename>.md","content":"<full file content>"}],
  "deletes":["<basename>.md"],
  "contradictions":[{"fact":"<label>","entries":[{"file":"<basename>.md","text":"<verbatim>","written":"<date>"}],"recency_hint":"<hint>","proposed":"<guess>"}],
  "summary":"<one line>"}]}
```

Rules: `file` values are **basenames within the store** (no slashes, no `..` — the applier
rejects anything else). Include a clean store with empty `writes`/`deletes`/`contradictions`.
`lucid_apply.py` checkpoints each store's git before writing, commits the safe pass, and
appends contradictions to `review/<slug>.md` deduped by fact — so re-runs don't duplicate.

---

## Subcommand: schedule  (`/lucid schedule [daily|weekly] [--model <name>]`)

Installs an **idempotent** launchd job (label `com.claude.lucid`) that runs
`$SKILL_DIR/scripts/lucid-run.sh` — a headless curate pass via **emit + apply**: `claude -p
"/lucid emit"` reads the stores and prints a change-set (no edits), and `lucid_apply.py`
writes it with plain Python (the only way to mutate files under the protected `~/.claude`
tree). **Only curate is scheduled; resolve stays manual** (a scheduler can't drive the
picker). You learn of queued contradictions via the SessionStart + statusline notifier.

**How the trigger works.** The plist uses `StartInterval` (hourly heartbeat) + `RunAtLoad`
— NOT `StartCalendarInterval`. On a laptop, `StartCalendarInterval` silently misses its fire
when the Mac is asleep at the target time (observed: `runs = 0` for weeks). Instead the job
fires **at login (`RunAtLoad`) and hourly while the Mac is on (`StartInterval`)**, and the
wrapper's gate decides whether enough time has elapsed to actually run. There is deliberately
**no time-of-day** — the pass runs when you turn the computer on or while it's on, once its
cadence period has elapsed. The cadence lives in the `LUCID_EVERY_DAYS` env var
(`1` = daily, `7` = weekly), and the elapsed-time stamp survives reboots and sleep.

**Cadence — only `daily` or `weekly`:**

| Arg | `LUCID_EVERY_DAYS` |
|-----|--------------------|
| `daily` | `1` |
| `weekly` | `7` |

**Resolving the cadence arg:**
- **`daily` or `weekly` given** → use it directly.
- **Bare `/lucid schedule` (no cadence)** → **ask the user** with the `AskUserQuestion` tool:
  one question, `header` `"Cadence"`, two options — `Daily` ("Curate once a day") and
  `Weekly` ("Curate once a week"). Use their pick. Do NOT default silently.
- **Anything else** (`every 4pm`, `monthly`, `hourly`, a typo, …) → **install nothing.** Say
  only `daily` and `weekly` are supported (lucid uses `StartInterval`, so there's no
  time-of-day), then ask the same `AskUserQuestion` daily/weekly prompt and proceed with
  their pick.

`--model <name>` may appear anywhere in the args; it pins the scheduled pass's model
(`fable`/`sonnet`/`opus`/`haiku` or a full id — passed straight to `claude`). No `--model` →
inherits your user-settings model. It lives in the plist's `LUCID_MODEL` env var, so
`/lucid unschedule` removes it too.

1. **Idempotency check FIRST — never create a duplicate:**
   ```bash
   PLIST="$HOME/Library/LaunchAgents/com.claude.lucid.plist"
   if [ -f "$PLIST" ] || launchctl list 2>/dev/null | grep -q com.claude.lucid; then
     echo "Already scheduled:"; launchctl list | grep com.claude.lucid
     echo "cadence: every $(/usr/libexec/PlistBuddy -c 'Print :EnvironmentVariables:LUCID_EVERY_DAYS' "$PLIST" 2>/dev/null) day(s)"
     echo "model: $(/usr/libexec/PlistBuddy -c 'Print :EnvironmentVariables:LUCID_MODEL' "$PLIST" 2>/dev/null || echo 'default (your user settings)')"
     echo "Run '/lucid unschedule' to remove (then re-run to change cadence or model)."
     exit 0     # STOP — do not install a second job
   fi
   ```
2. Ensure `~/.claude/lucid/lucid-settings.json` exists — else run `/lucid setup` first.
3. Resolve the absolute claude path NOW (the interactive shell's PATH is right; launchd's isn't):
   `CLAUDE_BIN="$(command -v claude)"` — abort if empty.
4. Write `$PLIST`, baking `CLAUDE_BIN` + `HOME` + resolved `LUCID_EVERY_DAYS` (and
   `LUCID_MODEL` **only when `--model` was given**) into EnvironmentVariables, and using
   `StartInterval` + `RunAtLoad`:
   ```xml
   <?xml version="1.0" encoding="UTF-8"?>
   <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
   <plist version="1.0"><dict>
     <key>Label</key><string>com.claude.lucid</string>
     <key>ProgramArguments</key>
       <array><string>/bin/bash</string><string>SKILL_DIR/scripts/lucid-run.sh</string></array>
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
   (Substitute `SKILL_DIR`, `CLAUDE_BIN_VALUE`, `HOME_VALUE`, `EVERY_DAYS_VALUE`,
   `MODEL_VALUE` with the real values — `EVERY_DAYS_VALUE` is `1` or `7`. When no `--model`
   was given, delete the `LUCID_MODEL` key/line entirely.)
5. Load: `launchctl load "$PLIST"`. `RunAtLoad` means the first heartbeat fires immediately;
   with no prior stamp the gate runs one curate pass right away (confirms the job works), then
   holds to the cadence.
6. Report clearly that scheduling will **run now** (an immediate first curate on setup) and
   then repeat **every 24 hours** (daily) or **every 24×7 hours = 7 days** (weekly)
   thereafter — measured from each actual run, running the next time the Mac is on/awake once
   that period has elapsed. Also report the model (or "default" when unpinned), that resolve
   stays manual, and how you'll be notified.

---

## Subcommand: schedule-status  (`/lucid schedule-status`)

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

`last actual run` is the cadence stamp (a real curate); `last gate` is the most recent
heartbeat's decision (why it ran or skipped). The heartbeat firing is not itself a run.

---

## Subcommand: unschedule  (`/lucid unschedule`)

```bash
PLIST="$HOME/Library/LaunchAgents/com.claude.lucid.plist"
launchctl unload "$PLIST" 2>/dev/null || launchctl bootout "gui/$(id -u)/com.claude.lucid" 2>/dev/null
rm -f "$PLIST" "$HOME/.claude/lucid/last-run.epoch" "$HOME/.claude/lucid/last-gate.txt"
echo "unscheduled (job script, settings, git history, and logs are kept)"
```

---

## Safety rules (apply to every subcommand)

- **Always checkpoint-commit before mutating.** No edit to a memory file happens before step 1.
- **Never auto-resolve a contradiction.** Conflicting *values* always go to the review queue.
- **Never destroy un-preserved information.** A fact may only be removed if a surviving entry
  still carries it, or the user explicitly chose to drop it in `resolve`.
- **Report exactly what changed** — counts + one-line summaries, not "done."
- **Scope stays per-store.** Never move facts between different projects' stores.
- **Scheduled runs curate only.** The launchd job runs `/lucid emit` (read-only for Claude) and
  applies the change-set with `lucid_apply.py` (safe-apply + queue) — it never resolves. Resolve
  is always manual/interactive.
