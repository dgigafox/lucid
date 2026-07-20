# Classifying issues: SAFE vs CONTRADICTION (shared by curate + emit; block format also used by resolve)

## Classify each issue you find

- **SAFE**: exact/near-duplicate facts; an entry a newer one plainly supersedes with no
  conflicting claim; stale phrasing; malformed frontmatter; a missing/outdated `MEMORY.md`.
- **CONTRADICTION**: two entries make **incompatible claims about the same fact** (differing
  values, a reversed decision, a changed config). **When unsure whether two entries truly
  conflict, treat it as a CONTRADICTION** — over-flagging is cheap; a silent wrong merge is not.

## Review-queue block format

Queue contradictions — do **NOT** edit the conflicting files. One block **per fact** — a fact
may have two *or more* conflicting entries, so list every one. Append to `$REVIEW` using this
block format (create the file with a header if absent):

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
