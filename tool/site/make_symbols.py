#!/usr/bin/env python3
"""Copies the app's symbols the website shows into docs/site/symbols/, with
colours written into each shape and the pale disc behind it.

    python3 tool/site/make_symbols.py
"""
import pathlib
import re
import sys

REPO = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "tool/symbols"))
from palette import ALPHA, COLOURS, DISC  # noqa: E402

SVG, OUT = REPO / "tool/symbols/svg", REPO / "docs/site/symbols"
# Everything the sentence reader can name, and what the page itself shows.
names = set(re.findall(r"': '(\w+)'", (REPO / "lib/features/tracking/domain/log_symbols.g.dart").read_text()))
names |= set("""medicine sleep water first_period goal_track_cycle goal_conceive goal_pregnancy goal_postpartum
    goal_perimenopause predictions quick_words privacy_lock life_stages import contraception report_for_doctor relax_sounds
    course companion profile reminders""".split())


def shape(m):
    cls = m[1]
    if cls.startswith("l-"):
        return f'fill="none" stroke="{COLOURS[cls[2:]]}" stroke-linecap="round" stroke-linejoin="round"'
    if cls in ALPHA:
        return f'fill="{ALPHA[cls][0]}" fill-opacity="{ALPHA[cls][1]}"'
    return f'fill="{COLOURS[cls]}"'


OUT.mkdir(exist_ok=True)
for old in OUT.glob("*.svg"):
    old.unlink()
for name in sorted(names):
    text = (SVG / f"{name}.svg").read_text().strip()
    disc = re.search(r'data-disc="(\w+)"', text)
    body = re.sub(r"^<svg[^>]*>|</svg>$|\n", "", text)
    body = re.sub(r'class="([\w-]+)"', shape, body)
    back = f'<circle cx="24" cy="24" r="24" fill="{DISC[disc[1]][0]}"/>' if disc else ""
    (OUT / f"{name}.svg").write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><clipPath id="d"><circle cx="24" cy="24" r="24"/></clipPath>'
        f'{back}<g clip-path="url(#d)">{body}</g></svg>\n')
print(len(names), "symbols")
