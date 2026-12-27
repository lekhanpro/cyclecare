#!/usr/bin/env python3
"""Checks the website before it is published. Standard library only.

Stale pages, broken links, third-party requests, unsupported claims, page
weight, facts that disagree with the app, and internal files in docs/ that
GitHub Pages would publish.
"""
import fnmatch
import html.parser
import pathlib
import re
import sys

import build

DOCS = build.OUT
REPO = DOCS.parent
problems = []
files = build.build()
published = build.published(files)

for path, data in files.items():
    if not (DOCS / path).exists() or (DOCS / path).read_bytes() != data:
        problems.append(f"{path}: stale, run python3 docs/site/build.py")
for path in published:
    if not (DOCS / path).exists():
        problems.append(f"{path}: missing")


class Page(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.links, self.loads, self.ids, self.text, self.skip = [], [], [], [], 0

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.append(a["id"])
        if tag == "a":
            self.links.append(a.get("href", ""))
        elif tag == "link" and a.get("rel") != "canonical":
            self.loads.append(a["href"])
        elif tag in ("img", "script") and "src" in a:
            self.loads.append(a["src"])
        if "srcset" in a:
            self.loads += [c.split()[0] for c in a["srcset"].split(",")]
        if tag == "img" and not a.get("alt"):
            problems.append("an image has no alt text")
        self.skip += tag in ("script", "style")

    def handle_endtag(self, tag):
        self.skip -= tag in ("script", "style")

    def handle_data(self, data):
        if not self.skip:
            self.text.append(data)


pages = {}
for path in published:
    if path.endswith(".html"):
        pages[path] = Page()
        pages[path].feed((DOCS / path).read_text())


def resolve(url):
    p = url.split("?")[0].split("#")[0].lstrip("/")
    return p + "index.html" if p == "" or p.endswith("/") else p


# Claims the project cannot support, and links visitors cannot open.
BANNED = [r"most accurate", r"clinically (proven|tested)", r"doctor.approved", r"medically reviewed",
          r"safe days", r"military.grade", r"HIPAA", r"\b\d(\.\d)? stars?\b", r"trusted by",
          r"never leaves? your (phone|device)", r"—", r"no trackers"]
OUTSIDE = ("https://supabase.com/privacy", "https://docs.github.com/", build.CFG["playUrl"] or "-", build.CFG["apkUrl"] or "-")
for path, page in pages.items():
    text = " ".join(" ".join(page.text).split())
    for b in BANNED:
        if re.search(b, text, re.I):
            problems.append(f"{path}: contains '{re.search(b, text, re.I)[0]}'")
    if len(page.ids) != len(set(page.ids)):
        problems.append(f"{path}: duplicate ids")
    for url in page.loads:
        if not url.startswith("/"):
            problems.append(f"{path}: loads {url} from another host")
        elif resolve(url) not in published:
            problems.append(f"{path}: loads {url}, which is not published")
    for url in page.links:
        if url.startswith("mailto:"):
            continue
        if url.startswith("http"):
            if not url.startswith(OUTSIDE):
                problems.append(f"{path}: unexpected outside link {url}")
            continue
        target = path if url.startswith("#") else resolve(url)
        if target not in pages:
            problems.append(f"{path}: broken link {url}")
        elif "#" in url and url.split("#")[1] not in pages[target].ids:
            problems.append(f"{path}: broken anchor {url}")

size = lambda *names: sum((DOCS / n).stat().st_size for n in names)
fonts = [p for p in published if p.endswith(".woff2")]
if size("assets/site.js") > 15_000:
    problems.append("site.js is over 15 KB")
if size("index.html", "assets/site.css", "assets/site.js", *fonts) > 200_000:
    problems.append("the home page without images is over 200 KB")
for p in published:
    if p.startswith("assets/shots/") and size(p) > 90_000:
        problems.append(f"{p}: over 90 KB")

# Facts that can be read from the app.
lib = "\n".join(p.read_text() for p in (REPO / "lib/features/education").rglob("*.dart"))
articles = len(set(re.findall(r"\bid: *'([^']+)'", lib)))
if build.CFG["articles"] > articles:
    problems.append(f"the page says {build.CFG['articles']} articles, the app has {articles}")
if build.CFG["articles"] != articles:
    print(f"Note: the app has {articles} articles, the page says {build.CFG['articles']}")
titles = re.search(r'<ul class="titles">(.*?)</ul>', files["index.html"].decode(), re.S)[1]
for t in re.findall(r"<li>(.*?)</li>", titles):
    if t not in lib:
        problems.append(f"article title not in the app: {t}")
manifest = (REPO / "android/app/src/main/AndroidManifest.xml").read_text()
if 'android:allowBackup="false"' not in manifest:
    problems.append("the page says Android cloud backup is off, the manifest does not")
known = {"INTERNET", "USE_BIOMETRIC", "USE_FINGERPRINT", "POST_NOTIFICATIONS", "SCHEDULE_EXACT_ALARM", "RECEIVE_BOOT_COMPLETED",
         "FOREGROUND_SERVICE", "FOREGROUND_SERVICE_MEDIA_PLAYBACK", "WAKE_LOCK"}
extra = set(re.findall(r'uses-permission[^>]*permission\.(\w+)"(?![^>]*remove)', manifest)) - known
if extra:
    problems.append(f"permissions missing from the privacy policy: {', '.join(sorted(extra))}")
if "WAKE_LOCK" in manifest and "keeping the phone awake" not in (DOCS / "privacy/index.html").read_text():
    problems.append("the app plays sound in the background, the privacy policy does not say so")
if "permission.health." in manifest and "Health Connect" not in (DOCS / "privacy/index.html").read_text():
    problems.append("the app asks for Health Connect permissions, the privacy policy does not say so")
packages = (REPO / "pubspec.yaml").read_text() + (REPO / "android/app/build.gradle").read_text()
if re.search(r"^\s*(implementation.*)?(firebase|sentry|google_mobile_ads|amplitude|mixpanel)", packages, re.M):
    problems.append("the page says no analytics, but an analytics or Firebase package is declared")

# Nothing internal may slip into a build that serves docs/ directly.
excluded = re.findall(r"^  - (.+)$", (DOCS / "_config.yml").read_text(), re.M)
for f in DOCS.rglob("*"):
    rel = str(f.relative_to(DOCS))
    if f.is_dir() or rel in published or any(part.startswith(("_", ".")) for part in f.relative_to(DOCS).parts):
        continue
    if not any(rel == e or rel.startswith(e + "/") or fnmatch.fnmatch(rel, e) for e in excluded):
        problems.append(f"docs/{rel} would be published. Add it to docs/_config.yml or to build.py")

if problems:
    sys.exit("Website check failed:\n  " + "\n  ".join(problems))
print(f"Website OK: {len(pages)} pages, {len(published)} published files, {size(*published) // 1024} KB in total")
