#!/usr/bin/env python3
"""Brings the rendered pictures into the website. Needs Pillow 11.3+ (AVIF).

    python3 docs/site/import_art.py SOURCE [SOURCE ...]

Each SOURCE is a folder laid out as in PLAN.md section 12 (desk/, tall/, manifest.json, ...).
For every picture the first source that has it wins, so list finished art before stand-ins.
Writes docs/assets/art/ with a fingerprint in each name, and docs/site/art.json.
"""
import hashlib
import json
import pathlib
import shutil
import sys

SRC = pathlib.Path(__file__).resolve().parent
REPO = SRC.parent.parent
OUT = SRC.parent / "assets" / "art"
EXT = {".avif", ".webp", ".png"}

sources = [pathlib.Path(a) for a in sys.argv[1:]]
if not sources:
    sys.exit(__doc__)
found, manifest = {}, {}
for root in reversed(sources):
    m = root / "manifest.json"
    if m.exists():
        for k, v in json.loads(m.read_text()).items():
            if v is not None or k not in manifest:
                manifest[k] = v
    for p in sorted(root.rglob("*")):
        if p.suffix in EXT and "_" != p.name[0]:
            found[str(p.relative_to(root).with_suffix("")) + p.suffix] = p
for name in ("luna", "miso", "maple", "pip"):   # the companions, byte for byte
    found[f"{name}.webp"] = REPO / f"assets/pets/still/{name}.webp"

if OUT.exists():
    shutil.rmtree(OUT)
OUT.mkdir(parents=True)
files = {}
for key, p in sorted(found.items()):
    data = p.read_bytes()
    name = f"{key.replace('/', '-')[:-len(p.suffix)]}.{hashlib.sha256(data).hexdigest()[:8]}{p.suffix}"
    (OUT / name).write_bytes(data)
    files[key] = name
(SRC / "art.json").write_text(json.dumps({"manifest": manifest, "files": files}, indent=1) + "\n")
print(f"{len(files)} files, {sum(f.stat().st_size for f in OUT.iterdir()) // 1024} KB")
