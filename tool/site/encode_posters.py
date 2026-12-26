#!/usr/bin/env python3
"""Encodes build/posters/*.png into docs/site/media/ as AVIF and WebP. Needs Pillow."""
import concurrent.futures
import pathlib

from PIL import Image

REPO = pathlib.Path(__file__).resolve().parents[2]


def encode(job):
    f, w = job
    small = Image.open(f).convert("RGBA").resize((w, w), Image.LANCZOS)
    out = REPO / f"docs/site/media/still-{f.stem}-{w}"
    small.save(out.with_suffix(".avif"), quality=58, speed=7)
    small.save(out.with_suffix(".webp"), quality=78, method=4)
    return f"{out.name} {out.with_suffix('.avif').stat().st_size // 1024} KB"


if __name__ == "__main__":
    jobs = [(f, w) for f in sorted((REPO / "build/posters").glob("*.png")) for w in (500, 900, 1500)]
    with concurrent.futures.ProcessPoolExecutor(3) as pool:
        print("\n".join(pool.map(encode, jobs)))
