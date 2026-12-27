#!/usr/bin/env python3
"""Encodes the app's screens for the website. Needs Pillow 11.3+ (AVIF).

    python3 docs/site/encode_shots.py [folder with NEW captures named web-NAME-MODE.png]

Reads docs/site/shots/NAME-{light,dark}.webp and writes docs/assets/shots/.
"""
import pathlib
import sys

from PIL import Image

SRC = pathlib.Path(__file__).resolve().parent
SLOTS = SRC / "shots"
OUT = SRC.parent / "assets" / "shots"
RATIO = 1688 / 780
WIDTHS = (360, 540, 780)
CROPS = {"trend-card": ("trend", (34, 1034, 747, 1500))}   # one card out of a screen
AVIF, WEBP = dict(quality=60, speed=6), dict(quality=78, method=6)

if len(sys.argv) > 1:
    for p in pathlib.Path(sys.argv[1]).glob("web-*.png"):
        Image.open(p).convert("RGB").save(SLOTS / f"{p.stem[4:]}.webp", quality=93, method=6)

OUT.mkdir(parents=True, exist_ok=True)
for f in OUT.glob("*.*"):
    f.unlink()
total = 0
for p in sorted(SLOTS.glob("*.webp")):
    im = Image.open(p).convert("RGB")
    name, theme = p.stem.rsplit("-", 1)
    assert im.size == (780, 1688), f"{p.name} is {im.size}, not 780 x 1688"
    for w in WIDTHS:
        small = im.resize((w, round(w * RATIO)), Image.LANCZOS)
        small.save(OUT / f"{name}-{theme}-{w}.avif", **AVIF)
        if w == 540:
            small.save(OUT / f"{name}-{theme}-{w}.webp", **WEBP)
    for crop, (whole, box) in CROPS.items():
        if whole == name:
            im.crop(box).save(OUT / f"{crop}-{theme}.avif", **AVIF)
            im.crop(box).save(OUT / f"{crop}-{theme}.webp", **WEBP)
size = sum(f.stat().st_size for f in OUT.glob("*.*"))
print(f"{len(list(OUT.glob('*.*')))} files, {size // 1024} KB")
