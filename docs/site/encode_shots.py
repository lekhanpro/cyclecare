#!/usr/bin/env python3
"""Encodes the app's screens and cut-outs for the website. Needs Pillow 11.3+ (AVIF).

    python3 docs/site/encode_shots.py [folder with NEW captures named web-NAME-MODE.png] [--all]

Reads docs/site/shots (see index.json there) and writes docs/assets/shots:
  NAME-MODE-{360,540,780}.avif and NAME-MODE-540.webp, the screens;
  cut/NAME-MODE.avif at 3x and cut/NAME-MODE.webp at 2x, cut-outs on transparent ground;
  symbols/NAME-MODE.svg, as they are.
Only what is newer than its result is encoded again. --all encodes everything.
"""
import os
import pathlib
import shutil
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

SRC = pathlib.Path(__file__).resolve().parent
SLOTS = SRC / "shots"
OUT = SRC.parent / "assets" / "shots"
RATIO = 1688 / 780
WIDTHS = (360, 540, 780)
CROPS = {"trend-card": ("trend", (34, 1034, 747, 1500))}   # one card out of a screen
AVIF, WEBP = dict(quality=60, speed=6), dict(quality=78, method=6)


def outputs(p):
    """What one source picture becomes."""
    if p.parent.name == "cut":
        return [OUT / "cut" / f"{p.stem}.avif", OUT / "cut" / f"{p.stem}.webp"]
    if p.suffix == ".svg":
        return [OUT / "symbols" / p.name]
    name, theme = p.stem.rsplit("-", 1)
    crops = [OUT / f"{c}-{theme}.{e}" for c, (whole, _) in CROPS.items() if whole == name for e in ("avif", "webp")]
    return [OUT / f"{p.stem}-{w}.avif" for w in WIDTHS] + [OUT / f"{p.stem}-540.webp"] + crops


def encode(p):
    for f in outputs(p):
        f.parent.mkdir(parents=True, exist_ok=True)
    if p.suffix == ".svg":
        shutil.copyfile(p, outputs(p)[0])
        return
    if p.parent.name == "cut":
        im = Image.open(p).convert("RGBA")
        im.save(outputs(p)[0], **AVIF)
        im.resize((round(im.width * 2 / 3), round(im.height * 2 / 3)), Image.LANCZOS).save(outputs(p)[1], quality=70, alpha_quality=80, method=6)
        return
    im = Image.open(p).convert("RGB")
    name, theme = p.stem.rsplit("-", 1)
    assert im.size == (780, 1688), f"{p.name} is {im.size}, not 780 x 1688"
    for w in WIDTHS:
        small = im.resize((w, round(w * RATIO)), Image.LANCZOS)
        small.save(OUT / f"{p.stem}-{w}.avif", **AVIF)
        if w == 540:
            small.save(OUT / f"{p.stem}-{w}.webp", **WEBP)
    for crop, (whole, box) in CROPS.items():
        if whole == name:
            im.crop(box).save(OUT / f"{crop}-{theme}.avif", **AVIF)
            im.crop(box).save(OUT / f"{crop}-{theme}.webp", **WEBP)


def stale(p):
    return any(not f.exists() or f.stat().st_mtime < p.stat().st_mtime for f in outputs(p))


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--all"]
    if args:
        for p in pathlib.Path(args[0]).glob("web-*.png"):
            Image.open(p).convert("RGB").save(SLOTS / f"{p.stem[4:]}.webp", quality=93, method=6)
    sources = sorted([*SLOTS.glob("*.webp"), *SLOTS.glob("cut/*.webp"), *SLOTS.glob("symbols/*.svg")])
    todo = [p for p in sources if "--all" in sys.argv or stale(p)]
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 2) // 2)) as pool:
        list(pool.map(encode, todo))
    keep = {f for p in sources for f in outputs(p)}
    for f in OUT.rglob("*.*"):
        if f not in keep:
            f.unlink()
    size = sum(f.stat().st_size for f in keep)
    print(f"{len(todo)} encoded, {len(keep)} files, {size // 1024} KB")
