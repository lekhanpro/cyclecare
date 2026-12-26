"""Contact sheets of the symbol sources, for judging them by eye.

  python3 tool/symbols/sheet.py out.png [name ...] [--dark] [--blind]

Each symbol is drawn large and at the size it has in a pill. --blind numbers them
instead of naming them, for the test that matters: can somebody who has not seen
the name say what it is? Needs rsvg-convert.
"""
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent / 'svg'
flags = {a for a in sys.argv[1:] if a.startswith('--')}
args = [a for a in sys.argv[1:] if not a.startswith('--')]
out, names = args[0], args[1:] or sorted(p.stem for p in HERE.glob('*.svg'))
dark = '--dark' in flags
C = dict(line='#F0D8E2', soft='#7E5B6C', solid='#E590AB', paper='#3A323D') if dark else \
    dict(line='#6B3049', soft='#F6C9D5', solid='#D9627F', paper='#FFFFFF')
page = '#2D2830' if dark else '#FFFFFF'
STYLE = (f".line{{fill:none;stroke:{C['line']};stroke-width:2.5;stroke-linecap:round;stroke-linejoin:round}}"
         f".soft{{fill:{C['soft']}}}.solid{{fill:{C['solid']}}}.paper{{fill:{C['paper']}}}.ink{{fill:{C['line']}}}")
COLS, W, H = 8, 168, 150
rows = -(-len(names) // COLS)
parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{COLS*W}" height="{rows*H}"><style>{STYLE}'
         f'text{{font:13px sans-serif;fill:{"#eee" if dark else "#333"}}}</style><rect width="100%" height="100%" fill="{page}"/>']
for i, n in enumerate(names):
    body = re.sub(r'^.*?<svg[^>]*>|</svg>\s*$', '', (HERE / f'{n}.svg').read_text(), flags=re.S)
    x, y = i % COLS * W, i // COLS * H
    parts.append(f'<svg x="{x+14}" y="{y+8}" width="96" height="96" viewBox="0 0 48 48">{body}</svg>'
                 f'<svg x="{x+122}" y="{y+66}" width="30" height="30" viewBox="0 0 48 48">{body}</svg>'
                 f'<text x="{x+14}" y="{y+124}">{i+1 if "--blind" in flags else n}</text>')
parts.append('</svg>')
subprocess.run(['rsvg-convert', '-o', out], input=''.join(parts).encode(), check=True)
print(out, len(names))
