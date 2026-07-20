#!/usr/bin/env python3
"""Lucid notifier — scan the review queue for [PENDING] contradictions.

Shared by two surfaces:
  --format session : JSON for a SessionStart hook. `systemMessage` is shown to
                     the user; `additionalContext` (pending case only) is injected
                     into Claude's context so /lucid:resolve can act on it.
  --format badge   : compact "🌙 N" for a statusline segment (silent when clear).
Prints nothing when there is nothing pending. Portable: no hardcoded paths.
"""
import json
import sys
from pathlib import Path

REVIEW_DIR = Path.home() / ".claude" / "lucid" / "review"


def count_pending():
    """Return (total_pending, [(store_name, count), ...])."""
    total = 0
    stores = []
    if REVIEW_DIR.exists():
        for rf in sorted(REVIEW_DIR.glob("*.md")):
            try:
                n = rf.read_text(encoding="utf-8", errors="replace").count("[PENDING]")
            except Exception:
                n = 0
            if n:
                stores.append((rf.stem.split("-")[-1], n))
                total += n
    return total, stores


def main():
    fmt = "session"
    if "--format" in sys.argv:
        i = sys.argv.index("--format")
        if i + 1 < len(sys.argv):
            fmt = sys.argv[i + 1]

    total, stores = count_pending()

    if fmt == "badge":  # statusline segment: plain text, silent when clear
        if total:
            print(f"🌙 {total}")
        return

    # session format: JSON so the SessionStart hook can surface a user-visible note.
    if total == 0:
        return  # nothing pending -> print nothing

    lines = [f"- {name}: {n} pending → `/lucid:resolve {name}`" for name, n in stores]
    block = (
        "## 🌙 Lucid — contradictions awaiting your review\n"
        f"{total} queued across {len(stores)} store(s):\n" + "\n".join(lines)
    )
    print(json.dumps({
        "systemMessage": f"🌙 Lucid — {total} contradiction(s) awaiting review (/lucid:resolve)",
        "hookSpecificOutput": {
            "hookEventName": "SessionStart",
            "additionalContext": block,
        },
    }))


if __name__ == "__main__":
    main()
