# lucid — manual memory curation for Claude Code

A local, git-versioned "dreaming" pass over Claude Code's native per-project memory stores
(`~/.claude/projects/<slug>/memory/`): dedup + reconcile safe hygiene **in place**, queue
value-contradictions for **your review** (never auto-resolved), all reversible via git.
Inspired by Anthropic's Managed-Agents *dreams*, adapted for local CLI memory.

## Layout (code — this is what ships)
```
lucid/
├── SKILL.md                          the skill (curate/resolve/history/restore/setup/schedule/…)
├── README.md                         this file
└── scripts/
    ├── lucid-run.sh                  headless job a schedule runs (curate --all, scoped perms)
    ├── lucid_pending.py              notifier: prints queued contradictions
    │                                 (--format session for a hook, --format badge for a statusline)
    ├── statusline.py                 a statusline: "model · dir (branch) · 🌙 N"
    └── lucid-settings.template.json  scoped permission template (__HOME__ placeholders)
```

## Runtime state (per-user — NOT committed; lives outside the skill)
```
~/.claude/lucid/
├── git/                  bare repos, one per store (version history)
├── review/              per-store contradiction queues ([PENDING] blocks)
├── lucid.log            scheduled-run log
└── lucid-settings.json  generated from the template by `/lucid setup`
```
Add `~/.claude/lucid/` to your ignore rules — never commit it.

## Install
1. Place this directory at `~/.claude/skills/lucid/` (a user-level skill; available everywhere).
2. `/lucid setup` — generates `~/.claude/lucid/lucid-settings.json` + runtime dirs.
3. (Optional) notifier surfaces — add to `~/.claude/settings.json`:
   ```json
   "statusLine": {
     "type": "command",
     "command": "python3 \"$HOME/.claude/skills/lucid/scripts/statusline.py\""
   },
   "hooks": {
     "SessionStart": [
       { "matcher": "startup|resume|clear|compact",
         "hooks": [
           { "type": "command",
             "command": "python3 \"$HOME/.claude/skills/lucid/scripts/lucid_pending.py\" --format session",
             "timeout": 10 } ] }
     ]
   }
   ```
4. (Optional) schedule automatic curate: `/lucid schedule weekly`.

## Usage
- `/lucid [name|--all]` — curate a store (safe-apply hygiene, queue contradictions)
- `/lucid resolve [name]` — resolve queued contradictions (interactive tabbed picker)
- `/lucid history [name]` — snapshots + diffs
- `/lucid restore [name] [sha]` — roll back
- `/lucid schedule [weekly|daily]` / `schedule-status` / `unschedule`

## Design notes
- **Curate is the only thing that can be scheduled; resolve is always manual/interactive.**
- The scheduled run uses a **scoped permission allowlist** (writes locked to `~/.claude`,
  destructive/network commands denied) — never `--dangerously-skip-permissions`.
- Every mutation is git-committed; nothing is ever silently lost.
