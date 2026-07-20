---
name: emit
description: INTERNAL — headless, read-only curate change-set emitter used by the scheduled runner (scripts/lucid-run.sh). Reads every memory store and PRINTS a change-set (never edits); scripts/lucid_apply.py then applies it with plain Python. Not for interactive use — run /lucid:curate instead. Triggers on "/lucid:emit".
---

# lucid emit — headless change-set (used by the scheduler)

The non-interactive analog of curate, built for the scheduled runner. **Claude Code's Edit/Write
tools cannot modify anything under `~/.claude`** (it's a protected config dir, and in `-p` mode the
"modify config files" prompt can't be answered — so edits auto-deny). So the scheduled pass never
edits with Claude: `emit` **only reads** the stores and **prints a change-set**, which
`scripts/lucid_apply.py` then applies with plain Python file writes + git (ordinary user file ops,
which the OS allows and Claude's tool gate never sees).

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` (store resolution) and
`$SKILL_DIR/../../reference/classification.md` (SAFE vs CONTRADICTION taxonomy).

**`emit` MUST NOT edit any file, rebuild `MEMORY.md` in place, or write the review queue — it only
prints.** Steps:

1. Resolve every populated store (as with `--all`).
2. For each store, read all `.md` and classify SAFE vs CONTRADICTION exactly as curate does.
3. Build a change-set: for SAFE fixes give the **full new content** of each changed file (merged
   duplicates, fixed frontmatter, superseded entries removed) plus the rebuilt `MEMORY.md`; list
   files to delete; list contradictions (do **not** resolve them).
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

Rules: `file` values are **basenames within the store** (no slashes, no `..` — the applier rejects
anything else). Include a clean store with empty `writes`/`deletes`/`contradictions`.
`lucid_apply.py` checkpoints each store's git before writing, commits the safe pass, and appends
contradictions to `review/<slug>.md` deduped by fact — so re-runs don't duplicate.
