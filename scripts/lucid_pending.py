#!/usr/bin/env python3
"""Lucid notifier — scan the review queue for [PENDING] contradictions.

Shared by two surfaces:
  --format session : multi-line block for a SessionStart hook (injected into context)
  --format badge   : compact "🌙 N" for a statusline segment
Prints nothing when there is nothing pending. Portable: no hardcoded paths.
"""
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
    if total == 0:
        return  # nothing pending -> print nothing

    if fmt == "badge":
        print(f"🌙 {total}")
    else:  # session
        lines = [f"- {name}: {n} pending → `/lucid resolve {name}`" for name, n in stores]
        print(
            "## 🌙 Lucid — contradictions awaiting your review\n"
            f"{total} queued across {len(stores)} store(s):\n" + "\n".join(lines)
        )


if __name__ == "__main__":
    main()
