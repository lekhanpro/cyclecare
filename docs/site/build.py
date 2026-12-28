#!/usr/bin/env python3
"""Builds the public website into docs/ from the sources in docs/site/.

    python3 docs/site/build.py          write the pages
    python3 docs/site/build.py --check  fail if the committed pages are stale
    python3 docs/site/build.py --list   print every file that is published

Standard library only. GitHub Pages can serve docs/ directly, and pages.yml
uploads exactly the files listed by `--list`, so both routes publish the same
thing. Edit docs/site/, never the generated pages. PLAN and names: README.md.
"""
import datetime
import hashlib
import json
import pathlib
import re
import sys

SRC = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
sys.dont_write_bytecode = True
import pieces  # noqa: E402
import qr  # noqa: E402

OUT = SRC.parent
CFG = json.loads((SRC / "site.json").read_text())


def printed(folder, exts):
    """name: published name, with a fingerprint of the bytes in it."""
    return {p.name: f"{p.stem}.{hashlib.sha256(p.read_bytes()).hexdigest()[:8]}{p.suffix}" for p in sorted((SRC / folder).iterdir()) if p.suffix in exts}


ART = printed("art", {".avif", ".webp", ".png"})
SOUND = printed("sounds", {".ogg", ".m4a"})
SHOTS = OUT / "assets" / "shots"
CFG["state"] = "play" if CFG["playUrl"] else "apk" if CFG["apkUrl"] else "none"


def fmt_date(iso):
    d = datetime.date.fromisoformat(iso)
    return f"{d.day} {d:%B %Y}"


# ── The main button: one place, three honest states ───────────────────────

BUTTON = {
    "none": ("Look inside", "Look inside", "down", "/#today"),
    "apk": ("Get the app", "Get the app", "forward", "/install/"),
    "play": ("Get it on Google Play", "Get the app", "forward", CFG["playUrl"]),
}


def go(label, icon, href, cls=""):
    return f'<a class="btn go{cls}" href="{href}">{label}<span class="ball">{pieces.icon(icon)}</span></a>'


def main_button():
    label, _, icon, href = BUTTON[CFG["state"]]
    return go(label, icon, href)


def bar_button():
    _, label, icon, href = BUTTON[CFG["state"]]
    return go(label, icon, href, " sm")


def dock_button():
    label, _, icon, href = BUTTON[CFG["state"]]
    return f'<a class="fab" href="{href}" aria-label="{label}">{pieces.icon(icon)}</a>'


def state_line():
    return {
        "none": f"Version {CFG['version']} is built. There is no public download yet.",
        "apk": "From this website, not in Google Play yet.",
        "play": 'Also as a file: <a href="/install/">install page</a>.' if CFG["apkUrl"] else "",
    }[CFG["state"]]


def close_button():
    if CFG["state"] == "none":
        ask = f"mailto:{CFG['email']}?subject=When%20is%20CycleCare%20ready%3F"
        return (f'<div class="acts">{go("Ask when it is ready", "mail", ask)}</div>'
                '<p class="small">There is no public download yet. We answer by email and keep no list.</p>')
    code = qr.svg(CFG["origin"] + "/install/", "QR code: the install page")
    return (f'<div class="acts">{main_button()}</div><p class="small">{state_line()}</p>'
            f'<figure class="point">{code}<figcaption class="small">Point your phone here.</figcaption></figure>')


def apk_list():
    rows = "".join(f'<li><a class="more" data-download href="{a["url"]}">{a["name"]}, {a["size"]}{pieces.icon("tray")}</a><code>SHA-256 {a["sha256"]}</code></li>'
                   for a in CFG["apks"])
    return f'<ul class="files">{rows}</ul>'


# ── Templating ────────────────────────────────────────────────────────────

def truthy(expr):
    neg = expr.startswith("!")
    expr = expr.lstrip("!")
    val = CFG["state"] == expr[6:] if expr.startswith("state:") else bool(CFG[expr])
    return val != neg


IF = re.compile(r"\{\{if ([\w:!-]+)\}\}((?:(?!\{\{if ).)*?)(?:\{\{else\}\}((?:(?!\{\{if ).)*?))?\{\{end\}\}", re.S)
OWN = {f.__name__: f for f in (main_button, bar_button, dock_button, state_line, close_button, apk_list)}


def render(text, page):
    while True:
        text, n = IF.subn(lambda m: m[2] if truthy(m[1]) else (m[3] or ""), text)
        if not n:
            break

    def sub(m):
        key = m[1].strip()
        name, _, rest = key.partition(" ")
        if name in OWN:
            return OWN[name]()
        if name in pieces.PIECES:
            args = [p.strip() for p in rest.split("|")] if rest else []
            return pieces.PIECES[name](*args)
        if key == "effective":
            return fmt_date(CFG["effectiveDate"])
        return str(page[key] if key in page else CFG[key])

    return re.sub(r"\{\{([^{}]+)\}\}", sub, text)


# ── Styles and scripts ────────────────────────────────────────────────────

def css():
    text = "".join(p.read_text() for p in sorted((SRC / "css").glob("*.css")))
    themes = {k: " ".join(re.search(rf"/\*{k}\*/(.*?)/\*", text, re.S)[1].split()) for k in ("day", "night")}
    text = re.sub(r"/\*day\*/.*?/\*end\*/", "", text, flags=re.S)
    text = text.replace("@day", themes["day"]).replace("@night", themes["night"])
    text += pieces.accents() + "\n"
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return (re.sub(r"\n\s*", "\n", text).strip() + "\n").encode()


def js(*paths):
    text = "\n".join(p.read_text() for p in paths)
    text = re.sub(r"^\s*//.*\n", "", text, flags=re.M)
    return (re.sub(r"\n\s+", "\n", text).strip() + "\n").encode()


def structured(page, name):
    org = CFG["origin"]
    if name == "index":
        app = {"@type": "MobileApplication", "name": "CycleCare", "description": page["description"], "url": org + "/",
               "operatingSystem": f"Android {CFG['androidVersion']} or later" + (", iOS" if CFG["webApp"] else ""), "applicationCategory": "HealthApplication",
               "softwareVersion": CFG["version"], "offers": {"@type": "Offer", "price": "0", "priceCurrency": "EUR"},
               "author": {"@type": "Person", "name": CFG["developer"]}, "screenshot": org + "/assets/shots/today-light-540.webp"}
        if CFG["playUrl"]:
            app["installUrl"] = CFG["playUrl"]
        graph = [app, {"@type": "WebSite", "name": "CycleCare", "url": org + "/"}]
    elif name == "404":
        return ""
    else:
        graph = [{"@type": "BreadcrumbList", "itemListElement": [
            {"@type": "ListItem", "position": 1, "name": "CycleCare", "item": org + "/"},
            {"@type": "ListItem", "position": 2, "name": page.get("crumb", page["title"]), "item": page["url"]}]}]
    return ('<script type="application/ld+json">' + json.dumps({"@context": "https://schema.org", "@graph": graph}, ensure_ascii=False)
            + "</script>\n")


def build():
    """Returns {path relative to docs/: bytes}."""
    files = {}
    files["assets/site.css"] = css()
    files["assets/tier.js"] = js(SRC / "js/tier.js")
    files["assets/site.js"] = js(SRC / "js/core.js", SRC / "js/field.js")
    files["assets/stage.js"] = (SRC / "js/stage.js").read_bytes()
    for name, out in ART.items():
        files[f"assets/art/{out}"] = (SRC / "art" / name).read_bytes()
    for name, out in SOUND.items():
        files[f"assets/sounds/{out}"] = (SRC / "sounds" / name).read_bytes()
    for f in sorted((SRC / "fonts").iterdir()):
        files[f"assets/fonts/{f.name}"] = f.read_bytes()
    for name in pieces.used_symbols():
        files[f"assets/symbols/{name}.svg"] = pieces.symbol_file(name)
    ver = {k: hashlib.sha256(files[f"assets/{k}"]).hexdigest()[:8] for k in ("site.css", "tier.js", "site.js", "stage.js")}

    base = (SRC / "base.html").read_text()
    icons = dict(re.findall(r'(?s)(?=<symbol id="i-(\w+)")(<symbol.*?</symbol>)', (SRC / "icons.svg").read_text()))
    urls = []
    for src in sorted((SRC / "pages").glob("*.html")):
        head, body = src.read_text().split("\n---\n", 1)
        page = json.loads(render(head, {}))
        name = src.stem
        for key in ("robots", "nav"):
            page.setdefault(key, "")
        page.setdefault("social", "social")
        page.setdefault("social_alt", "The period tracker that minds its own business. A pink flower opens inside a ring of glass with 28 beads.")
        path = {"index": "/", "404": "/404.html"}.get(name, f"/{name}/")
        page.update(url=CFG["origin"] + path, page_id=name, css_v=ver["site.css"], js_v=ver["site.js"], tier_v=ver["tier.js"])
        page["jsonld"] = structured(page, name)
        page["head_nav"] = pieces.head_nav(name)
        page["gl"] = '<canvas id="gl" aria-hidden="true"></canvas>\n' if name == "index" else ""
        page["ring_text"] = "<b>1</b>" if name == "index" else '<svg class="i" viewBox="0 0 24 24"><path d="M7.500 9.500h9M7.500 14.500h9"/></svg>'
        page["data"] = pieces.data(ver["stage.js"]) if name == "index" else ""
        page["content"] = render(body, page)
        out = render(base, page)
        used = sorted(set(re.findall(r'href="#i-(\w+)"', out)))
        out = out.replace("<!--sprite-->", '<svg hidden xmlns="http://www.w3.org/2000/svg">' + "".join(icons[u] for u in used) + "</svg>")
        if "{{" in out:
            sys.exit(f"Unfilled placeholder in {name}: {out[out.index('{{'):][:80]}")
        where = "index.html" if name == "index" else "404.html" if name == "404" else f"{name}/index.html"
        files[where] = re.sub(r"\n{2,}", "\n", out).encode()
        if name == "iphone" and not CFG["webApp"]:
            del files[where]
        elif name != "404":
            urls.append(page["url"])
    files["sitemap.xml"] = ('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
                            + "".join(f"  <url><loc>{u}</loc><lastmod>{CFG['effectiveDate']}</lastmod></url>\n" for u in sorted(urls))
                            + "</urlset>\n").encode()
    files["robots.txt"] = f"User-agent: *\nAllow: /\n\nSitemap: {CFG['origin']}/sitemap.xml\n".encode()
    return files


# Published but not generated by this script.
STATIC = ["CNAME", "assets/cyclecare-icon.svg", "assets/cyclecare-icon-512.png", "assets/social.png", "assets/social-two.png"]


def published(files):
    pictures = [p for p in (OUT / "assets/shots").rglob("*.*") if "/symbols/" not in str(p)]
    # The web app: tool/web/build.py makes the folder, and app/files.json lists what belongs in it.
    app = [p for p in (OUT / "app").rglob("*") if p.is_file()] if CFG["webApp"] else []
    return sorted(set(files) | set(STATIC) | {str(p.relative_to(OUT)) for p in [*pictures, *app]})


pieces.setup(CFG, ART, {k: f"/assets/sounds/{v}" for k, v in SOUND.items()})

if __name__ == "__main__":
    built = build()
    if "--list" in sys.argv:
        print("\n".join(published(built)))
    elif "--check" in sys.argv:
        stale = [p for p, b in built.items() if not (OUT / p).exists() or (OUT / p).read_bytes() != b]
        if stale:
            sys.exit("Stale website files, run python3 docs/site/build.py:\n  " + "\n  ".join(stale))
        print(f"{len(built)} website files are up to date")
    else:
        for folder in ("art", "sounds", "symbols"):
            for old in (OUT / "assets" / folder).glob("*"):
                if str(old.relative_to(OUT)) not in built:
                    old.unlink()
        for p, b in built.items():
            (OUT / p).parent.mkdir(parents=True, exist_ok=True)
            (OUT / p).write_bytes(b)
        print(f"Wrote {len(built)} files to {OUT}")
        if pieces.MISSING:
            print("Stand-ins for pictures that are not in yet:", ", ".join(sorted(set(pieces.MISSING))))
