---
name: resolve
description: Resolve queued lucid memory contradictions interactively — an AskUserQuestion picker with side-by-side previews of the conflicting values; applies your pick and removes the rest. Never auto-decides. Args — (none)=current project, or a store name. Triggers on "/lucid:resolve", "resolve memory contradictions", "resolve lucid", "pick which memory value is current".
---

# lucid resolve — decide queued contradictions (always manual)

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` (store selector, `STORE`/`REVIEW`
paths, `GIT()` helper, safety rules) and `$SKILL_DIR/../../reference/classification.md` (review-block
format). Then:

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
