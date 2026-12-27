"""Contact sheets of the symbol sources, for judging them by eye.

  python3 tool/symbols/sheet.py out.png [name ...] [--dark] [--blind]

Each symbol is drawn large, and at the size it has in a pill. --blind numbers them
instead of naming them, for the test that matters: can somebody who has not seen
the word say what it is? Needs rsvg-convert.
"""
import re
import subprocess
import sys
from pathlib import Path

from palette import DISC, css

HERE = Path(__file__).resolve().parent / 'svg'
flags = {a for a in sys.argv[1:] if a.startswith('--')}
args = [a for a in sys.argv[1:] if not a.startswith('--')]
out, names = args[0], args[1:] or sorted(p.stem for p in HERE.glob('*.svg'))
dark = '--dark' in flags
page, text = ('#2D2830', '#eee') if dark else ('#FFFFFF', '#333')
COLS, W, H = 8, 176, 156
rows = -(-len(names) // COLS)
parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{COLS*W}" height="{rows*H}"><style>{css(dark)}'
         f'text{{font:13px sans-serif;fill:{text}}}</style><clipPath id="c"><circle cx="24" cy="24" r="24"/></clipPath>'
         f'<rect width="100%" height="100%" fill="{page}"/>']
for i, n in enumerate(names):
    src = (HERE / f'{n}.svg').read_text()
    disc = re.search(r'data-disc="(\w+)"', src)
    fill = DISC[disc[1] if disc else 'violet'][dark]
    body = re.sub(r'^.*?<svg[^>]*>|</svg>\s*$', '', src, flags=re.S)
    x, y = i % COLS * W, i // COLS * H
    for px, py, size in ((14, 10, 100), (126, 76, 32)):
        parts.append(f'<svg x="{x+px}" y="{y+py}" width="{size}" height="{size}" viewBox="0 0 48 48"><g clip-path="url(#c)">'
                     f'<rect width="48" height="48" fill="{fill}"/>{body}</g></svg>')
    parts.append(f'<text x="{x+14}" y="{y+132}">{i+1 if "--blind" in flags else n}</text>')
parts.append('</svg>')
subprocess.run(['rsvg-convert', '-o', out], input=''.join(parts).encode(), check=True)
print(out, len(names))
