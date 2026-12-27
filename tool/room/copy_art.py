"""Copy the finished room art into assets/room.

  python3 tool/room/copy_art.py <folder with manifest.json>

Only entries that are ready come along, with the files they name. Prints the total,
which must stay under 6 MB.
"""
import json
import shutil
import sys
from pathlib import Path

LIGHTS = ('day', 'golden', 'dusk', 'night')
src, out = Path(sys.argv[1]), Path(__file__).resolve().parents[2] / 'assets/room'
art = json.loads((src / 'manifest.json').read_text())


def files(entry, light):
    """Every file a layer's or an object's entry names."""
    if isinstance(entry, str):
        return [entry.replace('{light}', l) for l in light] if '{light}' in entry else [entry]
    if not isinstance(entry, dict):
        return []  # Places and numbers.
    return [f for v in entry.values() for f in files(v, light)]


def named(group, entry):
    light = entry.get('light', LIGHTS)
    if group == 'rooms':
        return [f for l in entry['layers'] for f in files(l.get('files', l.get('file')), light)]
    return files(entry['files'], light) + files(entry.get('shadow'), light)


keep, wanted = {'rooms': {}, 'objects': {}}, set()
for group in keep:
    for name, entry in art.get(group, {}).items():
        names = named(group, entry)
        missing = [f for f in names if not (src / f).exists()]
        if entry.get('ready') is False or missing:
            continue
        keep[group][name] = entry
        wanted.update(names)
for old in out.glob('*.webp'):
    if old.name not in wanted:
        old.unlink()
for f in wanted:
    shutil.copyfile(src / f, out / f)
(out / 'manifest.json').write_text(json.dumps(keep, separators=(',', ':')) + '\n')
total = sum(f.stat().st_size for f in out.iterdir())
print(', '.join(keep['rooms']) or 'no rooms', '|', len(keep['objects']), 'objects |', f'{total / 1e6:.2f} MB')
sys.exit(total > 6_300_000)
