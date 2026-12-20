#!/usr/bin/env python3
"""Put the files of the Microsoft Store version together in dist/store.

Usage:  python tools/make_store_folder.py <ScraggyTools.exe> <version, e.g. 3.1.0>

To try it on a PC with Developer Mode on (PowerShell):
    Add-AppxPackage -Register dist\\store\\AppxManifest.xml
    Get-AppxPackage ScraggyTools.StoreTest | Remove-AppxPackage
"""
import pathlib
import re
import shutil
import sys

if len(sys.argv) != 3 or not re.fullmatch(r"\d+\.\d+\.\d+", sys.argv[2]):
    sys.exit(__doc__)
root = pathlib.Path(__file__).resolve().parent.parent
out = root / "dist" / "store"
exe = pathlib.Path(sys.argv[1]).resolve()
if not exe.is_file() or out in exe.parents:      # checked before the old folder is deleted
    sys.exit(f"Not a usable exe (it must exist, outside {out}): {exe}")
if out.exists():
    shutil.rmtree(out)          # a test run leaves its Settings.ini here; it must never be packaged
(out / "Images").mkdir(parents=True)
for image in (root / "store" / "Images").glob("*.png"):
    shutil.copy(image, out / "Images")
shutil.copy(exe, out / "ScraggyTools.exe")
manifest = (root / "store" / "AppxManifest.xml").read_text(encoding="utf-8")
manifest, n = re.subn(r'(<Identity [^>]*Version=")[^"]*', rf"\g<1>{sys.argv[2]}.0", manifest)   # the Store wants x.y.z.0
if n != 1:
    sys.exit("store/AppxManifest.xml: no Identity version found")
(out / "AppxManifest.xml").write_text(manifest, encoding="utf-8")
print(out)
