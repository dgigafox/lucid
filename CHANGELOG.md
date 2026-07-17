# Changelog

All notable changes to the **lucid** skill are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-07-18

Initial release — a local, manual analog of "dreaming" that curates native Claude Code
memory stores, versioning every change in git so nothing is ever lost.

### Added

- **Curate** (`/lucid`, `/lucid <name>`, `/lucid --all`) — reads a memory store, applies
  safe hygiene in place (merge duplicates, drop cleanly-superseded entries, fix frontmatter,
  rebuild `MEMORY.md`) and queues value-contradictions for review instead of auto-resolving.
- **Resolve** (`/lucid resolve [<name>]`) — presents queued contradictions through an
  `AskUserQuestion` picker with side-by-side previews; the user chooses the surviving value.
- **N-way contradictions** — a contradiction is keyed on the *fact*, not a pair of values.
  The queue lists every conflicting entry; resolve re-scans the live store before presenting
  (folding in values that arrived after queueing, dropping deleted ones), shows the newest 3
  distinct values, and carries any overflow through the "Chat about this" slot so nothing is
  hidden. Applying a choice removes every other entry for that fact.
- **History & restore** (`/lucid history`, `/lucid restore`) — inspect the per-store lucid
  git history and roll a store back to any snapshot.
- **Setup** (`/lucid setup`) — generates the scoped permission allowlist and runtime dirs
  under `~/.claude/lucid/`.
- **Scheduling** (`/lucid schedule [weekly|daily]`, `schedule-status`, `unschedule`) — an
  idempotent launchd job that runs a headless curate pass under the scoped allowlist; resolve
  always stays manual.
- **`--model` for scheduled runs** — `/lucid schedule … --model <name>` pins the model for
  the unattended pass only (stored as `LUCID_MODEL` in the launchd plist); interactive runs
  use the current session model.
- **Notifier surfaces** — a `SessionStart` hook that surfaces pending contradictions via a
  user-visible `systemMessage` (silent when the queue is clear), and a statusline badge
  (`🌙 N`).
- **Git-versioned, reversible** — every store gets its own bare repo under
  `~/.claude/lucid/git/`; each run checkpoints before mutating.

[0.1.0]: https://keepachangelog.com/en/1.1.0/
