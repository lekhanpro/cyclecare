#!/usr/bin/env python3
"""Checks the website before it is published. Standard library only.

Stale pages, broken links, third-party requests, unsupported claims, page
weight, facts that disagree with the app, and internal files in docs/ that
GitHub Pages would publish.
"""
import fnmatch
import gzip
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
        elif tag in ("img", "script", "source", "video") and "src" in a:
            self.loads.append(a["src"])
        if "srcset" in a:
            self.loads += [c.split()[0] for c in a["srcset"].split(",")]
        # An empty alt is a choice (a symbol beside its own words). None is a slip.
        if tag == "img" and "alt" not in a:
            problems.append("an image has no alt text")
        if "poster" in a:
            self.loads.append(a["poster"])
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
OUTSIDE = ("https://supabase.com/privacy", "https://docs.github.com/", "https://doi.org/", build.CFG["playUrl"] or "-", build.CFG["apkUrl"] or "-")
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
zipped = lambda *names: sum(len(gzip.compress((DOCS / n).read_bytes(), 9)) for n in names)
if zipped("index.html", "assets/site.css", "assets/home.css", "assets/home.js", "assets/js.js") + size(*fonts) > 65_000:
    problems.append("what the home page needs before pictures is over 65 KB")
if size("assets/media/phone-hero-mid-840.avif") > 70_000:
    problems.append("the first picture is over 70 KB")
# Fetched only when somebody gets near the parts that use it.
if zipped("assets/demo.js") > 90_000:
    problems.append("the reader has grown: demo.js at most 90 KB, compressed")
if size("assets/media/phone-lock.mp4") > 700_000:
    problems.append("the film is over 700 KB")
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
home = files["index.html"].decode()
courses = len(re.findall(r"^const \w+ = Course\(", (REPO / "lib/features/courses/domain/course_catalog.dart").read_text(), re.M))
sounds = len(list((REPO / "assets/sounds").glob("*.ogg"))) if (REPO / "assets/sounds").exists() else 0
widgets = len(re.findall(r'android.appwidget.provider"', (REPO / "android/app/src/main/AndroidManifest.xml").read_text()))
if "Six widgets" in home and widgets != 6:
    problems.append(f"the page says six widgets, the manifest has {widgets}")
for count, word, claim in ((courses, "courses", "Six short courses"), (sounds, "sounds", "Seven sounds")):
    if claim in home and count != {"Six": 6, "Seven": 7}[claim.split()[0]]:
        problems.append(f"the page says '{claim}', the app has {count} {word}")
manifest = (REPO / "android/app/src/main/AndroidManifest.xml").read_text()
if 'android:allowBackup="false"' not in manifest:
    problems.append("the page says Android cloud backup is off, the manifest does not")
known = {"INTERNET", "USE_BIOMETRIC", "USE_FINGERPRINT", "POST_NOTIFICATIONS", "SCHEDULE_EXACT_ALARM", "RECEIVE_BOOT_COMPLETED",
         "FOREGROUND_SERVICE", "FOREGROUND_SERVICE_MEDIA_PLAYBACK", "WAKE_LOCK"}
extra = set(re.findall(r'uses-permission[^>]*permission\.(\w+)"(?![^>]*remove)', manifest)) - known
if extra:
    problems.append(f"permissions missing from the privacy policy: {', '.join(sorted(extra))}")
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
