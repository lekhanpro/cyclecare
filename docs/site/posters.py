#!/usr/bin/env python3
"""Cuts the stills drawn by posters.mjs into squares with a clear ground and encodes them. Needs Pillow 11.3+."""
import pathlib
import sys

from PIL import Image

SRC, OUT = pathlib.Path(sys.argv[1]), pathlib.Path(__file__).resolve().parent / "art"
H, U = 1000, 4.288
BOX = {"hero": (1.72, -.10, 1.2), "bloom": (0, 0, 1.0), "garden": (1.5, .10, 1.0)}   # centre in stage units, side in view heights
_cx, _side = map(float, (SRC / "flower.txt").read_text().split())
BOX["flower"] = ((_cx - 1100) / H * U, 0, _side * 1.12 / H)   # stands where the page put it
for (name, (x, y, side)) in BOX.items():
    for mode in ("light", "dark"):
        im = Image.open(SRC / f"{name}-{mode}.png").convert("RGBA")
        cx, cy, r = im.width / 2 + x / U * H, H / 2 - y / U * H, side * H / 2
        im = im.crop((round(cx - r), round(cy - r), round(cx + r), round(cy + r))).resize((1080, 1080), Image.LANCZOS)
        im.save(OUT / f"poster-{name}-{mode}.avif", quality=50, speed=3)
        im.save(OUT / f"poster-{name}-{mode}.webp", quality=30 if name == "garden" else 66, method=6)
print({p.name: p.stat().st_size for p in OUT.glob("poster-*")})
