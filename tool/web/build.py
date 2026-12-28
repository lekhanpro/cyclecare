#!/usr/bin/env python3
"""Builds the web app, ready to be served at /app/.

    python3 tool/web/build.py                 # build/web-app/app/
    python3 tool/web/build.py --wasm          # with Dart as WebAssembly as well
    python3 tool/web/build.py --no-build      # pack build/web again
    PARTNER_URL=... PARTNER_KEY=... python3 tool/web/build.py

Everything the app needs is in the folder: no Google fonts, no CDN. What no
browser loads is taken out, the rest is listed in files.json with its SHA-256.
web/sw.js keeps the app from that list and checks every file against it. The
build fails if the app has outgrown its budget or asks another website for
anything.
"""

import argparse
import datetime
import gzip
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILT = ROOT / 'build' / 'web'

# In bytes. `start` is what a phone loads before the first picture, packed the
# way GitHub Pages sends it. `device` is what stays on the phone afterwards.
BUDGET = {'start': 6_600_000, 'device': 31_000_000, 'download': 16_500_000}

# Written by Flutter, loaded by nobody here.
UNUSED = [
    '**/*.symbols', '**/*.map', '.last_build_id', 'version.json',
    'flutter.js', 'flutter_service_worker.js',  # The first is inside flutter_bootstrap.js.
    'canvaskit/wimp*', 'canvaskit/experimental_*',
    'assets/AssetManifest.bin',  # The web reads AssetManifest.bin.json.
    'assets/packages/flutter_local_notifications_web/**',  # Its service worker. Ours is sw.js.
    'assets/assets/sounds/*.ogg',  # iPhones before iOS 18.4 cannot play them: sounds/*.mp3.
    'assets/assets/launcher/[!c]*.png', 'assets/assets/launcher/calendar.png',  # Icons only Android can switch to.
    'launch/launch.json',
]


def size(n: int) -> str:
    return f'{n / 1e6:6.2f} MB'


def packed(data: bytes) -> int:
    return len(gzip.compress(data, 6))


def version() -> str:
    return re.search(r'^version:\s*([\d.]+)', (ROOT / 'pubspec.yaml').read_text(), re.M).group(1)


def changes(of: str) -> list:
    lines = json.loads((ROOT / 'tool/web/changes.json').read_text()).get(of)
    if not lines:
        sys.exit(f'tool/web/changes.json says nothing about {of}. People are asked before they get a new version; '
                 'tell them in a few plain lines what is different.')
    return lines


def build(wasm: bool) -> None:
    command = ['flutter', 'build', 'web', '--release', '--no-pub', '--csp', '--no-web-resources-cdn',
               '--no-source-maps', '--pwa-strategy=none', '--base-href', '/app/']
    command += ['--wasm'] if wasm else ['--no-wasm-dry-run']
    for name in ('PARTNER_URL', 'PARTNER_KEY'):
        if os.environ.get(name):
            command.append(f'--dart-define={name}={os.environ[name]}')
    subprocess.run(command, cwd=ROOT, check=True)


def survive_lost_picture(script: Path) -> None:
    """An iPhone that is short of memory takes the drawing surface away from a
    page. Flutter has the code to make a new one, but in 3.41 its first line
    reads a field only Flutter's own tests ever set, and throws: the app stays
    blank until it is loaded again. That one call goes, the rest then works.
    (CkSurface.onContextLost, `_handledContextLostEvent?.complete()`.)
    `lost picture surface` in tool/web/tryout tries it."""
    text = script.read_text()
    name = r'[\w$]+'
    text, n = re.subn(
        rf'(?<=var s=this\n)s\.{name}\(\)\.{name}\(\)\n(?=s\.{name}\(s\.a\.{name}\(s\.b,s\.{name}\(\)\)\)\}})', '', text)
    if n != 1:
        sys.exit(f'The surface repair in main.dart.js fits {n} places instead of 1. Flutter has changed: '
                 'see whether onContextLost in its engine still needs it.')
    script.write_text(text)


def pack(out: Path, wasm: bool) -> dict:
    app = out / 'app'
    shutil.rmtree(out, ignore_errors=True)
    shutil.copytree(BUILT, app)
    unused = UNUSED + ([] if wasm else ['canvaskit/skwasm*', 'main.dart.wasm', 'main.dart.mjs'])
    for pattern in unused:
        for file in list(app.glob(pattern)):
            if file.is_file():
                file.unlink()
    for folder in sorted((p for p in app.rglob('*') if p.is_dir()), reverse=True):
        if not any(folder.iterdir()):
            folder.rmdir()

    notices = app / 'assets/NOTICES'
    (app / 'assets/NOTICES.gz').write_bytes(gzip.compress(notices.read_bytes(), 9, mtime=0))
    notices.unlink()

    survive_lost_picture(app / 'main.dart.js')

    # Page and first script.
    first = app / 'flutter_bootstrap.js'
    text = first.read_text()
    assert '%PARTNER_ORIGIN%' in text and '{{' not in text
    first.write_text(text.replace('%PARTNER_ORIGIN%', os.environ.get('PARTNER_URL', '').rstrip('/')))
    page = app / 'index.html'
    html = page.read_text()
    links = json.loads((ROOT / 'web/launch/launch.json').read_text())
    html, n = re.subn(r'<!-- LAUNCH IMAGES.*?-->', '\n  '.join(
        f'<link rel="apple-touch-startup-image" href="{l["href"]}" media="{l["media"]}">' for l in links), html)
    assert n == 1
    page.write_text(html)

    def entry(path: Path) -> dict:
        data = path.read_bytes()
        name = path.relative_to(app).as_posix()
        info = {'size': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
        # Safari loads one engine and Chromium another. Launch images and icons
        # are read by the phone when the app is added, not by the app.
        if name.startswith('canvaskit/chromium/'):
            info['for'] = 'chromium'
        elif re.match(r'canvaskit/canvaskit\.', name):
            info['for'] = 'full'
        elif name.startswith(('launch/', 'icons/')) or name in ('manifest.json', 'favicon.png'):
            info['for'] = 'phone'
        return info

    files = {p.relative_to(app).as_posix(): p for p in sorted(app.rglob('*')) if p.is_file()}
    del files['sw.js']
    listed = {name: entry(path) for name, path in files.items() if name != 'index.html'}
    number = hashlib.sha256(json.dumps(listed, sort_keys=True).encode() + html.encode()).hexdigest()[:16]
    html, n = re.subn(r'(name="cyclecare-build" content=)""', rf'\1"{number}"', html)
    assert n == 1
    page.write_text(html)
    listed['index.html'] = entry(page)

    current = version()
    kept = [f for f in listed.values() if f.get('for') in (None, 'full')]
    manifest = {
        'format': 1, 'build': number, 'version': current, 'date': datetime.date.today().isoformat(),
        'changes': changes(current), 'size': sum(f['size'] for f in kept), 'files': dict(sorted(listed.items())),
    }
    (app / 'files.json').write_text(json.dumps(manifest, indent=0, ensure_ascii=False) + '\n')
    return manifest


def check(out: Path, wasm: bool) -> list:
    """What must hold before this goes anywhere."""
    app, problems = out / 'app', []
    page, script = (app / 'index.html').read_text(), (app / 'main.dart.js').read_text(errors='replace')
    for font in (app / 'fonts').rglob('*.woff2'):
        if font.relative_to(app / 'fonts').as_posix().split('/', 1)[0] not in script:
            problems.append(f'{font.name}: this Flutter does not ask for it. Run tool/web/fetch_fonts.py')
    roboto = re.search(r'roboto/[\w/.-]+woff2', script)
    if not roboto or not (app / 'fonts' / roboto.group()).exists():
        problems.append('Roboto is not in web/fonts. Run tool/web/fetch_fonts.py')
    if re.search(r'(src|href)="(https?:)?//', page):
        problems.append('index.html loads something from another website')
    if 'gstatic.com/flutter-canvaskit' in page + (app / 'flutter_bootstrap.js').read_text() and \
            '"useLocalCanvasKit":true' not in (app / 'flutter_bootstrap.js').read_text():
        problems.append('the drawing engine would come from a CDN')
    if "default-src 'none'" not in page:
        problems.append('index.html has lost its Content-Security-Policy')
    left = {n for n in json.loads((app / 'files.json').read_text())['files']} | {'sw.js', 'files.json'}
    there = {p.relative_to(app).as_posix() for p in app.rglob('*') if p.is_file()}
    if left != there:
        problems.append(f'files.json and the folder differ: {sorted(left ^ there)[:5]}')
    return problems


def report(out: Path, manifest: dict, wasm: bool) -> list:
    app = out / 'app'
    data = {n: (app / n).read_bytes() for n in manifest['files']}
    program = ['main.dart.wasm', 'main.dart.mjs', 'canvaskit/skwasm_heavy.js', 'canvaskit/skwasm_heavy.wasm'] if wasm \
        else ['main.dart.js', 'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm']
    start = ['index.html', 'flutter_bootstrap.js', *program, 'assets/AssetManifest.bin.json', 'assets/FontManifest.json',
             *[n for n in data if n.startswith(('assets/assets/fonts/', 'assets/fonts/', 'assets/shaders/', 'fonts/roboto/'))]]
    phone = [n for n, f in manifest['files'].items() if f.get('for') in (None, 'full')]
    now = {
        'start': sum(packed(data[n]) for n in start),
        'device': sum(len(data[n]) for n in phone),
        'download': sum(packed(data[n]) for n in phone),
    }
    total = sum(p.stat().st_size for p in app.rglob('*') if p.is_file())
    print(f'\n{manifest["version"]}, build {manifest["build"]}, {len(data)} files, folder {size(total)}\n')
    groups = {}
    for n in phone:
        parts = n.split('/')
        name = '/'.join(parts[:3]) if n.startswith('assets/assets/') else parts[0] if len(parts) > 1 else n
        a, b = groups.get(name, (0, 0))
        groups[name] = (a + len(data[n]), b + packed(data[n]))
    print('  on an iPhone          as it is     packed')
    for name, (a, b) in sorted(groups.items(), key=lambda g: -g[1][0]):
        print(f'  {name:20s} {size(a)}  {size(b)}')
    print()
    problems = []
    for name, words in (('start', 'before the first picture, packed'), ('download', 'whole app, packed'),
                        ('device', 'whole app, on the phone')):
        print(f'  {words:34s} {size(now[name])}   budget {size(BUDGET[name])}')
        if now[name] > BUDGET[name]:
            problems.append(f'{words}: {size(now[name])} is over the budget of {size(BUDGET[name])}')
    return problems


def main() -> int:
    options = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    options.add_argument('--wasm', action='store_true')
    options.add_argument('--no-build', action='store_true')
    options.add_argument('--out', type=Path, default=ROOT / 'build' / 'web-app')
    chosen = options.parse_args()
    if not chosen.no_build:
        build(chosen.wasm)
    manifest = pack(chosen.out, chosen.wasm)
    problems = report(chosen.out, manifest, chosen.wasm) + check(chosen.out, chosen.wasm)
    for problem in problems:
        print('PROBLEM:', problem)
    if not problems:
        print(f'\n{chosen.out}/app is ready to be served at /app/')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
