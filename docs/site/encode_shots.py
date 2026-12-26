#!/usr/bin/env python3
"""Encodes app screenshots for the website. Needs Pillow 11.3+ (AVIF).

Put captures in docs/site/shots/ as NAME-light.webp and NAME-dark.webp (PNG
also works), 780x1688, then run this and build.py. Until a slot is filled, the
matching README screenshot is cropped to one phone screen instead.
"""
import pathlib
from PIL import Image

SRC = pathlib.Path(__file__).resolve().parent
SLOTS = SRC / "shots"
OLD = SRC.parent / "screenshots"
OUT = SRC.parent / "assets" / "shots"
RATIO = 1688 / 780
WIDTHS = (360, 540, 720)

# Slot name: README screenshot to fall back to. None: leave the slot empty.
NAMES = {
    "home": "home", "calendar": "calendar", "log": "log", "insights": "insights",
    "report": "cycle-review", "pregnancy": "pregnancy",
    "partner-owner": None, "partner-today": None, "garden": None,
    # Home page only, light.
    "first": None, "conceive": None, "pregnant": None, "birth": None, "perimenopause": None,
}


def source(name, theme):
    for ext in ("webp", "png"):
        p = SLOTS / f"{name}-{theme}.{ext}"
        if p.exists():
            return p
    old = NAMES[name]
    p = OLD / f"{old}{'-dark' if theme == 'dark' else ''}.png"
    return p if old and p.exists() else None


OUT.mkdir(parents=True, exist_ok=True)
for f in OUT.glob("*.*"):
    f.unlink()
for name in NAMES:
    for theme in ("light", "dark"):
        src = source(name, theme)
        if not src:
            print(f"{name}-{theme}: empty")
            continue
        im = Image.open(src).convert("RGB")
        im = im.crop((0, 0, im.width, min(im.height, round(im.width * RATIO))))
        size = 0
        for w in WIDTHS:
            small = im.resize((w, round(w * RATIO)), Image.LANCZOS)
            for ext, opts in (("avif", dict(quality=58, speed=7)), ("webp", dict(quality=80, method=6))):
                p = OUT / f"{name}-{theme}-{w}.{ext}"
                small.save(p, **opts)
                size += p.stat().st_size
        print(f"{name}-{theme}: {src.relative_to(SRC.parent)}, {size // 1024} KB in all sizes")
