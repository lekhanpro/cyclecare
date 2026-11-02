from pathlib import Path
from urllib.request import Request, urlopen
from html.parser import HTMLParser
import json, concurrent.futures

ROOT = Path(__file__).parent
OUT = ROOT / 'references'
OUT.mkdir(exist_ok=True)
class Images(HTMLParser):
    def __init__(self):
        super().__init__()
        self.images = []
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == 'img' and a.get('alt') == 'Screenshot image':
            self.images.append(a.get('src') or a.get('data-src'))

sources = [
    ('my-calendar-simpleinnovation', 'https://play.google.com/store/apps/details?id=com.lbrc.PeriodCalendar&hl=en_US'),
    ('period-calendar-simple-design', 'https://play.google.com/store/apps/details?id=com.popularapp.periodcalendar&hl=en_US'),
]
manifest = []
def fetch(url):
    return urlopen(Request(url, headers={'User-Agent':'Mozilla/5.0'}), timeout=50).read()
def save(item):
    name, index, image_url, source = item
    dest = OUT / f'{name}-{index:02}.png'
    dest.write_bytes(fetch(image_url))
    return {'file': str(dest.relative_to(ROOT)).replace('\\','/'), 'source':source, 'image_url':image_url, 'reference_only': True}
jobs = []
for name, url in sources:
    parser = Images()
    parser.feed(fetch(url).decode())
    urls = list(dict.fromkeys(u for u in parser.images if u))[:8]
    for i, image_url in enumerate(urls, 1):
        image_url = image_url.split('=')[0] + '=w1080'
        jobs.append((name, i, image_url, url))
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
    for result in pool.map(save, jobs):
        manifest.append(result)
(OUT/'sources.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')
print(json.dumps({'downloaded':len(manifest),'sources':sources,'files':[x['file'] for x in manifest]}, indent=2))
