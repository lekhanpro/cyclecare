#!/usr/bin/env python3
"""Checks the website before it is published. Standard library only.

Stale pages, broken links, third-party requests, unsupported claims, page
weight, facts that disagree with the app, and internal files in docs/ that
GitHub Pages would publish.
"""
import fnmatch
import gzip
import hashlib
import html.parser
import json
import pathlib
import re
import sys

import build
import legal
import pieces

DOCS = build.OUT
SRC = build.SRC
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
        self.skip += tag in ("script", "style")

    def handle_endtag(self, tag):
        self.skip -= tag in ("script", "style")

    def handle_data(self, data):
        if not self.skip:
            self.text.append(data)


pages = {}
for path in published:
    if path.endswith(".html") and not path.startswith("app/"):
        pages[path] = Page()
        pages[path].feed((DOCS / path).read_text())


def resolve(url):
    p = url.split("?")[0].split("#")[0].lstrip("/")
    return p + "index.html" if p == "" or p.endswith("/") else p


# Claims the project cannot support, and links visitors cannot open.
BANNED = [r"most accurate", r"clinically (proven|tested)", r"doctor.approved", r"medically reviewed",
          r"safe days", r"military.grade", r"HIPAA", r"\b\d(\.\d)? stars?\b", r"trusted by",
          r"never leaves? your (phone|device)", r"—", r"no trackers", r"\bdetects\b", r"confirms ovulation",
          r"end-to-end", r"brings? you closer", r"\bseamless", r"\beffortless", r"\bempower", r"\belevate", r"\bjourney", r"coming soon", r"waiting list", r"Google Play badge"]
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
        if target == "app/index.html" and target in published:
            continue
        if target not in pages:
            problems.append(f"{path}: broken link {url}")
        elif "#" in url and url.split("#")[1] not in pages[target].ids:
            problems.append(f"{path}: broken anchor {url}")

size = lambda *names: sum((DOCS / n).stat().st_size for n in names)
KB = 1000


def limit(what, bytes_, kb):
    if bytes_ > kb * KB:
        problems.append(f"{what} is {bytes_ // KB} KB, the limit is {kb} KB")


# Weight. The first view is what a phone needs before anything moves; the stage comes after it.
limit("index.html", size("index.html"), 100)
limit("index.html, as sent", len(gzip.compress(files["index.html"])), 26)
limit("site.css", size("assets/site.css"), 64)
limit("site.js", size("assets/site.js"), 34)
limit("stage.js, as sent", len(gzip.compress(files["assets/stage.js"])), 175)
for p in published:
    if p.startswith("assets/shots/"):
        limit(p, size(p), 90)
    elif p.startswith("assets/sounds/"):
        limit(p, size(p), 180)
    elif p.startswith("assets/art/"):
        limit(p, size(p), 200 if "/symbols" in p else 90 if p.endswith(".webp") else 60)
art = {k: "assets/art/" + v for k, v in build.ART.items()}
limit("docs/assets/art", size(*art.values()), 1300)
first = ["index.html", "assets/site.css", "assets/site.js", "assets/tier.js", "assets/cyclecare-icon.svg", art["wall-plum-light.avif"], art["poster-hero-light.avif"],
         *(p for p in published if p.endswith(".woff2") and not p.startswith("app/"))]
limit("the first view on a phone", size(*first), 330)
limit("the first view with the stage and its two screens", size(*first, "assets/shots/today-light-780.avif", "assets/shots/late-light-780.avif") + len(gzip.compress(files["assets/stage.js"])), 700)

# The stage is a committed bundle. It must come from the sources beside it, and the licence of three.js travels with it.
stage = hashlib.sha256()
for p in sorted((SRC / "stage").glob("*.js")):
    stage.update(p.read_bytes())
banner = files["assets/stage.js"][:200].decode()
if stage.hexdigest()[:16] not in banner:
    problems.append("js/stage.js is older than docs/site/stage. Run stage/build.mjs")
if "MIT licence" not in banner or "three.js" not in (REPO / "THIRD_PARTY_NOTICES.md").read_text():
    problems.append("three.js needs its notice, in js/stage.js and in THIRD_PARTY_NOTICES.md")

# Nothing may come from another host, in any file a page can load.
home = files["index.html"].decode()
for path in published:
    if path.endswith((".css", ".js", ".html", ".svg")) and not path.startswith("app/"):
        text = (DOCS / path).read_text()
        for m in re.finditer(r"""(?:src|srcset|url\(|import\s*\(?|fetch\()\s*=?\s*["'(]?\s*(https?:)?//[^\s"')]+""", text):
            problems.append(f"{path}: loads from another host: {m[0][:60]}")
        if path.endswith((".css", ".js")) and re.search(r"localStorage\.setItem\(\s*[\"'](?!theme|motion)|document\.cookie", text):
            problems.append(f"{path}: a forbidden effect, stored value or cookie")
CSP = "default-src 'none'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; script-src 'self'; font-src 'self'; media-src 'self'; base-uri 'none'; form-action 'none'"
for path in pages:
    if CSP not in files[path].decode():
        problems.append(f"{path}: the content security policy was changed")
if set(re.findall(r'store\("(\w+)"', files["assets/site.js"].decode())) - {"theme", "motion"}:
    problems.append("site.js stores something other than the theme and the motion setting")

# The main button is honest: one state, from site.json.
state = build.CFG["state"]
if build.CFG["apks"] and state == "none":
    problems.append("site.json lists apks but no apkUrl")
if state == "apk" and not all({"name", "url", "size", "sha256"} <= set(a) for a in build.CFG["apks"] or [{}]):
    problems.append("site.json: every apk needs name, url, size and sha256")
for path in pages:
    body = files[path].decode()
    for label in re.findall(r"<(?:a|button)\b[^>]*>(.*?)</(?:a|button)>", body, re.S):
        label = " ".join(re.sub(r"<[^>]+>", " ", label).split())
        if state == "none" and re.match(r"(get|download|install)\b", label, re.I):
            problems.append(f"{path}: '{label}' promises a download that does not exist")
    if re.search(r"aggregateRating|\"review\"|FAQPage", body):
        problems.append(f"{path}: structured data claims a rating, a review or an FAQ")
    if state == "none" and re.search(r"downloadUrl|installUrl", body):
        problems.append(f"{path}: structured data points at a download")
    if not build.CFG["partnerLive"] and path in ("index.html", "partner/index.html"):
        words = " ".join(" ".join(pages[path].text).split())
        if "one-off code" not in words or "not encrypted" not in words:
            problems.append(f"{path}: must say that a one-off code is not encrypted")
        if re.search(r"live sharing|updates? (itself )?(live|automatically|in real time)|their own dashboard", words, re.I):
            problems.append(f"{path}: promises live partner updates")

# Pictures, and the form without motion.
for path in pages:
    for tag in re.findall(r"<img\b[^>]*>", files[path].decode()):
        if not all(re.search(rf"\b{a}=", tag) for a in ("width", "height", "alt")):
            problems.append(f"{path}: a picture without width, height or alt: {tag[:90]}")
    if files[path].decode().count("<h1") != 1:
        problems.append(f"{path}: needs exactly one h1")
# The owner's choice: the site wears the app's theme. The room belongs to the partner pages of the app, not here.
for path in pages:
    for word in ("window sill", "windowsill", "knitted", "curtain", "cottage", "linen books", "round window over"):
        if word in files[path].decode() and not (path == "partner/index.html" and word == "round window over"):
            problems.append(f"{path}: '{word}' is from the old room design")
# The whole app, in order, and partner sharing once.
ORDER = ("top", "today", "estimates", "log", "pictures", "calendar", "insights", "stages", "care", "body", "yours", "import", "two", "privacy", "leaves", "unfinished", "questions", "start")
at = [home.find(f'id="{i}"') for i in ORDER]
if -1 in at or at != sorted(at):
    problems.append(f"index.html: sections missing or out of order: {[i for i, a in zip(ORDER, at) if a < 0] or 'order'}")
# Without script, WebGL or motion there is a picture for each scene of the stage.
if home.count('class="poster ') != 4:
    problems.append("index.html: a still of the stage is missing")
for name in ("today", "late"):
    if f"/assets/shots/{name}-light-540.webp" not in home:
        problems.append(f"index.html: the {name} screen is only on the stage")
css = files["assets/site.css"].decode()
if "url(#bend)" in css and css.count("url(#bend)") != 1:
    problems.append("site.css: a filter that reads the page may only be on the one floating bar")
for need in ("prefers-reduced-motion:reduce", "prefers-contrast:more", "prefers-reduced-transparency:reduce", "forced-colors:active"):
    if need not in css:
        problems.append(f"site.css: no answer to {need}")
if "requestAnimationFrame" not in files["assets/stage.js"].decode() or "hidden" not in files["assets/stage.js"].decode():
    problems.append("stage.js: must sleep while the page is hidden")
if pieces.MISSING:
    print("Note: stand-ins for", ", ".join(sorted(set(pieces.MISSING))))

# What the app itself wrote.
demo = json.loads((SRC / "demo/demo.json").read_text())
if len(demo["ring"]) != 28:
    problems.append("demo.json: the ring needs 28 days")
for f, digest in demo.get("sources", {}).items():
    p = REPO / f
    if not p.exists() or hashlib.sha256(p.read_bytes()).hexdigest() != digest:
        problems.append(f"demo.json is older than {f}. Run docs/site/demo/demo_export_test.dart again")
pub = re.search(r"^version: (\d+\.\d+)", (REPO / "pubspec.yaml").read_text(), re.M)[1]
ver = lambda v: [int(n) for n in v.split(".")]
if ver(build.CFG["version"]) < ver(pub):
    problems.append(f"site.json says version {build.CFG['version']}, the app is {pub}")
elif build.CFG["version"] != pub:
    print(f"Note: site.json says version {build.CFG['version']}, this branch still says {pub}. Publish the site with that release")

# Legal text only changes on purpose.
now = {(n, legal.fingerprint(b)) for n in legal.PAGES for b in legal.blocks(n)}
for line in (SRC / "legal.sums").read_text().splitlines():
    name, digest, words = line.split(" ", 2)
    if (name, digest) not in now:
        problems.append(f"{name}: legal text changed: '{words}'. If that is on purpose, run legal.py")

# Facts that can be read from the app.
lib = "\n".join(p.read_text() for p in (REPO / "lib/features/education").rglob("*.dart"))
articles = len(set(re.findall(r"\bid: *'([^']+)'", lib)))
if build.CFG["articles"] > articles:
    problems.append(f"the page says {build.CFG['articles']} articles, the app has {articles}")
if build.CFG["articles"] != articles:
    print(f"Note: the app has {articles} articles, the page says {build.CFG['articles']}")
options = json.loads((REPO / "tool/symbols/options.json").read_text())
sheet = json.loads((SRC / "art/symbols.json").read_text())
if sheet["different"] != len(set(sheet["names"])):
    print("Note: two pictures on the wall share a name")
mapped = set().union(*(json.loads((REPO / f"tool/symbols/map/{m}.json").read_text()) for m in ("body", "cycle", "moods", "skinrest")))
without = [f"{k}|{v}" for k, vs in options.items() for v in vs if f"{k}|{v}" not in mapped]
if without:
    problems.append(f"the page says every answer has its own picture, but not: {', '.join(without[:5])}")
if len(re.findall(r"^const \w+ = Course\(", (REPO / "lib/features/courses/domain/course_catalog.dart").read_text(), re.M)) != 6:
    problems.append("the page says six courses")
for t in pieces.COURSES:
    if t not in (REPO / "lib/features/courses/domain/course_catalog.dart").read_text():
        problems.append(f"course title not in the app: {t}")
if len(list((REPO / "assets/sounds").glob("*.ogg"))) != 7:
    problems.append("the page says seven sounds")
if len(re.findall(r"WidgetProvider", (REPO / "android/app/src/main/AndroidManifest.xml").read_text())) != 6:
    problems.append("the page says six widgets")
palette = re.search(r"enum AppPalette \{(.*?);", (REPO / "lib/core/theme/app_colors.dart").read_text(), re.S)[1]
if len(re.findall(r"^  \w+,?$", palette, re.M)) != len(pieces.ACCENTS):
    problems.append("the page says eight colours")
looks = "\n".join(p.read_text() for p in (REPO / "lib/features/system").rglob("*.dart"))
for _, n in pieces.LOOKS:
    if f"'{n}'" not in looks:
        problems.append(f"the app has no look called {n}")
titles = re.search(r'<ul class="titles">(.*?)</ul>', files["how-estimates-work/index.html"].decode(), re.S)[1]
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

# The web app has its own checks in tool/web/build.py. Here: is it whole, and is it the one its list describes?
if build.CFG["webApp"]:
    if not (DOCS / "app/files.json").exists():
        problems.append("webApp is on, but docs/app is not there. Build it with tool/web/build.py and copy build/web-app/app")
    else:
        listed = json.loads((DOCS / "app/files.json").read_text())["files"]
        there = {p[4:] for p in published if p.startswith("app/")}
        for name in sorted(set(listed) - there):
            problems.append(f"app/{name}: in files.json, but missing")
        for name in sorted(there - set(listed) - {"files.json", "sw.js"}):
            problems.append(f"app/{name}: not in files.json")
        for name in sorted(set(listed) & there):
            if hashlib.sha256((DOCS / "app" / name).read_bytes()).hexdigest() != listed[name]["sha256"]:
                problems.append(f"app/{name}: changed since the app was built")
        for name in there:  # Jekyll would leave these out.
            if any(part.startswith(("_", ".")) for part in name.split("/")):
                problems.append(f"app/{name}: GitHub Pages does not publish names that start with _ or .")
elif (DOCS / "app").exists():
    problems.append("docs/app is there, but webApp is off in site.json")

# Nothing internal may slip into a build that serves docs/ directly.
excluded = re.findall(r"^  - (.+)$", (DOCS / "_config.yml").read_text(), re.M)
for f in DOCS.rglob("*"):
    rel = str(f.relative_to(DOCS))
    if f.is_dir() or rel in published or any(part.startswith(("_", ".")) for part in f.relative_to(DOCS).parts):
        continue
    if not any(rel == e or rel.startswith(e.rstrip("/") + "/") or fnmatch.fnmatch(rel, e) for e in excluded):
        problems.append(f"docs/{rel} would be published. Add it to docs/_config.yml or to build.py")
# Jekyll hides everything whose path starts with an entry: "site" also hides sitemap.xml, "site/" does not.
for path in published:
    for e in excluded:
        if str(path).startswith(e):
            problems.append(f"{path} would be hidden by the entry {e} in docs/_config.yml")

if problems:
    sys.exit("Website check failed:\n  " + "\n  ".join(problems))
print(f"Website OK: {len(pages)} pages, {len(published)} published files, {size(*published) // 1024} KB in total")
