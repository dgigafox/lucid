# Resolving the target memory store (shared by every lucid verb)

Read this first, then follow the verb's own steps. It defines the store selector, the
`SLUG`/`STORE`/`GITDIR`/`REVIEW` paths, the `GIT()` helper, and the safety rules that apply
to **all** verbs.

## Resolve the target store

Native memory stores live at `~/.claude/projects/<slug>/memory/`, where `<slug>` is the
project's absolute working-directory path with every `/` **and** `.` replaced by `-`.

Each verb's args are a **store selector** (a name, `--all`, or empty) optionally followed by
verb-specific flags (e.g. `--model`, which only `schedule` honors — other verbs ignore it and
note once: "--model only applies to scheduled runs; interactive lucid uses your current
session model — switch it with /model").

Machine-specific scripts and shared references live under this plugin. Each skill is told its
own absolute base directory ("Base directory for this skill") on invocation — call it
`$SKILL_DIR`. The plugin root is therefore `$SKILL_DIR/../..`; scripts are at
`$SKILL_DIR/../../scripts/` and shared references at `$SKILL_DIR/../../reference/`.

Resolve the selector:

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

## Safety rules (apply to every verb)

- **Always checkpoint-commit before mutating.** No edit to a memory file happens before the
  pre-run checkpoint.
- **Never auto-resolve a contradiction.** Conflicting *values* always go to the review queue.
- **Never destroy un-preserved information.** A fact may only be removed if a surviving entry
  still carries it, or the user explicitly chose to drop it in `resolve`.
- **Report exactly what changed** — counts + one-line summaries, not "done."
- **Scope stays per-store.** Never move facts between different projects' stores.
- **Scheduled runs curate only.** The launchd job runs `/lucid:emit` (read-only for Claude) and
  applies the change-set with `lucid_apply.py` (safe-apply + queue) — it never resolves. Resolve
  is always manual/interactive.
