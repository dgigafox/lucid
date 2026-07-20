# Changelog

All notable changes to the **lucid** skill are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-07-20

Scheduled curation now runs reliably on a laptop **and actually applies changes**. The
headless pass previously never fired (the Mac was asleep at the trigger time) and, once that
was fixed, still couldn't write native memory (Claude Code protects `~/.claude`). Both are
resolved.

### Changed

- **Reliable trigger** — the launchd job now uses `StartInterval` (hourly heartbeat) +
  `RunAtLoad` with an elapsed-time gate in the wrapper, instead of `StartCalendarInterval`
  (which silently never fired on a sleeping laptop — observed `runs = 0` for weeks). It runs
  when the Mac is turned on or while it's on, once the cadence has elapsed; progress is tracked
  by a persisted epoch stamp that survives sleep and reboots.
- **`schedule` cadence is `daily` or `weekly` only** (no time-of-day). Bare `/lucid schedule`
  prompts for the cadence via `AskUserQuestion`; any other phrase is declined with the
  supported options.

### Added

- **`/lucid emit`** — a read-only, headless analog of curate that prints a change-set wrapped
  in `<<<LUCID_CHANGESET_V1 … >>>` sentinels instead of editing anything.
- **`scripts/lucid_apply.py`** — applies an emitted change-set with plain Python file ops + git
  (checkpoint, write/delete, safe-curation commit, contradictions appended to the review queue
  deduped by fact; path-traversal and store-path validation). Claude Code's Edit/Write tools
  cannot modify `~/.claude` (protected config dir — the "modify config files" gate isn't
  bypassed even by `--dangerously-skip-permissions`), so the scheduled run splits roles: Claude
  analyzes and *emits*, Python *applies*. Unattended curation now actually writes to native
  memory — no dangerous mode, fully git-checkpointed and reversible.

### Fixed

- **Scoped allowlist** — removed `Write()` allow/deny rules that Claude Code ignores (it matches
  all file-editing tools through `Edit(path)`), and corrected the `Edit()` rule paths that
  rendered with a triple slash (`///Users/…`) and matched nothing.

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

[0.2.0]: https://github.com/dgigafox/lucid/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/dgigafox/lucid/releases/tag/v0.1.0
