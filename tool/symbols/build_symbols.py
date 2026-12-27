"""Compile tool/symbols/svg into lib/core/theme/app_symbols.g.dart.

  python3 tool/symbols/build_symbols.py [--check]

Sources are 48 x 48, use path, circle, ellipse, rect and nothing else, and paint
only by a class from palette.py: `skin` fills, `l-skin` strokes with its
stroke-width. data-disc on the root names the disc behind. Everything is turned
into absolute move, line, cubic and close here, so the app only has to read
numbers. The disc clips the drawing, for bodies that run off it. Objects and faces
have to fit inside it whole. Standard library only.
"""
import json
import math
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from palette import ALPHA, COLOURS, DISC

ROOT = Path(__file__).resolve().parents[2]
SRC, OUT = ROOT / 'tool/symbols/svg', ROOT / 'lib/core/theme/app_symbols.g.dart'
LOG_OUT = ROOT / 'lib/features/tracking/domain/log_symbols.g.dart'
NEEDS = dict(M=2, L=2, H=1, V=1, C=6, S=4, Q=4, T=2, A=7, Z=0)
K = 0.5522847498


def arc(x1, y1, rx, ry, turn, large, sweep, x2, y2):
    """An SVG arc as cubics (SVG 1.1 appendix F.6)."""
    if (x1, y1) == (x2, y2):
        return []
    if not rx or not ry:
        return [('L', x2, y2)]
    rx, ry, a = abs(rx), abs(ry), math.radians(turn)
    c, s = math.cos(a), math.sin(a)
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    px, py = c * dx + s * dy, -s * dx + c * dy
    grow = px * px / rx**2 + py * py / ry**2
    if grow > 1:
        rx, ry = rx * math.sqrt(grow), ry * math.sqrt(grow)
    top = max(0, rx**2 * ry**2 - rx**2 * py**2 - ry**2 * px**2)
    k = math.sqrt(top / (rx**2 * py**2 + ry**2 * px**2)) * (-1 if large == sweep else 1)
    qx, qy = k * rx * py / ry, -k * ry * px / rx
    cx, cy = c * qx - s * qy + (x1 + x2) / 2, s * qx + c * qy + (y1 + y2) / 2
    start = math.atan2((py - qy) / ry, (px - qx) / rx)
    span = math.atan2((-py - qy) / ry, (-px - qx) / rx) - start
    if sweep and span < 0:
        span += 2 * math.pi
    if not sweep and span > 0:
        span -= 2 * math.pi
    n = max(1, math.ceil(abs(span) / (math.pi / 2) - 1e-9))
    step = span / n
    t = 4 / 3 * math.tan(step / 4)

    def at(x, y):
        return cx + c * rx * x - s * ry * y, cy + s * rx * x + c * ry * y
    out = []
    for i in range(n):
        u, v = start + i * step, start + (i + 1) * step
        out.append(('C', *at(math.cos(u) - t * math.sin(u), math.sin(u) + t * math.cos(u)),
                    *at(math.cos(v) + t * math.sin(v), math.sin(v) - t * math.cos(v)),
                    *at(math.cos(v), math.sin(v))))
    return out


def numbers(text):
    """Numbers of a path, with an arc's flags split even when run together."""
    return re.findall(r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?', text)


def path(d):
    out, x, y, sx, sy, last, ctrl = [], 0, 0, 0, 0, '', (0, 0)
    for cmd, rest in re.findall(r'([MLHVCSQTAZmlhvcsqtaz])([^MLHVCSQTAZmlhvcsqtaz]*)', d):
        op, rel = cmd.upper(), cmd.islower()
        if op == 'A':
            v = []
            for part in re.findall(
                    r'\s*,?\s*([-+]?[\d.]+)[\s,]*([-+]?[\d.]+)[\s,]*([-+]?[\d.]+)[\s,]*([01])[\s,]*([01])'
                    r'[\s,]*([-+]?(?:\d+\.?\d*|\.\d+))[\s,]*([-+]?(?:\d+\.?\d*|\.\d+))', rest):
                v += map(float, part)
        else:
            v = list(map(float, numbers(rest)))
        size = NEEDS[op]
        if op == 'Z':
            out.append(('Z',))
            x, y, last = sx, sy, 'Z'
            continue
        if not v or len(v) % size:
            raise ValueError(f'bad {cmd} in {d}')
        for i in range(0, len(v), size):
            p = v[i:i + size]
            o = 'L' if op == 'M' and i else op
            if rel and o not in 'HVA':
                p = [n + (x if j % 2 == 0 else y) for j, n in enumerate(p)]
            if o == 'H':
                o, p = 'L', [p[0] + (x if rel else 0), y]
            elif o == 'V':
                o, p = 'L', [x, p[0] + (y if rel else 0)]
            elif o == 'A':
                if rel:
                    p[5] += x
                    p[6] += y
                out += arc(x, y, *p[:3], int(p[3]), int(p[4]), *p[5:])
                x, y, last = p[5], p[6], 'A'
                continue
            elif o == 'S':
                c1 = (2 * x - ctrl[0], 2 * y - ctrl[1]) if last == 'C' else (x, y)
                o, p = 'C', [*c1, *p]
            elif o in 'QT':
                if o == 'T':
                    q = (2 * x - ctrl[0], 2 * y - ctrl[1]) if last == 'Q' else (x, y)
                    p = [*q, *p]
                q, e = p[:2], p[2:]
                out.append(('C', x + 2 / 3 * (q[0] - x), y + 2 / 3 * (q[1] - y),
                            e[0] + 2 / 3 * (q[0] - e[0]), e[1] + 2 / 3 * (q[1] - e[1]), *e))
                (x, y), ctrl, last = e, tuple(q), 'Q'
                continue
            out.append((o, *p))
            x, y = p[-2:]
            if o == 'M':
                sx, sy = x, y
            ctrl, last = (tuple(p[2:4]) if o == 'C' else (x, y)), o
    return out


def ellipse(cx, cy, rx, ry):
    a, b = rx * K, ry * K
    return [('M', cx + rx, cy), ('C', cx + rx, cy + b, cx + a, cy + ry, cx, cy + ry),
            ('C', cx - a, cy + ry, cx - rx, cy + b, cx - rx, cy),
            ('C', cx - rx, cy - b, cx - a, cy - ry, cx, cy - ry),
            ('C', cx + a, cy - ry, cx + rx, cy - b, cx + rx, cy), ('Z',)]


def shape(el):
    n = lambda k, d=0.0: float(el.get(k, d))
    tag = el.tag.split('}')[-1]
    if tag == 'path':
        return path(el.get('d'))
    if tag == 'circle':
        return ellipse(n('cx'), n('cy'), n('r'), n('r'))
    if tag == 'ellipse':
        return ellipse(n('cx'), n('cy'), n('rx'), n('ry'))
    if tag == 'rect':
        x, y, w, h = n('x'), n('y'), n('width'), n('height')
        r = min(n('rx', n('ry')), w / 2, h / 2)
        if not r:
            return path(f'M{x} {y}h{w}v{h}h{-w}z')
        return path(f'M{x+r} {y}h{w-2*r}a{r} {r} 0 0 1 {r} {r}v{h-2*r}a{r} {r} 0 0 1 {-r} {r}'
                    f'h{-(w-2*r)}a{r} {r} 0 0 1 {-r} {-r}v{-(h-2*r)}a{r} {r} 0 0 1 {r} {-r}z')
    raise ValueError(f'<{tag}> is not supported')


def bounds(ops):
    xs, ys, x, y = [], [], 0, 0
    for op, *p in ops:
        if op == 'C':
            for i in range(1, 17):
                t, u = i / 16, 1 - i / 16
                f = lambda a, b, c, d: u**3*a + 3*u*u*t*b + 3*u*t*t*c + t**3*d
                xs.append(f(x, p[0], p[2], p[4]))
                ys.append(f(y, p[1], p[3], p[5]))
        elif p:
            xs.append(p[0])
            ys.append(p[1])
        if p:
            x, y = p[-2:]
    return min(xs), min(ys), max(xs), max(ys)


def fmt(v):
    return f'{v:.2f}'.rstrip('0').rstrip('.').replace('-0', '0') if abs(v) < 0.005 else f'{v:.2f}'.rstrip('0').rstrip('.')


def compile_one(file):
    root = ET.parse(file).getroot()
    disc = root.get('data-disc')
    if disc not in DISC:
        raise ValueError(f'{file.name}: data-disc must be one of {list(DISC)}')
    layers = [disc]
    for el in root:
        paint = el.get('class', '')
        name = paint.removeprefix('l-')
        if name not in COLOURS and (name not in ALPHA or paint != name):
            raise ValueError(f'{file.name}: no paint called {paint!r}')
        if set(el.attrib) & {'style', 'transform', 'fill', 'stroke', 'opacity'}:
            raise ValueError(f'{file.name}: only classes may paint')
        ops = shape(el)
        x0, y0, x1, y1 = bounds(ops)
        if x1 < 0 or y1 < 0 or x0 > 48 or y0 > 48:
            raise ValueError(f'{file.name}: {paint} is out of sight')
        width = f" {fmt(float(el.get('stroke-width')))}" if paint != name else ''
        layers.append(paint + width + ':' + ' '.join(o + ' '.join(map(fmt, p)) for o, *p in ops))
    return '|'.join(layers)


def main():
    done, bad = {}, []
    for file in sorted(SRC.glob('*.svg')):
        try:
            done[file.stem] = compile_one(file)
        except (ValueError, TypeError, ET.ParseError) as e:
            bad.append(f'{file.name}: {e}')
    if bad:
        sys.exit('\n'.join(bad))

    def colour(value, alpha=1.0):
        return f'0x{round(alpha * 255):02X}{value[1:].upper()}'
    text = ('// Generated by tool/symbols/build_symbols.py. Do not edit.\n'
            '// ignore_for_file: lines_longer_than_80_chars\n\n'
            '/// The colours symbols are painted with.\n'
            'const Map<String, int> symbolColours = {\n'
            + ''.join(f"  '{k}': {colour(v)},\n" for k, v in COLOURS.items())
            + ''.join(f"  '{k}': {colour(c, a)},\n" for k, (c, a) in ALPHA.items()) + '};\n\n'
            '/// The disc behind a symbol, in the light and the dark appearance.\n'
            'const Map<String, (int, int)> symbolDiscs = {\n'
            + ''.join(f"  '{k}': ({colour(a)}, {colour(b)}),\n" for k, (a, b) in DISC.items()) + '};\n\n'
            '/// The symbols by name: a disc, then layers split by `|`, each a paint and a\n'
            '/// path on a 48 unit square. Drawn by `AppSymbol`.\n'
            'const Map<String, String> appSymbols = {\n'
            + ''.join(f"  '{k}': '{v}',\n" for k, v in done.items()) + '};\n')
    # Which symbol stands for which option of the log. app.json is a list for
    # people: those names are written where they are used.
    options = {}
    for file in sorted((SRC.parent / 'map').glob('*.json')):
        if file.stem != 'app':
            options.update(json.loads(file.read_text()))
    lost = [f'{k}: no drawing called {v}' for k, v in options.items() if v not in done]
    if lost:
        sys.exit('\n'.join(lost))
    quote = lambda t: t.replace("'", "\\'")
    log = ('// Generated by tool/symbols/build_symbols.py. Do not edit.\n\n'
           '/// The symbol of each option in the log, by `field|label`.\n'
           'const Map<String, String> logSymbols = {\n'
           + ''.join(f"  '{quote(k)}': '{v}',\n" for k, v in sorted(options.items())) + '};\n')
    if '--check' in sys.argv:
        sys.exit(0 if OUT.read_text() == text and LOG_OUT.read_text() == log
                 else 'the generated symbols are out of date')
    OUT.write_text(text)
    LOG_OUT.write_text(log)
    print(len(done), 'symbols,', len(text) // 1024, 'KB')


if __name__ == '__main__':
    main()
