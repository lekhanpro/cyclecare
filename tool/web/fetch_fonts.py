"""Fetches the fonts Flutter falls back to, so the web app never asks Google.

    python3 tool/web/fetch_fonts.py <flutter folder>

On a phone the system has a glyph for everything a person may type. In a browser
Flutter draws text itself and would load what DM Sans lacks from fonts.gstatic.com.
The addresses are built into the engine; index.html points them at fonts/, and this
puts the files there: emoji, the scripts of India and its neighbours, Arabic, Hebrew,
Thai, and Latin, Greek and Cyrillic beyond DM Sans. Chinese, Japanese and Korean are
left out, they are far too large. Run it again when Flutter changes; build.py checks.

Noto is under the SIL Open Font License, Roboto under the Apache License 2.0.
"""

import re
import sys
import urllib.request
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / 'web' / 'fonts'
KEEP = re.compile(
    r'^Noto (Color Emoji \d+|Sans|Sans (Arabic|Bengali|Devanagari|Gujarati|Gurmukhi|Hebrew|Kannada|Malayalam|Oriya|'
    r'Sinhala|Symbols|Symbols 2 \d+|Tamil|Tamil Supplement|Telugu|Thai))$')


def main() -> None:
    engine = Path(sys.argv[1]) / 'engine/src/flutter/lib/web_ui/lib/src/engine'
    data = (engine / 'font_fallback_data.dart').read_text()
    urls = [u for name, u in re.findall(r"NotoFont\(\s*'([^']+)',\s*'([^']+)'", data) if KEEP.match(name)]
    urls += re.findall(r'(roboto/[\w/.-]+woff2)', (engine / 'canvaskit/fonts.dart').read_text())
    wanted = {OUT / u for u in urls}
    for old in OUT.rglob('*.woff2'):
        if old not in wanted:
            old.unlink()
    for u in urls:
        file = OUT / u
        if file.exists():
            continue
        file.parent.mkdir(parents=True, exist_ok=True)
        with urllib.request.urlopen('https://fonts.gstatic.com/s/' + u, timeout=60) as r:
            body = r.read()
        assert body[:4] == b'wOF2', u
        file.write_bytes(body)
    print(f'{len(urls)} fonts, {sum(f.stat().st_size for f in wanted) / 1e6:.1f} MB')


if __name__ == '__main__':
    main()
