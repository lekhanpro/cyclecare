#!/usr/bin/env python3
"""The wall of pictures under the lens: one sheet of the app's own log symbols.

    python3 docs/site/make_symbols.py    writes docs/site/art/symbols.avif, symbols.webp and symbols.json

Which picture belongs to which answer is read from tool/symbols/map. Private answers (sex, protection,
tests) are left out of the show. Needs a Chromium (CHROME=path) and Pillow 11.3+.
"""
import io
import json
import os
import pathlib
import subprocess
import tempfile

from PIL import Image

import pieces

SRC = pathlib.Path(__file__).resolve().parent
COLS, ROWS, CELL = 21, 7, 128
PRIVATE = ("intimacy", "protection", "libido", "pregnancyTest", "ovulationTest", "cervical")
WORDS = ("Sexy", "Horny", "Vaginal", "None", "Not ", "Other", "Tormented", "Depressed", "Prefer", "Yes", "No ")
# Faces are the smallest part of what can be logged, so only these few of them pass by.
FACES = ("Happy", "Calm", "Sad", "Anxious", "Irritable", "Exhausted", "Hopeful", "Stressed")
seen, rows = set(), []
for group in ("body", "moods", "skinrest", "cycle", "app"):
    for key, symbol in json.loads((pieces.SYMBOLS / "map" / f"{group}.json").read_text()).items():
        field, label = key.split("|", 1)
        if group == "app" and field not in ("product", "painKind"):
            continue
        if field.startswith(PRIVATE) or symbol in seen or any(w in label for w in WORDS) or (group == "moods" and label not in FACES):
            continue
        seen.add(symbol)
        label = {"flow": f"{label} flow" if label != "Spotting" else label, "painLevel": f"Pain {label} of 10", "energy": f"Energy: {label.lower()}", "discharge": f"Discharge: {label.lower()}", "appetite": f"Appetite: {label.lower()}", "painKind": f"{label} pain" if label != "Cramping" else label}.get(field, label)
        rows.append((symbol, label))
# Shuffle by a fixed step, so neighbours come from different parts of a day.
n = COLS * ROWS
step = next(s for s in range(37, 99) if __import__("math").gcd(s, len(rows)) == 1)
pick = [rows[i * step % len(rows)] for i in range(len(rows))]
pick = (pick + pick)[:n]
html = "<style>*{margin:0}body{width:%dpx;display:grid;grid-template-columns:repeat(%d,%dpx);background:transparent}img{width:112px;height:112px;margin:8px;display:block}</style>" % (COLS * CELL, COLS, CELL)
with tempfile.TemporaryDirectory() as tmp:
    tmp = pathlib.Path(tmp)
    for s, _ in set(pick):
        (tmp / f"{s}.svg").write_bytes(pieces.symbol_file(s))
    (tmp / "i.html").write_text(html + "".join(f'<img src="{s}.svg">' for s, _ in pick))
    subprocess.run([os.environ["CHROME"], "--headless=new", "--no-sandbox", "--disable-gpu", "--default-background-color=00000000", f"--window-size={COLS * CELL},{ROWS * CELL}",
                    "--force-device-scale-factor=1", f"--screenshot={tmp / 'o.png'}", f"file://{tmp / 'i.html'}"], check=True, capture_output=True)
    im = Image.open(tmp / "o.png").convert("RGBA").crop((0, 0, COLS * CELL, ROWS * CELL))
im.save(SRC / "art/symbols.avif", quality=58, speed=4)
im.save(SRC / "art/symbols.webp", quality=74, method=6)
(SRC / "art/symbols.json").write_text(json.dumps({"cols": COLS, "rows": ROWS, "names": [l for _, l in pick], "different": len(set(pick))}, ensure_ascii=False) + "\n")
print(im.size, len(rows), "different", len(set(pick)), {p: (SRC / "art" / p).stat().st_size for p in ("symbols.avif", "symbols.webp")})
