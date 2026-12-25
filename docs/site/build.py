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


def polar(r, deg, c=160):
    a = math.radians(deg - 90)
    return f"{c + r * math.cos(a):.2f} {c + r * math.sin(a):.2f}"


def arc(r, a, b):
    return f"M{polar(r, a)}A{r} {r} 0 {int(b - a > 180)} 1 {polar(r, b)}"


def dial():
    """The hero ring, with the geometry of home_cycle_dial.dart: 320 unit box,
    r 126, phases clockwise from 12, the next-period range outside the ring."""
    n, day = 28, 360 / 28
    phases = [("menstrual", 1, 5), ("follicular", 6, 14), ("ovulation", 15, 15), ("luteal", 16, 28)]
    out = ['<svg class="ring" viewBox="0 0 320 320" aria-hidden="true">']
    for i in range(n):
        major = i % 7 == 0
        a = (i + .5) * day
        x1, x2 = polar(147, a), polar(153 if major else 150, a)
        out.append(f'<path class="tick{" major" if major else ""}" d="M{x1}L{x2}"/>')
    out.append(f'<path class="range" d="{arc(139, -2.5 * day, 2.5 * day)}"/>')
    for name, a, b in phases:
        out.append(f'<path class="arc" data-p="{name}" pathLength="1" d="{arc(126, (a - 1) * day + 2.6, b * day - 2.6)}"/>')
    out.append('<circle class="hit" cx="160" cy="160" r="126"/>')
    out.append(f'<g class="knob" style="transform:rotate({22.5 * day:.2f}deg)">'
               '<circle class="k3" cx="160" cy="34" r="16"/>'
               '<circle class="k1" cx="160" cy="34" r="14"/><circle class="k2" cx="160" cy="34" r="5.5"/></g>')
    out.append("</svg>")
    return "".join(out)


def garden():
    """One plant per recorded day, in the shapes the companion's garden uses.
    Drawn here so the page has no fake screenshot of it."""
    # Day 1 to 28. "." is a day with nothing recorded: the path simply goes on.
    days = "bbfbc.dgd.cgddgc.dcngf.ncfdn"
    hue = lambda d: "p" if d <= 5 else "f" if d <= 14 else "o" if d == 15 else "l"
    out = ['<svg class="garden" viewBox="0 0 1200 420" preserveAspectRatio="xMidYMax slice" aria-hidden="true">',
           '<circle class="sun" cx="930" cy="120" r="54"/>',
           '<path class="hill h1" d="M0 300C180 210 360 220 540 270S900 330 1200 226V420H0Z"/>',
           '<path class="hill h2" d="M0 356C220 300 420 330 620 340S1000 300 1200 330V420H0Z"/>']
    for i, kind in enumerate(days, 1):
        if kind == ".":
            continue
        x = 34 + (i - 1) * 42
        seed = hashlib.sha256(str(i).encode()).digest()
        h = {"b": 58, "f": 66, "c": 46, "d": 98, "g": 132, "n": 88}[kind] * (0.88 + seed[0] / 255 * .24)
        lean = (seed[1] / 255 - .5) * 12
        base = 352 - 14 * math.sin(x / 1200 * math.pi * 1.6) + seed[2] / 255 * 26
        parts = []
        if kind == "b":      # flow: berry shrub
            parts.append(f'<path class="leaf" d="M0 0C-34 -6 -36 {-h*.8:.0f} 0 {-h:.0f}C36 {-h*.8:.0f} 34 -6 0 0Z"/>')
            for bx, by in ((-13, .42), (9, .3), (12, .62), (-6, .72), (0, .5)):
                parts.append(f'<circle class="bloom" cx="{bx}" cy="{-h*by:.0f}" r="5"/>')
        elif kind == "f":    # pain: sheltering fern
            for s in (-1, 1):
                for k, (dx, dy) in enumerate(((44, .45), (32, .8), (12, 1))):
                    parts.append(f'<path class="blade" d="M0 0Q{s*dx*.3:.0f} {-h*dy:.0f} {s*dx} {-h*dy*.8:.0f}"/>')
        elif kind == "g":    # energy: grass plume
            parts.append(f'<path class="stem" d="M0 0V{-h:.0f}M0 -8Q-12 -40 -18 -58M0 -8Q12 -46 20 -70"/>')
            parts.append(f'<path class="bloom soft" d="M0 {-h+34:.0f}C-10 {-h+16:.0f} -7 {-h-8:.0f} 0 {-h-18:.0f}C7 {-h-8:.0f} 10 {-h+16:.0f} 0 {-h+34:.0f}Z"/>')
        elif kind == "d":    # calm or happy: open daisy
            parts.append(f'<path class="stem" d="M0 0V{-h:.0f}M0 -20Q16 -30 20 -44"/>')
            for k in range(8):
                parts.append(f'<ellipse class="petal" cx="0" cy="{-h-11:.0f}" rx="4.6" ry="10" transform="rotate({k*45} 0 {-h:.0f})"/>')
            parts.append(f'<circle class="heart" cx="0" cy="{-h:.0f}" r="5.5"/>')
        elif kind == "n":    # low sleep or energy: closed night bell
            parts.append(f'<path class="stem" d="M0 0C0 {-h*.7:.0f} 2 {-h:.0f} 16 {-h:.0f}"/>')
            parts.append(f'<path class="bloom" d="M16 {-h-3:.0f}C4 {-h+4:.0f} 7 {-h+20:.0f} 9 {-h+28:.0f}Q16 {-h+22:.0f} 23 {-h+28:.0f}C25 {-h+20:.0f} 28 {-h+4:.0f} 16 {-h-3:.0f}Z"/>')
        else:                # anything else: clover
            for cx, ch in ((-14, .8), (0, 1), (13, .72)):
                parts.append(f'<path class="stem" d="M0 0Q{cx/3:.0f} {-h*ch*.6:.0f} {cx} {-h*ch:.0f}"/>')
                for k in (-60, 60, 180):
                    parts.append(f'<circle class="leaf" cx="{cx}" cy="{-h*ch-6:.0f}" r="6" transform="rotate({k} {cx} {-h*ch:.0f})"/>')
        out.append(f'<g transform="translate({x} {base:.0f})"><g class="plant {hue(i)}" data-x="{x}" data-lean="{lean:.1f}" style="transform:rotate({lean:.1f}deg)">{"".join(parts)}</g></g>')
    out.append("</svg>")
    return "".join(out)


# ── Templating ────────────────────────────────────────────────────────────

def truthy(expr):
    neg = expr.startswith("!")
    expr = expr.lstrip("!")
    val = has_shot(expr[5:]) if expr.startswith("shot:") else bool(CFG[expr])
    return val != neg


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
        if key in ("dial", "garden", "nav_button"):
            return globals()[key]()
        if key == "effective":
            return fmt_date(CFG["effectiveDate"])
        if key in page:
            return str(page[key])
        return str(CFG[key])

    return re.sub(r"\{\{([^{}]+)\}\}", sub, text)



def build():
    """Returns {path relative to docs/: bytes}."""
    files = {}
    css = re.sub(r"/\*.*?\*/", "", (SRC / "css/site.css").read_text(), flags=re.S)
    css = re.sub(r"\n\s*", "\n", css).strip() + "\n"
    files["assets/site.css"] = css.encode()
    js = re.sub(r"^\s*//.*\n", "", (SRC / "js/site.js").read_text(), flags=re.M)
    files["assets/site.js"] = re.sub(r"\n\s+", "\n", js).encode()
    for f in sorted((SRC / "fonts").iterdir()):
        files[f"assets/fonts/{f.name}"] = f.read_bytes()

    base = (SRC / "base.html").read_text()
    symbols = dict(re.findall(r'(?s)(?=<symbol id="i-(\w+)")(<symbol.*?</symbol>)', (SRC / "icons.svg").read_text()))
    ver = {k: hashlib.sha256(files[f"assets/site.{k}"]).hexdigest()[:8] for k in ("css", "js")}
    urls = []
    for src in sorted((SRC / "pages").glob("*.html")):
        head, body = src.read_text().split("\n---\n", 1)
        page = json.loads(head)
        page.setdefault("jsonld", "")
        page.setdefault("robots", "")
        name = src.stem
        path = {"index": "/", "404": "/404.html"}.get(name, f"/{name}/")
        page.update(url=CFG["origin"] + path, css_v=ver["css"], js_v=ver["js"], page_id=name)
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
