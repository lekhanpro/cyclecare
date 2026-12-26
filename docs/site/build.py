#!/usr/bin/env python3
"""Builds the public website into docs/ from the sources in docs/site/.

    python3 docs/site/build.py          write the pages
    python3 docs/site/build.py --check  fail if the committed pages are stale

Standard library only. GitHub Pages can serve docs/ directly, and pages.yml
uploads exactly the files listed by `--list`, so both routes publish the same
thing. Edit docs/site/, never the generated pages.
"""
import datetime
import hashlib
import json
import math
import pathlib
import re
import sys

SRC = pathlib.Path(__file__).resolve().parent
OUT = SRC.parent
CFG = json.loads((SRC / "site.json").read_text())
SHOTS = OUT / "assets" / "shots"
WIDTHS = (360, 540, 720)


def fmt_date(iso):
    d = datetime.date.fromisoformat(iso)
    return f"{d.day} {d:%B %Y}"


# ── Pieces ────────────────────────────────────────────────────────────────

def icon(name):
    return f'<svg class="i" aria-hidden="true"><use href="#i-{name}"/></svg>'


def has_shot(name):
    return (SHOTS / f"{name}-light-{WIDTHS[0]}.webp").exists()


def shot(name, alt, sizes, eager=""):
    """A light/dark, AVIF/WebP screenshot. Missing slots are a build error, so
    a page never ships a broken image; wrap optional ones in {{if shot:x}}."""
    if not has_shot(name):
        sys.exit(f"No encoded screenshot for '{name}'. Run encode_shots.py.")

    def srcset(theme, ext):
        return ", ".join(f"/assets/shots/{name}-{theme}-{w}.{ext} {w}w" for w in WIDTHS)

    dark = (SHOTS / f"{name}-dark-{WIDTHS[0]}.webp").exists()
    out = ["<picture>"]
    for theme in (["dark"] if dark else []) + ["light"]:
        media = ' media="(prefers-color-scheme: dark)"' if theme == "dark" else ""
        for ext in ("avif", "webp"):
            out.append(f'<source type="image/{ext}"{media} srcset="{srcset(theme, ext)}" sizes="{sizes}">')
    load = 'fetchpriority="high"' if eager else 'loading="lazy" decoding="async"'
    out.append(f'<img src="/assets/shots/{name}-light-540.webp" width="780" height="1688" alt="{alt}" {load}>')
    out.append("</picture>")
    return "".join(out)


def get_button(kind="primary"):
    """The one download control. With no URL set it is a plain status, because
    a link that goes nowhere is worse than no link."""
    if CFG["playUrl"]:
        return f'<a class="btn {kind}" href="{CFG["playUrl"]}">Get it on Google Play</a>'
    if CFG["apkUrl"]:
        size = f', {CFG["apkSize"]}' if CFG["apkSize"] else ""
        return f'<a class="btn {kind}" href="{CFG["apkUrl"]}">Download the APK{size}</a>'
    return '<span class="btn soon">Coming to Google Play</span>'


def nav_button():
    """Nothing in the bar until there is something to get."""
    url = CFG["playUrl"] or CFG["apkUrl"]
    return f'<a class="btn primary small" href="{url}">Get the app</a>' if url else ""


def sym(name):
    """One of the app's own symbols, next to words that already say it."""
    if not (SRC / "symbols" / f"{name}.svg").exists():
        sys.exit(f"No symbol '{name}'. Add it to tool/site/make_symbols.py.")
    return f'<img src="/assets/symbols/{name}.svg" width="68" height="68" alt="" loading="lazy" decoding="async">'


STILL_ALT = {
    "hero": "A clay rabbit sits in a ring of clay stones. Seven of the stones are glass.",
    "range": "The ring face on: rose stones for a period, pale clay for recorded days, and glass where the next period could start, with a heart in the middle.",
    "tell": "Seven clay stones in a row. Three small pellets are pressed into the last one.",
    "stage": "The ring for somebody who is tracking, with a short stretch of glass.",
    "year": "Eleven rings of clay stones stacked into a slightly uneven pot.",
    "garden": "The clay pot full of flowers, with a bear, a cat, a rabbit and a fox beside it.",
}


def still(name):
    """What a scene looks like at rest. Everybody without the moving version
    sees these: reduced motion, saved data, no WebGL, no script."""
    if not (SRC / "media" / f"still-{name}-900.avif").exists():
        return ""
    srcset = lambda ext: ", ".join(f"/assets/media/still-{name}-{w}.{ext} {w}w" for w in (500, 900, 1500))
    sizes = "(max-width: 860px) 150vw, 1100px" if name == "hero" else "(max-width: 860px) 100vw, 900px"
    load = 'fetchpriority="high"' if name == "hero" else 'loading="lazy" decoding="async"'
    return (f'<picture class="still"><source type="image/avif" srcset="{srcset("avif")}" sizes="{sizes}">'
            f'<img src="/assets/media/still-{name}-900.webp" srcset="{srcset("webp")}" sizes="{sizes}" width="900" height="900" alt="{STILL_ALT[name]}" {load}></picture>')


# ── Templating ────────────────────────────────────────────────────────────

def truthy(expr):
    neg = expr.startswith("!")
    expr = expr.lstrip("!")
    val = has_shot(expr[5:]) if expr.startswith("shot:") else bool(PAGE.get(expr, CFG.get(expr)))
    return val != neg


PAGE = {}
IF = re.compile(r"\{\{if ([\w:!-]+)\}\}((?:(?!\{\{if ).)*?)(?:\{\{else\}\}((?:(?!\{\{if ).)*?))?\{\{end\}\}", re.S)


def render(text, page):
    while True:
        text, n = IF.subn(lambda m: m[2] if truthy(m[1]) else (m[3] or ""), text)
        if not n:
            break

    def sub(m):
        key = m[1].strip()
        if key.startswith("icon "):
            return icon(key[5:])
        if key.startswith("shot "):
            return shot(*[p.strip() for p in key[5:].split("|")])
        if key.startswith("get"):
            return get_button(*key.split()[1:])
        if key == "nav_button":
            return nav_button()
        if key.startswith("sym "):
            return sym(key[4:])
        if key.startswith("still "):
            return still(key[6:])
        if key == "effective":
            return fmt_date(CFG["effectiveDate"])
        if key in page:
            return str(page[key])
        return str(CFG[key])

    return re.sub(r"\{\{([^{}]+)\}\}", sub, text)



def build():
    """Returns {path relative to docs/: bytes}."""
    files = {}
    for name in ("site", "home"):
        css = re.sub(r"/\*.*?\*/", "", (SRC / f"css/{name}.css").read_text(), flags=re.S)
        css = re.sub(r"\n\s*", "\n", css).strip() + "\n"
        files[f"assets/{name}.css"] = css.encode()
    js = re.sub(r"^\s*//.*\n", "", (SRC / "js/home.js").read_text(), flags=re.M)
    files["assets/home.js"] = re.sub(r"\n\s+", "\n", js).encode()
    for name in ("coil", "demo"):
        files[f"assets/{name}.js"] = (SRC / f"js/{name}.min.js").read_bytes()
    files["assets/js.js"] = b"document.documentElement.classList.add('js')\n"
    for folder in ("media", "symbols"):
        for f in sorted((SRC / folder).iterdir()):
            files[f"assets/{folder}/{f.name}"] = f.read_bytes()
    for f in sorted((SRC / "fonts").iterdir()):
        files[f"assets/fonts/{f.name}"] = f.read_bytes()

    base = (SRC / "base.html").read_text()
    symbols = dict(re.findall(r'(?s)(?=<symbol id="i-(\w+)")(<symbol.*?</symbol>)', (SRC / "icons.svg").read_text()))
    ver = lambda name: f"/assets/{name}?v=" + hashlib.sha256(files[f"assets/{name}"]).hexdigest()[:8]
    urls = []
    for src in sorted((SRC / "pages").glob("*.html")):
        head, body = src.read_text().split("\n---\n", 1)
        page = json.loads(head)
        page.setdefault("jsonld", "")
        page.setdefault("robots", "")
        name = src.stem
        path = {"index": "/", "404": "/404.html"}.get(name, f"/{name}/")
        page.update(url=CFG["origin"] + path, css=ver("site.css"), home_css=ver("home.css"), home_js=ver("home.js"),
                    coil=ver("coil.js"), demo=ver("demo.js"), page_id=name)
        page.setdefault("home", False)
        PAGE.clear()
        PAGE.update(page)
        page["content"] = render(body, page)
        for item in ("features", "partner", "privacy", "support"):
            page["cur_" + item] = ' aria-current="page"' if item == name else ""
        html = render(base, page)
        used = sorted(set(re.findall(r'href="#i-(\w+)"', html)))
        html = html.replace("<!--sprite-->", '<svg hidden xmlns="http://www.w3.org/2000/svg">' + "".join(symbols[u] for u in used) + "</svg>")
        if "{{" in html:
            sys.exit(f"Unfilled placeholder in {name}")
        out = "index.html" if name == "index" else "404.html" if name == "404" else f"{name}/index.html"
        files[out] = html.encode()
        if name != "404":
            urls.append(page["url"])
    lastmod = CFG["effectiveDate"]
    files["sitemap.xml"] = ('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
                            + "".join(f"  <url><loc>{u}</loc><lastmod>{lastmod}</lastmod></url>\n" for u in sorted(urls))
                            + "</urlset>\n").encode()
    files["robots.txt"] = f"User-agent: *\nAllow: /\n\nSitemap: {CFG['origin']}/sitemap.xml\n".encode()
    return files


# Published but not generated by this script.
STATIC = ["CNAME", "assets/cyclecare-icon.svg", "assets/cyclecare-icon-512.png", "assets/cyclecare-social-preview.png"]


def published(files):
    return sorted(set(files) | set(STATIC) | {str(p.relative_to(OUT)) for p in SHOTS.glob("*.*")})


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
        for p, b in built.items():
            (OUT / p).parent.mkdir(parents=True, exist_ok=True)
            (OUT / p).write_bytes(b)
        print(f"Wrote {len(built)} files to {OUT}")
