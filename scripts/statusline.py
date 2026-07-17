#!/usr/bin/env python3
"""Claude Code statusline — "model · dir (branch) · 🌙 N".

Reads the statusline JSON payload on stdin (fields are best-effort; degrades
gracefully if absent). The lucid badge segment reuses lucid_pending.count_pending.
Portable: no hardcoded paths.
"""
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
try:
    from lucid_pending import count_pending
except Exception:
    def count_pending():
        return 0, []


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        data = {}

    model = (data.get("model") or {}).get("display_name") or "claude"
    ws = data.get("workspace") or {}
    cwd = ws.get("current_dir") or data.get("cwd") or os.getcwd()

    seg = os.path.basename(cwd.rstrip("/")) or cwd
    try:
        br = subprocess.run(
            ["git", "-C", cwd, "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True, text=True, timeout=2,
        )
        if br.returncode == 0 and br.stdout.strip():
            seg += f" ({br.stdout.strip()})"
    except Exception:
        pass

    line = f"{model} · {seg}"
    total, _ = count_pending()
    if total:
        line += f" · 🌙 {total}"
    print(line)


if __name__ == "__main__":
    main()
