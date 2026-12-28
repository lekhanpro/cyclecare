"""Draws what an iPhone shows before the web app has painted anything.

    python3 tool/web/make_launch.py

Writes web/launch/*.png, web/launch/launch.json and web/icons/apple-touch-icon.png
from the brand SVGs. Needs rsvg-convert. build.py turns launch.json into the
links in index.html.

Safari takes a launch image only if its size is exactly that of the screen, so
there is one for each size of iPhone that runs iOS 16.4 or newer, light and dark.
The picture is the same as Android's launch screen and as the first thing
index.html draws, so nothing jumps.
"""

import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WEB = ROOT / 'web'

# Points across, points down, pixels per point. https://www.ios-resolution.com
PHONES = {
    'iPhone 17 Pro Max, 16 Pro Max': (440, 956, 3),
    'iPhone Air': (420, 912, 3),
    'iPhone 17, 17 Pro, 16 Pro': (402, 874, 3),
    'iPhone 16 Plus, 15 Plus, 15 Pro Max, 14 Pro Max': (430, 932, 3),
    'iPhone 16, 15, 15 Pro, 14 Pro': (393, 852, 3),
    'iPhone 14 Plus, 13 Pro Max, 12 Pro Max': (428, 926, 3),
    'iPhone 17e, 16e, 14, 13, 12': (390, 844, 3),
    'iPhone 13 mini, 12 mini, 11 Pro, X': (375, 812, 3),
    'iPhone 11 Pro Max, XS Max': (414, 896, 3),
    'iPhone 11, XR': (414, 896, 2),
    'iPhone 8 Plus': (414, 736, 3),
    'iPhone SE, 8': (375, 667, 2),
}

# android/app/src/main/res/values(-night)/colors.xml
LOOKS = {
    'light': ('#FBEFF4', '#E86F91', '#D9577D'),
    'dark': ('#1C1118', '#F27A9A', '#FF9DB8'),
}

RING = '<path d="M400.168 346.086A170 170 0 1 1 400.168 165.914" stroke="{0}" stroke-width="54" stroke-linecap="round"/>' \
       '<circle cx="426" cy="256" r="27" fill="{0}"/>'
HEART = '<path transform="translate(256 254) scale(1.18) translate(-256 -254)" fill="{0}" d="M256 324C214 292 176 262 176 ' \
        '226C176 200 196 184 218 184C236 184 250 196 256 210C262 196 276 184 294 184C316 184 336 200 336 226C336 262 298 292 256 324Z"/>'
# As in index.html: the mark fills this box, 112 points wide, in the middle.
BOX, WIDE = (50, 60, 412, 392), 112


def draw(svg: str, out: Path, width: int, height: int) -> None:
    subprocess.run(['rsvg-convert', '-w', str(width), '-h', str(height), '-o', str(out)],
                   input=svg.encode(), check=True)
    # Two flat colours and their edges: a palette holds them and is a fifth of the size.
    from PIL import Image
    Image.open(out).convert('RGB').quantize(64, dither=Image.Dither.NONE).save(out, optimize=True)


def main() -> None:
    folder = WEB / 'launch'
    folder.mkdir(exist_ok=True)
    for old in folder.glob('*.png'):
        old.unlink()
    links = []
    scale = WIDE / BOX[2]
    for w, h, ratio in PHONES.values():
        for look, (paper, ring, heart) in LOOKS.items():
            name = f'{w}x{h}@{ratio}-{look}.png'
            x, y = (w - WIDE) / 2 - BOX[0] * scale, h / 2 - (BOX[1] + BOX[3] / 2) * scale
            draw(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" fill="none">'
                 f'<rect width="{w}" height="{h}" fill="{paper}"/>'
                 f'<g transform="translate({x} {y}) scale({scale})">{RING.format(ring)}{HEART.format(heart)}</g></svg>',
                 folder / name, w * ratio, h * ratio)
            links.append({'href': f'launch/{name}', 'media':
                          f'(device-width: {w}px) and (device-height: {h}px) and (-webkit-device-pixel-ratio: {ratio}) '
                          f'and (orientation: portrait) and (prefers-color-scheme: {look})'})
    (folder / 'launch.json').write_text(json.dumps(links, indent=1) + '\n')

    # An iPhone rounds the corners itself and turns see-through ones black.
    icon = (ROOT / 'assets/brand/cyclecare-icon.svg').read_text()
    square = re.sub(r' rx="\d+"', '', icon, count=1)
    assert square != icon
    draw_icon = WEB / 'icons/apple-touch-icon.png'
    subprocess.run(['rsvg-convert', '-w', '180', '-h', '180', '-o', str(draw_icon)], input=square.encode(), check=True)
    total = sum(p.stat().st_size for p in folder.glob('*.png'))
    print(f'{len(links)} launch images, {total / 1024:.0f} KB')


if __name__ == '__main__':
    main()
