#!/usr/bin/env python3
"""Put the files of the Microsoft Store version together in dist/store, and optionally pack them into an .msix.

Usage:  python tools/make_store_folder.py <EclipseTools.exe> [version] [--pack]

version  x.y.z (a leading "v" is fine); the package gets x.y.z.0 (the Store keeps the last number for itself).
         Left out on GitHub Actions: a tag build v1.2.3 gives 1.2.3.0, any other build 0.0.<run number>.0 (0.1.x.0 after run 65535),
         which is always lower than a real release, so a release installs over a test build.
--pack   also pack dist/store into dist/EclipseTools-<version>.msix with makeappx.exe from the Windows SDK
         (set MAKEAPPX to its path to choose one).

Identity: the environment variables STORE_IDENTITY_NAME, STORE_PUBLISHER, STORE_PUBLISHER_DISPLAY_NAME
(from Partner Center > Product identity) and STORE_DISPLAY_NAME (the reserved app name; Partner Center refuses
a package whose name isn't one of them) replace the test values in store/AppxManifest.xml. All four or none:
with none set, the test identity stays.

To try the folder on a PC with Developer Mode on (PowerShell):
    Add-AppxPackage -Register dist\\store\\AppxManifest.xml
    Get-AppxPackage EclipseTools.StoreTest | Remove-AppxPackage
"""
import argparse
import hashlib
import os
import pathlib
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile
from xml.sax.saxutils import escape, quoteattr

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "dist" / "store"
NS = {"m": "http://schemas.microsoft.com/appx/manifest/foundation/windows10"}


def package_version(given):
    """x.y.z.0 from a version or tag name, or from the GitHub Actions run when none is given."""
    if given is None:
        if not os.environ.get("GITHUB_ACTIONS"):
            sys.exit("Give a version (x.y.z); it can only be worked out on GitHub Actions.")
        ref = os.environ.get("GITHUB_REF", "")
        given = ref.removeprefix("refs/tags/") if ref.startswith("refs/tags/") else ""
        if not re.fullmatch(r"v?\d+\.\d+\.\d+", given):     # branch, manual run or a tag like 3.1.0-beta
            run = int(os.environ["GITHUB_RUN_NUMBER"])
            return f"0.{run // 65536}.{run % 65536}.0"    # each part of a package version is at most 65535
    m = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", given)
    if not m or any(int(part) > 65535 for part in m.groups()):
        sys.exit(f"Not a usable version (x.y.z, each number 0-65535): {given}")
    return ".".join(str(int(part)) for part in m.groups()) + ".0"


def identity():
    """The Partner Center identity from the environment, or None for the test identity."""
    keys = ("STORE_IDENTITY_NAME", "STORE_PUBLISHER", "STORE_PUBLISHER_DISPLAY_NAME", "STORE_DISPLAY_NAME")
    values = [os.environ.get(key, "").strip() for key in keys]
    if not any(values):
        return None
    if not all(values):
        sys.exit("Set all four of " + ", ".join(keys) + " or none of them.")
    name, publisher, display, app_name = values
    if not re.fullmatch(r"[-.A-Za-z0-9]{3,50}", name):
        sys.exit(f"STORE_IDENTITY_NAME is not a package name (3-50 letters, digits, . and -): {name}")
    if not publisher.startswith("CN=") or len(publisher) > 8192 or re.search(r"[\x00-\x1f]", publisher):
        sys.exit(f"STORE_PUBLISHER should look like CN=XXXXXXXX-XXXX-...: {publisher}")
    for key, value in (("STORE_PUBLISHER_DISPLAY_NAME", display), ("STORE_DISPLAY_NAME", app_name)):
        if len(value) > 256 or re.search(r"[\x00-\x1f]", value):
            sys.exit(f"{key} is too long or contains control characters")
    return name, publisher, display, app_name


def fill_manifest(text, version, ident):
    def replace(pattern, value, what):
        nonlocal text
        text, n = re.subn(pattern, lambda m: m.group(1) + value + m.group(2), text, count=1)
        if n != 1:
            sys.exit(f"store/AppxManifest.xml: {what} not found")

    replace(r'(<Identity [^>]*\bVersion=)"[^"]*"()', quoteattr(version), "Identity Version")
    if ident:
        name, publisher, display, app_name = ident
        replace(r'(<Identity [^>]*\bName=)"[^"]*"()', quoteattr(name), "Identity Name")
        replace(r'(<Identity [^>]*\bPublisher=)"[^"]*"()', quoteattr(publisher), "Identity Publisher")
        replace(r"(<PublisherDisplayName>)[^<]*(</PublisherDisplayName>)", escape(display), "PublisherDisplayName")
        replace(r"(<DisplayName>)[^<]*(</DisplayName>)", escape(app_name), "Properties DisplayName")
        replace(r'(<uap:VisualElements [^>]*\bDisplayName=)"[^"]*"()', quoteattr(app_name), "VisualElements DisplayName")
        replace(r'(<uap:DefaultTile [^>]*\bShortName=)"[^"]*"()', quoteattr(app_name), "DefaultTile ShortName")
        replace(r'(<desktop:StartupTask [^>]*\bDisplayName=)"[^"]*"()', quoteattr(app_name), "StartupTask DisplayName")
    # Prove the result is still a manifest with exactly the values meant.
    tree = ET.fromstring(text.encode("utf-8"))
    got = tree.find("m:Identity", NS)
    uap = "{http://schemas.microsoft.com/appx/manifest/uap/windows10}"
    visual = tree.find(f"m:Applications/m:Application/{uap}VisualElements", NS)
    values = (got.get("Name"), got.get("Publisher"), tree.findtext("m:Properties/m:PublisherDisplayName", None, NS),
              tree.findtext("m:Properties/m:DisplayName", None, NS))
    if ident and (visual.get("DisplayName") != ident[3] or visual.find(f"{uap}DefaultTile").get("ShortName") != ident[3]):
        sys.exit("store/AppxManifest.xml: the app name didn't land in VisualElements and DefaultTile")
    if got.get("Version") != version or (ident and values != ident):
        sys.exit(f"store/AppxManifest.xml: the filled-in manifest reads back as {values}, version {got.get('Version')}")
    return text


def find_makeappx():
    if os.environ.get("MAKEAPPX"):
        return os.environ["MAKEAPPX"]
    found = shutil.which("makeappx")
    if found:
        return found
    kits = pathlib.Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Windows Kits" / "10" / "bin"
    candidates = [p for p in kits.glob("*/x64/makeappx.exe") if re.fullmatch(r"[\d.]+", p.parent.parent.name)]
    if not candidates:
        sys.exit(f"makeappx.exe not found (no Windows SDK under {kits}); set MAKEAPPX to its path")
    # newest SDK by version number, not by text (10.0.9 < 10.0.10)
    return str(max(candidates, key=lambda p: tuple(int(x) for x in p.parent.parent.name.split("."))))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("exe", type=pathlib.Path)
    parser.add_argument("version", nargs="?")
    parser.add_argument("--pack", action="store_true")
    args = parser.parse_args()

    version = package_version(args.version)
    ident = identity()
    exe = args.exe.resolve()
    if not exe.is_file() or OUT in exe.parents:      # checked before the old folder is deleted
        sys.exit(f"Not a usable exe (it must exist, outside {OUT}): {exe}")
    manifest = fill_manifest((ROOT / "store" / "AppxManifest.xml").read_text(encoding="utf-8"), version, ident)

    if OUT.exists():
        shutil.rmtree(OUT)          # a test run leaves its Settings.ini here; it must never be packaged
    (OUT / "Images").mkdir(parents=True)
    for image in (ROOT / "store" / "Images").glob("*.png"):
        shutil.copy(image, OUT / "Images")
    shutil.copy(exe, OUT / "EclipseTools.exe")
    (OUT / "AppxManifest.xml").write_text(manifest, encoding="utf-8")
    print(f"{OUT}  ({ident[0] if ident else 'test identity'}, version {version})")

    if args.pack:
        msix = OUT.parent / f"EclipseTools-{version}.msix"
        makeappx = find_makeappx()
        print(f"Packing with {makeappx}")
        try:
            subprocess.run([makeappx, "pack", "/d", str(OUT), "/p", str(msix), "/o"], check=True)
            check_package(msix, exe)
        except BaseException:
            msix.unlink(missing_ok=True)      # a refused package must never be uploaded
            raise
        print(msix)


def check_package(msix, exe):
    """The .msix must hold exactly the folder's files (no stray Settings.ini), with the exe unchanged."""
    with zipfile.ZipFile(msix) as z:
        packed = {n for n in z.namelist() if n not in ("AppxBlockMap.xml", "[Content_Types].xml", "AppxSignature.p7x")}
        wanted = {p.relative_to(OUT).as_posix() for p in OUT.rglob("*") if p.is_file()}
        if packed != wanted:
            sys.exit(f"{msix.name}: files differ from dist/store: {sorted(packed ^ wanted)}")
        if hashlib.sha256(z.read("EclipseTools.exe")).digest() != hashlib.sha256(exe.read_bytes()).digest():
            sys.exit(f"{msix.name}: the packed exe differs from {exe}")


if __name__ == "__main__":
    main()
