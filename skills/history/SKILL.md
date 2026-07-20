---
name: history
description: Show a memory store's lucid snapshot history and diffs — every curate/resolve run is git-committed, so you can inspect exactly what changed. Args — (none)=current project, or a store name. Triggers on "/lucid:history", "lucid history", "memory curation history", "what did lucid change".
---

# lucid history — snapshots + diffs

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` (store selector, `STORE`/`GITDIR`
paths, `GIT()` helper). Then show the store's lucid history and let the user inspect any change:

```bash
GIT log --oneline --decorate -20
```

To show what a specific lucid run changed: `GIT show <sha>`. To see the current uncommitted drift
since the last lucid: `GIT status` and `GIT diff`.
