#!/usr/bin/env python3
"""The app's wallpaper as pictures: lib/widgets/liquid_backdrop.dart, in the eight accents, light and dark.

    python3 docs/site/make_walls.py      writes docs/site/art/wall-NAME-MODE.avif

The same fields and folds as in GlassTokens. The folds are a little stronger than in the app, because a
website has far more empty page for them. Needs numpy and Pillow 11.3+.
"""
import colorsys
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = pathlib.Path(__file__).resolve().parent / "art"
ACCENTS = {"plum": "#793F58", "rose": "#BC667D", "lavender": "#8975AC", "ocean": "#537CA1",
           "mint": "#547C68", "peach": "#B98263", "berry": "#9B4D6C", "teal": "#4C837C"}
W, H = 1200, 750


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def hsl(c, turn=0, s=None, l=None):
    h, l0, s0 = colorsys.rgb_to_hls(*rgb(c))
    return colorsys.hls_to_rgb((h + turn / 360) % 1, l0 if l is None else l, s0 if s is None else s)


def lum(c):
    f = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c]
    return .2126 * f[0] + .7152 * f[1] + .0722 * f[2]


def light(c, turn, s, dark):
    l = .27 if dark else .80
    while (lum(hsl(c, turn, s, l)) > .046) if dark else (lum(hsl(c, turn, s, l)) < .66):
        l += -.005 if dark else .005
    return hsl(c, turn, s, l)


def paint(accent, dark):
    y, x = np.mgrid[0:H, 0:W].astype(float)
    img = np.ones((H, W, 3)) * rgb("#160e16" if dark else "#F9F4F4")
    fields = [((1.10, .10), .58, rgb("#221c30" if dark else "#E6E1F1"), .95),
              ((-.90, 1.05), .56, rgb("#2b1c24" if dark else "#F6E8DF"), .95),
              ((-.55, -1.10), .66, hsl(accent, 0, .40 if dark else .52, .19 if dark else .885), .95)]
    for (ax, ay), r, c, o in fields:
        d = np.hypot(x - (ax + 1) / 2 * W, y - (ay + 1) / 2 * H) / (r * W)
        a = np.interp(d, (0, .45, 1), (o, o * .55, 0))[..., None]
        img = img * (1 - a) + np.array(c) * a
    folds = [(.20, .05, .10, .20, 0, .46 if dark else .70, .85), (.36, .56, -.09, .22, -48, .40 if dark else .66, .80),
             (.86, .68, .12, .24, 34, .38 if dark else .80, .85), (1.02, 1.0, -.10, .16, -20, .38 if dark else .60, .6)]
    for a, b, swing, w, turn, sat, o in folds:
        t = np.linspace(0, 1, 160)[:, None]
        bez = lambda p: (1 - t) ** 3 * p[0] + 3 * (1 - t) ** 2 * t * p[1] + 3 * (1 - t) * t * t * p[2] + t ** 3 * p[3]
        S = np.array([W, H])
        up = bez(np.array([(-.1, a), (.35, a + swing), (.60, b - swing), (1.1, b)]) * S)
        dn = bez(np.array([(1.1, b + w), (.70, b + w * .4 - swing), (.30, a + w * 1.5 + swing), (-.1, a + w)]) * S)
        m = Image.new("L", (W, H), 0)
        ImageDraw.Draw(m).polygon([tuple(p) for p in np.vstack([up, dn])], fill=255)
        m = np.asarray(m.filter(ImageFilter.GaussianBlur(11)), float) / 255
        top = min(a, b) * H
        v = np.array([W * .35, w * 1.6 * H])
        g = np.clip(((x * v[0]) + (y - top) * v[1]) / (v @ v), 0, 1)
        k = (m * (1 - g * .82) * o)[..., None]
        img = img * (1 - k) + np.array(light(accent, turn, sat, dark)) * k
    noise = (np.random.default_rng(3).random((H, W, 1)) - .5) / 255
    return Image.fromarray(np.uint8(np.clip(img + noise, 0, 1) * 255 + .5))


for name, c in ACCENTS.items():
    for mode in ("light", "dark"):
        im = paint(c, mode == "dark")
        im.save(OUT / f"wall-{name}-{mode}.avif", quality=80, speed=4, subsampling="4:4:4")
        if name == "plum":
            im.save(OUT / f"wall-{name}-{mode}.webp", quality=82, method=6)
print({p.name: p.stat().st_size for p in sorted(OUT.glob("wall-*"))})
