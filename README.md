# lucid — manual memory curation for Claude Code

A local, git-versioned "dreaming" pass over Claude Code's native per-project memory stores
(`~/.claude/projects/<slug>/memory/`): dedup + reconcile safe hygiene **in place**, queue
value-contradictions for **your review** (never auto-resolved), all reversible via git.
Inspired by Anthropic's Managed-Agents *dreams*, adapted for local CLI memory.

**lucid is a Claude Code plugin.** Its verbs are namespaced under `lucid:` — e.g. `/lucid:curate`.

## Layout (what ships)
```
lucid/                              the plugin
├── .claude-plugin/plugin.json      manifest (name, version, description)
├── skills/
│   ├── curate/SKILL.md             /lucid:curate  — safe-apply hygiene, queue contradictions
│   ├── resolve/SKILL.md            /lucid:resolve — interactive contradiction picker
│   ├── history/SKILL.md            /lucid:history — snapshots + diffs
│   ├── restore/SKILL.md            /lucid:restore — roll back to a snapshot
│   ├── setup/SKILL.md              /lucid:setup   — scoped settings + runtime dirs + notifier
│   ├── schedule/SKILL.md           /lucid:schedule [daily|weekly|status|off] [--model]
│   └── emit/SKILL.md               /lucid:emit    — internal headless change-set (scheduler)
├── reference/
│   ├── store-resolution.md         store selector + paths + safety rules (read by every verb)
│   └── classification.md           SAFE vs CONTRADICTION taxonomy + review-block format
├── hooks/hooks.json                bundled SessionStart notifier (via ${CLAUDE_PLUGIN_ROOT})
└── scripts/
    ├── lucid-run.sh                headless job a schedule runs (emit + apply, scoped perms)
    ├── lucid_apply.py              applies an emitted change-set with plain Python + git
    ├── lucid_pending.py            notifier: queued contradictions (--format session|badge)
    ├── statusline.py               a statusline: "model · dir (branch) · 🌙 N"
    └── lucid-settings.template.json scoped permission template (__HOME__ placeholders)
```

## Runtime state (per-user — NOT committed; lives outside the plugin)
```
~/.claude/lucid/
├── git/                  bare repos, one per store (version history)
├── review/               per-store contradiction queues ([PENDING] blocks)
├── bin/                  statusline.py + lucid_pending.py, materialized by /lucid:setup
├── lucid.log             scheduled-run log
└── lucid-settings.json   generated from the template by /lucid:setup
```

## Install
lucid is distributed through the `dgigafox` marketplace (repo `dgigafox/claude-plugins`):

```
/plugin marketplace add dgigafox/claude-plugins
/plugin install lucid@dgigafox
/lucid:setup
```
`/lucid:setup` is a one-time, idempotent step: it generates `~/.claude/lucid/lucid-settings.json`,
the runtime dirs, and materializes the notifier scripts to `~/.claude/lucid/bin/`.

The **SessionStart notifier is bundled** with the plugin (`hooks/hooks.json`) — it activates
automatically once the plugin is enabled; no manual settings edit. For the optional **statusLine**
badge (`🌙 N`), add to `~/.claude/settings.json` (points at the stable materialized copy):
```json
"statusLine": {
  "type": "command",
  "command": "python3 \"$HOME/.claude/lucid/bin/statusline.py\""
}
```
Then (optional) schedule automatic curate: `/lucid:schedule weekly`.

## Update
```
/plugin marketplace update dgigafox     # refresh the catalog
```
Releases ship by bumping `version` in `plugin.json` and pushing. **After updating, re-run
`/lucid:setup`** to refresh the materialized notifier scripts in `~/.claude/lucid/bin/`.

## Usage
- `/lucid:curate [name|--all]` — curate a store (safe-apply hygiene, queue contradictions)
- `/lucid:resolve [name]` — resolve queued contradictions (interactive tabbed picker)
- `/lucid:history [name]` — snapshots + diffs
- `/lucid:restore [name] [sha]` — roll back
- `/lucid:schedule [daily|weekly]` / `/lucid:schedule status` / `/lucid:schedule off`

Auto-invocation still works from natural language ("curate my memory", "resolve the
contradictions") — Claude picks the right `/lucid:*` verb for you.

## Design notes
- **Curate is the only thing that can be scheduled; resolve is always manual/interactive.**
- The scheduled run uses a **scoped permission allowlist** (writes locked to `~/.claude`,
  destructive/network commands denied) — never `--dangerously-skip-permissions`.
- Every mutation is git-committed; nothing is ever silently lost.
- Shared logic (store resolution, classification) lives in `reference/` and is read by each
  verb, so it exists in exactly one place.

## Local development / testing
Before publishing, you can point Claude Code at a local checkout:
```
/plugin marketplace add /path/to/claude-plugins    # local marketplace dir
/plugin install lucid@dgigafox
```
Add `~/.claude/lucid/` to your ignore rules — never commit it.
