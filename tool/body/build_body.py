"""Draw the woman of the pain map, front and back.

  python3 tool/body/build_body.py [preview.png]

She is the woman of `tool/symbols`: the same skin, hair and violet clothes, from
the same palette. Each shape is a list of points down the right half of a 200 x
430 page, as distances from the middle line; the left half is its mirror. Curves
run through the points. Writes lib/features/period_care/domain/body_art.g.dart,
which holds only absolute M, L, C and Z, the steps `BodyFigure` and the PDF read.
A preview needs rsvg-convert.
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tool/symbols'))
from palette import ALPHA, COLOURS  # noqa: E402

OUT = ROOT / 'lib/features/period_care/domain/body_art.g.dart'
MID, WIDTH, HEIGHT = 100, 200, 430


def n(v):
    return f'{v:.1f}'.rstrip('0').rstrip('.')


def curve(points, closed=True):
    """A smooth line through points. A point with a third value is a corner."""
    size = len(points)

    def at(i):
        return points[i % size] if closed else points[max(0, min(size - 1, i))]
    out = [f'M{n(points[0][0])} {n(points[0][1])}']
    for i in range(size if closed else size - 1):
        a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
        k = 6
        one = b[:2] if len(b) > 2 else (b[0] + (c[0] - a[0]) / k, b[1] + (c[1] - a[1]) / k)
        two = c[:2] if len(c) > 2 else (c[0] - (d[0] - b[0]) / k, c[1] - (d[1] - b[1]) / k)
        out.append('C' + ' '.join(map(n, (*one, *two, c[0], c[1]))))
    return ''.join(out) + ('Z' if closed else '')


def whole(half):
    """The half on the right, then its mirror, as one shape."""
    right = [(MID + x, *rest) for x, *rest in half]
    left = [(MID - x, *rest) for x, *rest in reversed(half) if x != 0]
    return curve(right + left)


def pair(points, closed=True):
    return [curve([(MID + s * x, *rest) for x, *rest in points], closed) for s in (1, -1)]


def oval(cx, cy, rx, ry):
    a, b = rx * .5523, ry * .5523
    return (f'M{n(cx+rx)} {n(cy)}C{n(cx+rx)} {n(cy+b)} {n(cx+a)} {n(cy+ry)} {n(cx)} {n(cy+ry)}'
            f'C{n(cx-a)} {n(cy+ry)} {n(cx-rx)} {n(cy+b)} {n(cx-rx)} {n(cy)}'
            f'C{n(cx-rx)} {n(cy-b)} {n(cx-a)} {n(cy-ry)} {n(cx)} {n(cy-ry)}'
            f'C{n(cx+a)} {n(cy-ry)} {n(cx+rx)} {n(cy-b)} {n(cx+rx)} {n(cy)}Z')


ARM = [(24, 91), (34, 92.4), (41.5, 98), (44.6, 109), (47, 128), (50, 150), (54, 172), (59, 196), (61.5, 210),
       (54.5, 211), (49, 195), (43, 173), (39, 151), (35, 128), (30, 112)]
HAND = [(54.8, 207), (61.2, 206), (65, 216), (66.5, 227), (64, 236), (60, 239), (57.5, 236), (57.5, 228),
        (54, 232), (52, 229), (53.6, 218)]
TORSO = [(0, 80), (8, 82), (20, 89), (32, 92), (37, 100), (34, 114), (31.5, 128), (27, 146), (24.5, 160),
         (27, 174), (33, 190), (35.5, 206), (34, 222), (0, 224)]
LEG = [(32, 212), (36.4, 230), (35, 256), (30.5, 284), (28.5, 302), (30, 320), (30.5, 338), (27, 362),
       (22.5, 388), (21.5, 398), (12.5, 398), (12, 386), (10, 360), (9, 336), (10.5, 316), (9, 300),
       (5, 270), (2.4, 240), (2, 222)]
FOOT = [(12.6, 392), (21.4, 392), (24.5, 403), (28, 412), (26, 418), (18, 419.5), (12.5, 416), (11.5, 406)]
HEEL = [(12.4, 390), (21.6, 390), (24.4, 404), (25, 413), (20, 418), (14, 418), (10.5, 413), (11, 404)]
NECK = [(0, 60), (9, 62), (9.2, 76), (12, 84), (0, 92)]
SHORTS = [(0, 190), (18, 189), (32.4, 187), (36.8, 204), (38.6, 224), (37, 243), (21, 247), (5, 246),
          (2.4, 236), (0, 232.5, 0)]
BAND = [(0, 187), (18, 186), (31.6, 183), (33.8, 190), (18, 193.4), (0, 194.4)]
TOP = [(0, 108), (10, 105), (17, 96), (20, 89.5, 0), (28, 91.5, 0), (30, 101), (34.6, 112), (32.5, 126),
       (30, 137), (15, 141), (0, 141.6)]
TOP_BACK = [(0, 112), (12, 108), (18, 97), (20, 89.5, 0), (28, 91.5, 0), (29, 103), (34.4, 114), (32.5, 126),
            (30, 137), (15, 139.6), (0, 140)]
HEM = [(0, 136.4), (15, 135.8), (31, 131.8), (30, 137), (15, 141), (0, 141.6)]
HAIR = [(0, 10), (13, 13), (22, 25), (23.5, 43), (24.5, 62), (28.5, 80), (17, 86), (0, 84)]
HAIR_BACK = [(0, 10), (13, 13), (22, 25), (23.5, 43), (24.5, 62), (28.5, 80), (16, 86.5), (0, 88)]
FACE = [(0, 20), (11, 23), (16.5, 34), (16.2, 48), (11.5, 61), (5, 67.5), (0, 68.8)]
FRINGE = [(100, 16), (112, 19), (118, 31), (117.6, 46), (113, 39), (106, 29.5), (102, 34), (93, 41), (82.4, 46),
          (82, 31), (88, 19)]

SHARED = [*(('skin', p) for p in pair(ARM)), *(('skin', p) for p in pair(HAND)), *(('skin', p) for p in pair(LEG))]
FRONT = [
    ('hair', whole(HAIR)), *SHARED, *(('skin', p) for p in pair(FOOT)),
    ('skin', whole(TORSO)), ('skin2', whole(NECK)),
    *(('l-skin2 1.3', p) for p in pair([(3.5, 95), (11, 93.4), (19, 94.6)], False)),
    ('skin2', oval(100, 172, 1.5, 2.4)),
    *(('l-skin2 1.5', p) for p in pair([(14.5, 305), (19, 308), (24, 305)], False)),
    ('cloth', whole(SHORTS)), ('cloth2', whole(BAND)),
    ('cloth', whole(TOP)), ('cloth2', whole(HEM)),
    ('skin', whole(FACE)), ('hair', curve(FRINGE)),
    *(('dark', p) for p in (oval(92.6, 47.5, 1.6, 2), oval(107.4, 47.5, 1.6, 2))),
    *(('blush', p) for p in (oval(90, 54, 2.6, 1.6), oval(110, 54, 2.6, 1.6))),
    ('l-skin2 1.4', curve([(100, 50), (101.4, 53.6), (99.6, 54.4)], False)),
    ('l-lip 1.8', curve([(96.4, 59.6), (100, 61.2), (103.6, 59.6)], False)),
]
BACK = [
    *SHARED, *(('skin', p) for p in pair(HEEL)), ('skin', whole(TORSO)),
    ('l-skin2 1.7', curve([(100, 143), (100, 162), (100, 181)], False)),
    *(('l-skin2 1.3', p) for p in pair([(8, 176), (9.4, 180), (8, 183.4)], False)),
    *(('l-skin2 1.5', p) for p in pair([(13, 303), (19, 301), (25.5, 303)], False)),
    ('cloth', whole(SHORTS)), ('cloth2', whole(BAND)),
    *(('l-cloth2 1.5', p) for p in pair([(3, 233), (12, 237.5), (24, 235)], False)),
    ('l-cloth2 1.5', curve([(100, 200), (100, 214), (100, 230)], False)),
    ('cloth', whole(TOP_BACK)), ('cloth2', whole(HEM)),
    ('hair', whole(HAIR_BACK)),
    ('l-hair2 1.5', curve([(99, 14), (95, 34), (93, 58), (90, 80)], False)),
    ('l-hair2 1.5', curve([(103, 15), (108, 36), (109, 58), (112, 79)], False)),
]


def dart(name, layers):
    return (f'const List<(String, String)> {name} = [\n'
            + ''.join(f"  ('{paint}', '{d}'),\n" for paint, d in layers) + '];\n')


def svg(layers, dx):
    out = []
    for paint, d in layers:
        cls, _, width = paint.partition(' ')
        out.append(f'<path d="{d}" fill="none" stroke="{COLOURS[cls[2:]]}" stroke-width="{width}" stroke-linecap="round"/>'
                   if width else f'<path d="{d}" fill="{COLOURS[cls]}"/>')
    return f'<g transform="translate({dx})">{"".join(out)}</g>'


used = {p.split()[0].removeprefix('l-') for p, _ in FRONT + BACK}
OUT.write_text(
    '// Generated by tool/body/build_body.py. Do not edit.\n'
    '// ignore_for_file: lines_longer_than_80_chars\n\n'
    '/// The page the woman is drawn on.\n'
    f'const double bodyWidth = {WIDTH}, bodyHeight = {HEIGHT};\n\n'
    '/// The colours she is painted with, shared with the symbols.\n'
    'const Map<String, int> bodyColours = {\n'
    + ''.join(f"  '{k}': 0xFF{v[1:]},\n" for k, v in COLOURS.items() if k in used) + '};\n\n'
    '/// A paint and a path each, back to front. `l-skin2 1.4` is a line 1.4 wide.\n'
    + dart('bodyFront', FRONT) + '\n' + dart('bodyBack', BACK))
print(OUT.name, OUT.stat().st_size // 1024, 'KB')

if len(sys.argv) > 1:
    page = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 {HEIGHT}" width="1000" height="{HEIGHT*2.5}">'
            f'<rect width="400" height="{HEIGHT}" fill="#FBF6F4"/>{svg(FRONT, 0)}{svg(BACK, 200)}</svg>')
    subprocess.run(['rsvg-convert', '-o', sys.argv[1]], input=page.encode(), check=True)
