#!/usr/bin/env python3
"""Check that src/embedded/*.ahk still match the files in assets/.

Decodes every base64 function that tools/embed_assets.py writes and compares it byte for byte
with its asset. Fails when an asset changed without re-running embed_assets.py (or the other way round).

Usage:  python tools/check_embedded.py
"""
from __future__ import annotations

import base64
import re
import sys
from pathlib import Path

from embed_assets import ASSETS, OUT, TARGETS


def decoded(text: str, name: str) -> bytes | None:
    """The bytes of one generated function, or None if it is missing or says "nothing built in"."""
    m = re.search(rf'^{name}\(\) \{{\n(.*?)^\}}', text, re.M | re.S)
    if not m:
        return None
    return base64.b64decode("".join(re.findall(r'^\s*s \.= "([^"]*)"', m.group(1), re.M)))


def main() -> int:
    problems = []
    for filename, items in TARGETS:
        path = OUT / filename
        text = path.read_text(encoding="utf-8") if path.exists() else ""
        for name, rel in items:
            asset = ASSETS / rel
            got = decoded(text, name)
            if not asset.exists():
                if got is not None:
                    problems.append(f"{filename}: {name} has data but assets/{rel} is missing")
                continue
            if got is None:
                problems.append(f"{filename}: {name} is missing or empty (assets/{rel} exists)")
            elif got != asset.read_bytes():
                problems.append(f"{filename}: {name} differs from assets/{rel}")
            else:
                print(f"{filename}: {name} = assets/{rel} ({len(got):,} bytes)")
    if problems:
        print("FAILED (run python tools/embed_assets.py):")
        for p in problems:
            print("  -", p)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
