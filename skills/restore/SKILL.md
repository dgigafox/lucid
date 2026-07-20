---
name: restore
description: Roll a memory store back to a previous lucid snapshot — every curate/resolve run is git-committed, so any lucid change is reversible. Args — (none)=current project or a store name, plus an optional git sha. Triggers on "/lucid:restore", "lucid restore", "undo memory curation", "roll back memory", "revert lucid".
---

# lucid restore — roll a store back to a previous snapshot

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` (store selector, `STORE`/`GITDIR`
paths, `GIT()` helper, safety rules). Then:

1. If no `<sha>` given, run `GIT log --oneline -20` and ask the user which snapshot to restore
   (default offer: the pre-lucid checkpoint just before the most recent `lucid:` commit).
2. Confirm the choice, then restore the working tree to that snapshot and commit the rollback:
   ```bash
   GIT checkout <sha> -- .
   GIT add -A && GIT commit -m "lucid: restored to <sha> $(date +%F)" || true
   ```
3. Report what was restored. The store is now that snapshot; forward history is preserved (you
   can roll forward again with another restore).
