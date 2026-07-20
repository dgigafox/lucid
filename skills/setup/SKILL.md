---
name: setup
description: One-time-per-machine lucid setup (idempotent) — generates the scoped permission file and runtime dirs, and materializes the notifier scripts to a stable path so you can wire the statusline. Triggers on "/lucid:setup", "lucid setup", "set up lucid", "install lucid runtime".
---

# lucid setup — prepare runtime state (idempotent)

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` for the plugin-root / `$SKILL_DIR`
conventions. All runtime state lives under `~/.claude/lucid/`, never in the plugin.

1. Generate the scoped permission file, runtime dirs, and materialize the notifier scripts to a
   **stable** path (`~/.claude/lucid/bin/`) that survives plugin updates:
   ```bash
   PLUGIN_ROOT="$(cd "$SKILL_DIR/../.." && pwd)"
   mkdir -p "$HOME/.claude/lucid/git" "$HOME/.claude/lucid/review" "$HOME/.claude/lucid/bin"
   sed "s#__HOME__#$HOME#g" "$PLUGIN_ROOT/scripts/lucid-settings.template.json" \
       > "$HOME/.claude/lucid/lucid-settings.json"
   # statusline.py imports count_pending from lucid_pending.py in the SAME dir — copy BOTH.
   cp "$PLUGIN_ROOT/scripts/statusline.py" "$PLUGIN_ROOT/scripts/lucid_pending.py" \
       "$HOME/.claude/lucid/bin/"
   echo "generated ~/.claude/lucid/lucid-settings.json and ~/.claude/lucid/bin/{statusline.py,lucid_pending.py}"
   ```

2. **Notifier surfaces:**
   - **SessionStart hook** — **already bundled with the plugin** (`hooks/hooks.json`, resolved via
     `${CLAUDE_PLUGIN_ROOT}`). It installs automatically when the plugin is enabled; no manual
     settings edit is needed. It surfaces queued contradictions at the start of every session.
   - **statusLine** (optional) — Claude Code has no plugin statusLine field and `${CLAUDE_PLUGIN_ROOT}`
     does not expand in user settings, so add this once to `~/.claude/settings.json` (it points at
     the stable materialized copy, so it keeps working across plugin updates):
     ```json
     "statusLine": {
       "type": "command",
       "command": "python3 \"$HOME/.claude/lucid/bin/statusline.py\""
     }
     ```
     Shows `model · dir (branch) · 🌙 N` (N = pending contradictions).

3. Tell the user setup is complete, that the SessionStart notifier is active automatically, and
   how to add the optional statusLine. Note that **after a plugin update they should re-run
   `/lucid:setup`** to refresh the materialized notifier scripts.
