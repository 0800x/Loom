#!/usr/bin/env python3
"""Turn Flutter JSON reporter output into named GitHub check annotations."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any


def _escape(value: str) -> str:
    return (
        value.replace("%", "%25")
        .replace("\r", "%0D")
        .replace("\n", "%0A")
        .replace(":", "%3A")
        .replace(",", "%2C")
    )


def summarize(path: Path) -> tuple[int, list[str]]:
    names: dict[Any, str] = {}
    details: dict[Any, list[str]] = {}
    failed: set[Any] = set()
    started = 0

    with path.open(encoding="utf-8", errors="replace") as stream:
        for line in stream:
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue
            kind = event.get("type")
            if kind == "testStart":
                started += 1
                test = event.get("test") or {}
                names[test.get("id")] = test.get("name", "<unnamed test>")
            elif kind in ("error", "print"):
                test_id = event.get("testID")
                if kind == "error":
                    failed.add(test_id)
                message = (
                    event.get("error")
                    if kind == "error"
                    else event.get("message")
                )
                if message:
                    details.setdefault(test_id, []).append(str(message))
                stack = event.get("stackTrace") if kind == "error" else None
                if stack:
                    details.setdefault(test_id, []).append(str(stack))
            elif kind == "testDone" and event.get("result") == "error":
                test_id = event.get("testID")
                failed.add(test_id)
                for key in ("error", "stackTrace"):
                    value = event.get(key)
                    if value:
                        details.setdefault(test_id, []).append(str(value))

    lines = [f"Flutter tests started: {started}", f"Flutter tests failed: {len(failed)}"]
    for test_id in sorted(failed, key=lambda value: (value is None, str(value))):
        text = " | ".join(part.replace("\n", " / ").strip() for part in details.get(test_id, []))
        line = f"FAILED TEST {test_id}: {names.get(test_id, '<unnamed>')}"
        if text:
            line += f" — {text}"
        lines.append(line[:3500])
    return len(failed), lines


def main() -> int:
    if len(sys.argv) != 2:
        print(f"usage: {Path(sys.argv[0]).name} REPORT.jsonl", file=sys.stderr)
        return 2

    failed_count, lines = summarize(Path(sys.argv[1]))
    for line in lines:
        print(line)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as stream:
            stream.write("\n".join(lines) + "\n")
    for line in lines[2:]:
        print(f"::error title=Flutter test failure::{_escape(line)}")
    return 1 if failed_count else 0


if __name__ == "__main__":
    raise SystemExit(main())
