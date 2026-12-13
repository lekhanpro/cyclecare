"""Refresh tool/icons/svg from Lucide using tool/icons/lucide_map.json.

CycleCare's icon family is Lucide (https://lucide.dev, ISC licence) drawn at
one stroke weight, plus a small set of CycleCare drawings on the same grid for
body-specific meanings Lucide has no icon for (cramps, bloating, pelvis, ...).
Those live in tool/icons/custom and are mapped to null in lucide_map.json.

Every semantic name keeps its code point (codepoints.json), so call sites read
`AppIcons.flow` no matter which drawing sits behind it.

Usage:
  npm pack lucide-static@<version>   (in an empty folder) and extract it, then
  py -3 -I tool/icons/import_lucide.py <extracted>/package/icons
  py -3 tool/icons/build_icon_font.py
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ICONS = ROOT / 'tool' / 'icons'
MAP = ICONS / 'lucide_map.json'
CUSTOM = ICONS / 'custom'
OUT = ICONS / 'svg'
MANIFEST = ICONS / 'manifest.json'

# Lucide is drawn at 2; 1.75 sits closer to the platform's regular symbol
# weight at 20-24 logical pixels and matches DM Sans' stem at body sizes.
STROKE = '1.75'


def normalise(svg_text, name):
    text = re.sub(r'<!--.*?-->', '', svg_text, flags=re.S).strip()
    # Size and class belong to the root only; a <rect> needs its own size.
    text = re.sub(r'<svg\b[^>]*>', lambda m: re.sub(
        r'\s(class|width|height)="[^"]*"', '', m.group(0)), text, count=1)
    text = re.sub(r'stroke-width="[^"]*"', f'stroke-width="{STROKE}"', text)
    text = re.sub(r'\s*<title>.*?</title>', '', text)
    text = text.replace('role="img"', '')
    text = re.sub(r'(<svg\b[^>]*?)\s*>', rf'\1 role="img"><title>{name}</title>', text, count=1)
    return re.sub(r'\s+', ' ', text).replace('> <', '><') + '\n'


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    lucide = Path(sys.argv[1])
    mapping = {k: v for k, v in json.loads(MAP.read_text(encoding='utf-8')).items()
               if not k.startswith('_')}
    OUT.mkdir(exist_ok=True)
    for old in OUT.glob('*.svg'):
        old.unlink()
    missing = []
    for name, source in mapping.items():
        file = (lucide / f'{source}.svg') if source else (CUSTOM / f'{name}.svg')
        if not file.exists():
            missing.append(f'{name} -> {file}')
            continue
        (OUT / f'{name}.svg').write_text(
            normalise(file.read_text(encoding='utf-8'), name), encoding='utf-8')
    if missing:
        raise SystemExit('missing sources:\n  ' + '\n  '.join(missing))

    manifest = [
        {
            'name': name,
            'source': f'lucide:{source}' if source else 'cyclecare',
            'grid': 24,
            'stroke': float(STROKE),
        }
        for name, source in mapping.items()
    ]
    MANIFEST.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    print(f'{len(mapping)} icons: '
          f'{sum(1 for v in mapping.values() if v)} Lucide, '
          f'{sum(1 for v in mapping.values() if not v)} CycleCare')


if __name__ == '__main__':
    main()
