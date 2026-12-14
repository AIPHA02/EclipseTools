#!/usr/bin/env python3
"""Flatten each edition (PokemmoTools.ahk, PokemmoTools-NoMedia.ahk) and its #Include files into one script in dist/.

Ahk2Exe follows #Include by itself, so compiling the root PokemmoTools.ahk works as is.
This single file is for people who just want one file to run or compile.

Usage:  python tools/bundle.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INCLUDE = re.compile(r'^#Include\s+(\S+)', re.MULTILINE)


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8-sig")


def bundle(name: str) -> None:
    root = read(ROOT / name)

    def expand(match: re.Match) -> str:
        rel = match.group(1).replace("\\", "/")
        body = read(ROOT / rel).strip("\n")
        return f"; ===== {rel} =====\n{body}\n"

    flat = INCLUDE.sub(expand, root)
    # the bundle lives in dist/, so the icon path must point one folder up for Ahk2Exe
    flat = flat.replace(";@Ahk2Exe-SetMainIcon assets\\icon.ico", ";@Ahk2Exe-SetMainIcon ..\\assets\\icon.ico")
    out = ROOT / "dist" / name
    out.parent.mkdir(exist_ok=True)
    out.write_text(flat, encoding="utf-8-sig", newline="\n")
    print(f"{out.relative_to(ROOT)}: {len(flat):,} characters")


def main() -> None:
    for name in ("PokemmoTools.ahk", "PokemmoTools-NoMedia.ahk"):
        bundle(name)


if __name__ == "__main__":
    main()
