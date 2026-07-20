---
name: curate
description: Curate a native Claude Code memory store — dedup and reconcile safe hygiene in place (git-versioned), and queue value-contradictions for review instead of auto-resolving them. This is lucid's default action. Args — (none)=current project, a store name, or --all. Triggers on "/lucid:curate", "curate memory", "clean up memory store", "tidy my memory", "dedup memory".
---

# lucid curate — safe-apply hygiene, queue contradictions

A local, manual analog of Anthropic's Managed-Agents "dreaming": read a native memory store,
tidy it, and version every change in git so nothing is ever lost.

**Two tiers of change, by risk:**
- **Safe hygiene** (merge exact/near duplicates, drop entries a newer one clearly supersedes
  *without conflict*, fix formatting, rebuild `MEMORY.md`) → **applied in place automatically.**
- **Contradictions** (two entries assert *different values for the same fact*) → **never
  auto-resolved.** They are queued to a review file and left untouched until `/lucid:resolve`.

**First**, read `$SKILL_DIR/../../reference/store-resolution.md` (store selector, `STORE`/`GITDIR`/`REVIEW`
paths, `GIT()` helper, safety rules) and `$SKILL_DIR/../../reference/classification.md` (SAFE vs
CONTRADICTION taxonomy + review-block format). Then, for each target store:

1. **Checkpoint.** Snapshot the current state before touching anything:
   ```bash
   GIT add -A && GIT commit -m "checkpoint: pre-lucid $(date +%F_%T)" || true
   ```
   (`|| true` because a clean tree has nothing to commit — that's fine.)

2. **Read the whole store.** Read every `.md` file in `$STORE`. Do not skim — you need the
   full set to spot cross-file duplication and contradictions.

3. **Classify** each issue as SAFE or CONTRADICTION per `reference/classification.md`.

4. **Apply SAFE changes in place** with Edit/Write on the files in `$STORE`: merge duplicates
   into the better-worded single fact, remove cleanly-superseded entries, fix frontmatter, and
   rebuild `MEMORY.md` so its index matches the files present. Never drop information that
   isn't preserved in a surviving entry.

5. **Commit the safe pass:**
   ```bash
   GIT add -A && GIT commit -m "lucid: safe curation $(date +%F)" || true
   ```

6. **Queue contradictions — do NOT edit the conflicting files.** Append one block **per fact**
   to `$REVIEW` using the block format in `reference/classification.md`.

7. **Report** to the user: how many safe changes were applied (with a one-line summary), and
   how many contradictions were queued. If any were queued, tell them to run
   `/lucid:resolve <name>` to decide. Point them at `/lucid:history <name>` to see the diff.
