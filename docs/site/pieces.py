"""The parts of the pages that are made, not written: pictures, the ring, the note, the garden.

Every date and app sentence in here comes from demo/demo.json, which the app's own code wrote.
"""
import datetime
import json
import math
import pathlib
import re
import sys

SRC = pathlib.Path(__file__).resolve().parent
SHOTS = SRC.parent / "assets" / "shots"
SYMBOLS = SRC.parent.parent / "tool" / "symbols"
DEMO = json.loads((SRC / "demo/demo.json").read_text())
ART = {"manifest": {}, "files": {}}
CFG = {}


def setup(cfg, art_json, _html):
    CFG.update(cfg)
    ART.update(art_json)


def day_month(iso, long=False, month=True):
    d = datetime.date.fromisoformat(iso)
    return f"{d.day} {d:%B}" if long else f"{d.day} {d:%b}" if month else str(d.day)


def span(a, b, long=False):
    same = a[:7] == b[:7]
    return f"{day_month(a, long, not same)} to {day_month(b, long)}"


# ── Pictures ──────────────────────────────────────────────────────────────

def icon(name):
    return f'<svg class="i" aria-hidden="true"><use href="#i-{name}"/></svg>'


def art(key):
    for ext in ("", ".avif", ".webp", ".png"):
        if key + ext in ART["files"]:
            return "/assets/art/" + ART["files"][key + ext]
    sys.exit(f"No picture '{key}' in art.json. Run import_art.py.")


def has(key):
    return any(key + e in ART["files"] for e in ("", ".avif", ".webp", ".png"))


DARK, TALL = "(prefers-color-scheme: dark)", "(max-aspect-ratio: 95/100)"
# picture: (light, dark, alt). The words say what the picture tells you.
STILLS = {
    "hero": ("hero_day", "hero_night", "A handmade miniature room: a round window over a lake, a lamp on three books, two mugs and a knitted hot water bottle on the sill, and Luna, a small clay bunny."),
    "lake": ("lake_gold", "lake_night", "The lake outside the window, with hills and a small cottage."),
    "dusk": ("room_dusk", "room_dusk", "The room at dusk, with the lamp lit."),
    "offline": ("offline_on", "offline_on", "The room at night. The lamp is on, and across the lake the cottage is lit."),
    "offline_off": ("offline_off", "offline_off", "The same room. The cottage across the lake is dark, and the lamp is still on."),
    "garden": ("garden_first", "garden_first", "A bed of earth by the lake with 24 plants in it and four empty places. Luna, Miso, Maple and Pip sit in front."),
}


def still(name, kind="", lazy=None):
    light, dark, alt = STILLS[name]
    out = [f'<picture class="still {kind} st-{name}">']
    for theme, file in (("dark", dark), ("light", light)):
        if theme == "dark" and dark == light:
            continue
        for shape in ("tall", "desk"):
            for ext, kind_ in (("avif", "avif"), ("webp", "webp")):
                key = f"{shape}/{file}.{ext}"
                if key not in ART["files"]:
                    continue
                media = " and ".join(([DARK] if theme == "dark" else []) + ([TALL] if shape == "tall" else []))
                attr = f' media="{media}"' if media else ""
                big = f"{shape}/{file}_2x.{ext}"
                srcset = f'{art(key)} 1440w, {art(big)} 2160w" sizes="max(100vw, 160vh)' if big in ART["files"] else art(key)
                out.append(f'<source type="image/{kind_}"{attr} srcset="{srcset}"{" data-dark" if theme == "dark" else ""}>')
    load = 'fetchpriority="high"' if name == "hero" else 'loading="lazy" decoding="async"'
    out.append(f'<img src="{art(f"desk/{light}.webp")}" width="1680" height="1050" alt="{alt}" {load}></picture>')
    return "".join(out)


def screen(name, alt, eager="", sizes="(max-aspect-ratio: 95/100) 34vh, 42vh"):
    out = ["<picture>"]
    for theme in ("dark", "light"):
        media = f' media="{DARK}" data-dark' if theme == "dark" else ""
        srcset = ", ".join(f"/assets/shots/{name}-{theme}-{w}.avif {w}w" for w in (360, 540, 780))
        out.append(f'<source type="image/avif"{media} srcset="{srcset}" sizes="{sizes}">')
        if theme == "dark":
            out.append(f'<source type="image/webp"{media} srcset="/assets/shots/{name}-dark-540.webp">')
    load = "" if eager else ' loading="lazy" decoding="async"'
    out.append(f'<img src="/assets/shots/{name}-light-540.webp" width="780" height="1688" alt="{alt}"{load}></picture>')
    return "".join(out)


def framed(name, alt, theme="", sizes="(max-width: 700px) 70vw, 330px"):
    s = screen(name, alt, "", sizes)
    return f'<div class="scr">{always_dark(s, name) if theme else s}</div>'


def phone(name, alt):
    return f'<figure class="ph free own">{framed(name, alt)}</figure>'


def crop(name, alt, w, h):
    s = f"/assets/shots/{name}"
    return (f'<picture><source type="image/avif" media="{DARK}" data-dark srcset="{s}-dark.avif"><source type="image/webp" media="{DARK}" data-dark srcset="{s}-dark.webp">'
            f'<source type="image/avif" srcset="{s}-light.avif"><img class="crop" src="{s}-light.webp" width="{w}" height="{h}" alt="{alt}" loading="lazy" decoding="async"></picture>')


def window(hour):
    """The round window at a page's own hour, for the head of an inner page."""
    return (f'<picture class="porthole"><source type="image/avif" srcset="{art(f"round_{hour}.avif")}">'
            f'<img src="{art(f"round_{hour}.webp")}" width="840" height="840" alt="" fetchpriority="high"></picture>')


# ── The ring, the line, the month ─────────────────────────────────────────

RING = DEMO["ring"]


def nth(iso):
    return (datetime.date.fromisoformat(iso) - datetime.date.fromisoformat(RING[0]["date"])).days + 1


FERTILE = (nth(RING[22]["mostFertileFrom"]), nth(RING[22]["mostFertileTo"]))
OVULATION = nth(RING[22]["ovulation"])


def tone(day):
    return "p" if day <= 5 else "o" if day == OVULATION else "f" if FERTILE[0] <= day <= FERTILE[1] else "e" if day < FERTILE[0] else "l"


def ring_words(day):
    r = RING[day - 1]
    dates = span(r["from"], r["to"])
    if day <= 5:
        first, second = "Period", f"Next estimated {dates}"
    else:
        first, second = f"Period in about {r['days']} day{'s' if r['days'] != 1 else ''}", f"Estimated {dates}"
    third = "Estimated ovulation" if day == OVULATION else "Estimated fertile days" if tone(day) == "f" else ""
    return [first, second, third]


def ring_day(day):
    a, b, c = ring_words(int(day))
    return f'<b>Day <span>{day}</span></b> <span class="r1">{a}</span> <span class="r2">{b}</span> <span class="r3">{c}</span>'


def bead(x, y, r, day, ahead=False):
    return f'<g class="bd t-{tone(day)}{" ahead" if ahead else ""}"><circle cx="{x:.1f}" cy="{y:.1f}" r="{r}"/><circle class="gl" cx="{x - r * .3:.1f}" cy="{y - r * .36:.1f}" r="{r * .3:.1f}"/></g>'


def dial():
    out = ['<svg class="beads" viewBox="0 0 320 320" aria-hidden="true"><circle class="chan" cx="160" cy="160" r="134"/>']
    for d in range(1, 29):
        a = (d - .5) / 28 * math.tau - math.pi / 2
        out.append(bead(160 + 134 * math.cos(a), 160 + 134 * math.sin(a), 13, d))
    out.append('<g class="mark" style="rotate:289.3deg"><circle cx="160" cy="26" r="16.5"/></g></svg>')
    return "".join(out)


def ring_line():
    beads = "".join(bead(14 + (d - 1) * 28, 18, 12.4, d, d > 23) for d in range(1, 29))
    return f'<svg class="beads own" viewBox="0 0 784 36" role="img" aria-label="The same 28 beads in one line, day 1 to day 28.">{beads}</svg>'


def ring_month():
    out = ['<svg class="beads own" viewBox="0 0 308 178" role="img" aria-label="The same beads in four rows of seven. The days after day 23 are see-through.">']
    for d in range(1, 29):
        x, y = 22 + (d - 1) % 7 * 44, 22 + (d - 1) // 7 * 44
        out.append(bead(x, y, 19, d, d > 23) + f'<text x="{x}" y="{y + 5}">{d}</text>')
    return "".join(out) + "</svg>"


# ── A range that widens ───────────────────────────────────────────────────

def vary():
    names = (("hardly", "Hardly"), ("bit", "A bit"), ("lot", "A lot"))
    v = DEMO["vary"]
    first = min(v[k]["from"] for k, _ in names)
    zero = datetime.date.fromisoformat(first) - datetime.timedelta(days=2)
    pos = lambda iso: (datetime.date.fromisoformat(iso) - zero).days
    total = max(pos(v[k]["to"]) for k, _ in names) + 3
    radios = "".join(f'<label><input type="radio" name="vary" value="{k}"{" checked" if i == 0 else ""}><span>{t}</span></label>' for i, (k, t) in enumerate(names))
    lines = "".join(f'<p class="when" data-v="{k}"{"" if i == 0 else " hidden"}><span class="nojs">{t}: </span><span class="num">{span(v[k]["from"], v[k]["to"], True)}</span></p>'
                    for i, (k, t) in enumerate(names))
    sets = {k: [pos(v[k]["from"]), pos(v[k]["likely"]), pos(v[k]["to"])] for k, _ in names}
    a, m, b = sets["hardly"]
    beads = "".join(f'<i style="--n:{n}"{" class=on" if a <= n <= b else ""}{" data-m" if n == m else ""}><span>{(zero + datetime.timedelta(days=n)).day}</span></i>' for n in range(total))
    return (f'<fieldset class="vary js-only"><legend>How much do your cycles vary?</legend><div class="pick">{radios}</div></fieldset>'
            f'<div class="range" aria-live="polite"><p class="t1">Next period</p>{lines}</div>'
            f'<div class="days-row" aria-hidden="true" style="--t:{total}" data-sets=\'{json.dumps(sets)}\'>{beads}</div>'
            '<div class="est-small"><p>The solid bead is the most likely day.</p><p>Worked out by the app’s own code from made-up cycles.</p>'
            '<p>Not birth control. No day in the app is free of pregnancy risk.</p>'
            f'<p><a class="more" href="/how-estimates-work/">How the estimate works{icon("forward")}</a></p></div>')


# ── Words become pictures ─────────────────────────────────────────────────

SYMBOL = {"sleepHours": "sleep", "waterMl": "water", "medicineName": "medicine_taken", "painLevel|4": "pain_moderate",
          "Cramps": "cramps", "Sad": "sad", "Happy": "happy", "Running": "running", "Tired": "tired", "Bloating": "bloating",
          "flow|Light": "flow_light", "Back pain": "back_pain", "Anxious": "anxious", "Yoga": "yoga"}


def symbol_of(e):
    return SYMBOL.get(e["field"]) or SYMBOL.get(f'{e["field"]}|{e["value"] or e["label"]}') or SYMBOL[e["label"]]


def words():
    out = []
    for i, s in enumerate(DEMO["words"]):
        text, spots = s["text"], []
        for n, e in enumerate(s["entries"]):
            at = text.index(e["words"])
            spots.append((at, at + len(e["words"]), n))
        line, last = "", 0
        for a, b, n in sorted(spots):
            line += text[last:a] + f'<mark data-w="{n}">{text[a:b]}</mark>'
            last = b
        line += text[last:]
        chips = "".join(f'<li data-w="{n}"><img src="/assets/symbols/{symbol_of(e)}.svg" width="48" height="48" alt=""><span>{"Light flow" if e["field"] == "flow" else e["label"]}</span></li>'
                        for n, e in enumerate(s["entries"]))
        left = f'<p class="small">“No {s["leftOut"][0].lower()}” is understood too: nothing is recorded for it.</p>' if s["leftOut"] else ""
        out.append(f'<div class="say" data-say{"" if i == 0 else " hidden"}><blockquote class="paper hand">{line}</blockquote><div class="logrow"><p class="t1">Your log</p><ul>{chips}</ul>{left}</div></div>')
    return ('<div class="says" id="says">' + "".join(out)
            + f'<p class="again js-only"><button class="btn quiet sm" type="button" id="say-next">Try another{icon("again")}</button></p></div>')


def used_symbols():
    return sorted({symbol_of(e) for s in DEMO["words"] for e in s["entries"]})


def symbol_file(name):
    """The app's own picture with its colours written in, so it stands alone."""
    sys.path.insert(0, str(SYMBOLS))
    from palette import ALPHA, COLOURS, DISC
    src = (SYMBOLS / "svg" / f"{name}.svg").read_text()
    disc = re.search(r'data-disc="(\w+)"', src)
    fill = DISC[disc[1] if disc else "violet"][0]
    body = re.sub(r"^.*?<svg[^>]*>|</svg>\s*$", "", src, flags=re.S)
    used = {c for group in re.findall(r'class="([^"]+)"', body) for c in group.split()}
    rules = ""
    for c in sorted(used):
        if c in COLOURS:
            rules += f".{c}{{fill:{COLOURS[c]}}}"
        elif c in ALPHA:
            rules += f".{c}{{fill:{ALPHA[c][0]};fill-opacity:{ALPHA[c][1]}}}"
        elif c.startswith("l-") and c[2:] in COLOURS:
            rules += f".{c}{{fill:none;stroke:{COLOURS[c[2:]]};stroke-linecap:round;stroke-linejoin:round}}"
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><style>{rules}</style><clipPath id="c"><circle cx="24" cy="24" r="24"/></clipPath>'
            f'<g clip-path="url(#c)"><rect width="48" height="48" fill="{fill}"/>{body.strip()}</g></svg>\n').encode()


# ── Six cycles, lined up ──────────────────────────────────────────────────

def patterns():
    step, left = 25, 74
    rows = (("Jul", -3, (-4, -2)), ("Aug", 2, (-3, -2, -1)), ("Sep", -5, (-5, -3)), ("Oct", 5, (-2, -1)), ("Nov", -1, (-4, -3, -1)), ("Dec", 4, (-3, -1)))
    out = ['<svg class="pat" viewBox="0 0 900 372" role="img" aria-label="Six cycles, one line each, moved so that every period starts at the same place. In all six, tender breasts were logged in the five days before.">',
           f'<g class="pat-band"><rect x="{left + 11 * step - 12}" y="4" width="{5 * step}" height="322" rx="16"/><text x="{left + 13 * step}" y="356">5 days before</text><text x="{left + 18 * step}" y="356">Period</text></g>']
    for i, (month, off, dots) in enumerate(rows):
        y = 34 + i * 53
        out.append(f'<text class="mon" x="0" y="{y + 6}">{month}</text><g class="row" style="--off:{off * step}px">')
        for d in range(-16, 17):
            x = left + (d + 16) * step
            if 0 <= d <= 4:
                out.append(f'<rect class="per" x="{x - 9}" y="{y - 11}" width="18" height="22" rx="8"/>')
            else:
                out.append(f'<path class="tk" d="M{x} {y - 7}v14"/>')
            if d in dots:
                out.append(f'<circle class="dot" cx="{x}" cy="{y}" r="8.5"/>')
        out.append("</g>")
    return "".join(out) + '</svg><p class="key small"><span><i class="k-dot"></i>Tender breasts logged</span><span><i class="k-per"></i>Period</span></p>'


# ── Seven stages of life ──────────────────────────────────────────────────

STAGES = (
    ("periods", "Periods", "Dates, symptoms, reminders.", "Day 3 of a period. The next one is estimated 19 to 23 January."),
    ("irregular", "Irregular cycles", "Wider ranges, or no date at all when there is no honest one.", "Period in about 10 days, estimated 30 December to 11 January: a wide range."),
    ("conceive", "Trying for a baby", "Ovulation tests, temperature and an estimated fertile window.", "Most fertile days in about 2 days. You could be fertile already."),
    ("pregnant", "Pregnancy", "Week by week. Period estimates stop.", "24 weeks and 3 days, 109 days to go."),
    ("after-loss", "After a birth or a loss", "Estimates stay off until your periods return.", "No estimates for now. Estimates are paused until your periods return."),
    ("perimenopause", "Perimenopause", "Hot flushes, sleep, and cycles that do what they like.", "Cycle day 52. It has been a while since the last recorded period."),
    ("off", "None of that", "Turn predictions off and keep a private log.", "Cycle day 23. You turned period predictions off."),
)


def stages():
    keys = "".join(f'<li><button type="button" data-stage="{k}" id="st-{k}"{" class=on" if i == 0 else ""}><b>{t}.</b> <span>{d}</span></button></li>' for i, (k, t, d, _) in enumerate(STAGES))
    screens = "".join(f'<div data-screen="{k}"{"" if i == 0 else " class=late hidden"}>{screen("stage-" + k, "The Today screen: " + a, "", "(max-width: 700px) 62vw, 300px")}</div>' for i, (k, _, _, a) in enumerate(STAGES))
    return f'<div class="sheet"><ul class="tabs" id="stage-tabs">{keys}</ul></div><figure class="stage-ph"><div class="ph free" id="stage-phone"><div class="scr">{screens}</div></div></figure>'


# ── The note ──────────────────────────────────────────────────────────────

def note():
    n, late = DEMO["note"], DEMO["late"]
    assert late["noEstimate"] and late["cycleDay"] is None and late["part"] is None
    helps = ", ".join(n["helps"])
    helps = helps[0] + helps[1:].lower()
    lines = (("phase", True, "Phase and day", f'{n["part"]}. Day {n["cycleDay"]}.'),
             ("est", True, "Period estimate", f'Next period in {n["inFrom"]} to {n["inTo"]} days, {span(n["from"], n["to"])}. An estimate.'),
             ("mood", False, "Today’s mood", f'{n["mood"]}.'),
             ("help", False, "What helps me", f"{helps}."))
    sw = "".join(f'<label class="sw"><input type="checkbox" role="switch" data-ln="{k}"{" checked" if on else ""}><span>{t}</span></label>' for k, on, t, _ in lines)
    plain = "".join(f"<li>{t}: {'on' if on else 'off'}</li>" for _, on, t, _ in lines)
    ink = "".join(f'<p class="ln{" on" if on else ""}" data-ln="{k}"{"" if on else " hidden"}><span>{x}</span></p>' for k, on, _, x in lines)
    return (f'<div class="can stack"><h3 class="d3">What Sam can see</h3><div class="js-only">{sw}</div><ul class="nojs plain">{plain}</ul>'
            f'<p class="locked">{icon("lock")}<span>Daily notes, sex, tests, weight and medication. These have no switch. They cannot be shared.</span></p>'
            f'<button class="btn quiet js-only" type="button" id="late" aria-pressed="false">What if I am late?</button></div>'
            f'<div class="note"><div class="paper big" id="note" aria-live="polite"><p class="to">Asha, today</p>'
            f'<p class="ln" data-ln="late" hidden><span>No estimate right now.</span></p>{ink}<p class="ln" data-ln="none" hidden><span>No update right now.</span></p></div>'
            '<p class="under-note" id="late-note"><span class="nojs">If a period is late, the note only says “No estimate right now”. </span><span class="lt">They are not told that it is late.</span></p></div>')


# ── The walk along the sill ───────────────────────────────────────────────

def film(shape):
    return sorted(k for k in ART["files"] if re.fullmatch(rf"sill/{shape}/f\d+\.avif", k))


def sill():
    pics = []
    for i, alt in enumerate(("A folded note with a red wax heart, a candle and a lamp on three linen books.", "The phone lies face down on the sill, below the window.", "Two mugs that nearly touch, next to a knitted hot water bottle.")):
        srcs = []
        for shape in ("tall", "desk"):
            frames = film(shape)
            f = frames[round((len(frames) - 1) * (0, .62, 1)[i])]
            srcs.append((shape, f))
        tall, desk = srcs[0][1], srcs[1][1]
        pics.append(f'<picture class="fr"><source media="{TALL}" srcset="{art(tall)}"><img src="{art(desk)}" width="1440" height="900" alt="{alt}" loading="lazy" decoding="async"></picture>')
    return "".join(pics)


# ── A card ────────────────────────────────────────────────────────────────

CARDS = ("Which photo of us was never taken, and should have been?", "Fetch one blanket. Share it badly.",
         "You may switch off one sound for ever. Which one goes?", "There is a door in the wall that was not there yesterday. Who opens it?",
         "What did you tell a friend about me, early on?", "You get your own chat show. What is it called, and who is on first?",
         "Turn off the big light. Give it a minute before anybody speaks.", "When did a plan of ours fall apart and turn out better?")


def cards():
    return ('<div class="deck-copy stack"><p class="d3">Take one.</p><p class="t2">Works on one phone. No code, no connection.</p>'
            f'<p class="js-only"><button class="btn quiet" type="button" id="card-next">Another one{icon("again")}</button></p></div>'
            f'<div class="deck" id="deck" data-cards=\'{json.dumps(CARDS, ensure_ascii=False)}\'>'
            '<div class="card c5" aria-hidden="true"></div><div class="card c4" aria-hidden="true"></div><div class="card c3" aria-hidden="true"></div>'
            f'<div class="card c2" aria-hidden="true"><p class="hand"></p></div><div class="card c1" id="card"><p class="hand" aria-live="polite">{CARDS[0]}</p></div></div>'
            f'<ul class="nojs plain cards-list">{"".join(f"<li>{c}</li>" for c in CARDS[1:4])}</ul>')


# ── The garden ────────────────────────────────────────────────────────────

FRIENDS = (("luna", "Luna, a bunny"), ("miso", "Miso, a cat"), ("maple", "Maple, a bear"), ("pip", "Pip, a fox"))


def garden():
    out = [still("garden", "")]
    for key in ("night", "first"):
        if has(f"tall/bed_{key}"):
            out.append(f'<picture class="bed bed-{key}"><source media="{TALL}" srcset="{art(f"tall/bed_{key}")}"><img src="{art(f"desk/bed_{key}")}" width="2400" height="1350" alt="" loading="lazy" decoding="async"></picture>')
    out.append('<canvas class="grow" aria-hidden="true"></canvas><div class="pals">')
    out += [f'<img class="pal {n}" src="{art(n)}" width="512" height="512" alt="{alt}" loading="lazy" decoding="async">' for n, alt in FRIENDS]
    out.append("</div>")
    if has("tall/bed_front"):
        out.append(f'<picture class="lip"><source media="{TALL}" srcset="{art("tall/bed_front")}"><img src="{art("desk/bed_front")}" width="2400" height="260" alt="" loading="lazy" decoding="async"></picture>')
    return "".join(out)


def strip():
    return f'<div class="rise"><img class="strip" src="{art("strip")}" width="1600" height="220" alt="" loading="lazy" decoding="async"></div>'


# ── Header ────────────────────────────────────────────────────────────────

NAV = (("The app", "/#today", "app"), ("For two", "/#two", "two"), ("Privacy", "/#leaves", "lock"), ("Help", "/support/", "help"))


def rail():
    at = (0, .5, .74, 1)
    items = "".join(f'<li style="--at:{a}"><a href="{h}">{t}</a></li>' for (t, h, _), a in zip(NAV, at))
    return f'<nav class="rail" aria-label="Main"><ul>{items}</ul><div class="days" aria-hidden="true"><i></i><i class="done"></i><b>1</b></div></nav>'


CURRENT = {"partner": 1, "privacy": 2, "terms": -1, "delete-data": 2, "support": 3}


def links(page):
    items = "".join(f'<a href="{"/partner/" if i == 1 else "/privacy/" if i == 2 else h}"{" aria-current=page" if CURRENT.get(page) == i and page != "delete-data" else ""}>{t}</a>' for i, (t, h, _) in enumerate(NAV))
    return f'<nav class="bar-links" aria-label="Main">{items}</nav>'


def dock_links():
    return "".join(f'<a href="{h}">{icon(i)}<span>{t}</span></a>' for t, h, i in NAV)


# ── What the scripts need to know ─────────────────────────────────────────

def plants():
    """name: three stages of growth, each [rectangle in the sheet, foot]."""
    items = json.loads((SRC.parent.parent / "assets/pets/garden/garden.json").read_text())["items"]
    own = ART["manifest"].get("plants")
    if own:
        return own
    names = sorted({i["plant"] for i in items.values() if i.get("kind") == "plant"})
    return {n: [[items[f"{n}_{k}"]["rect"], items[f"{n}_{k}"]["anchor"]] for k in (1, 2, 3)] for n in names}


def always_dark(s, name):
    s = s.replace(f' media="{DARK}" data-dark', "").replace(f"{name}-light", f"{name}-dark")
    return re.sub(rf'<source type="image/avif" srcset="/assets/shots/{name}-dark-360[^>]*>', "", s, count=1)


def sill_phone(name="today", dark=False):
    s = screen(name, "", "")
    if dark:
        s = always_dark(s, name)
    return f'<div class="ph sill-ph js-only" aria-hidden="true"><div class="scr">{s}</div></div>'


def geometry(m):
    """The artist's manifest, cut down to what the engine reads. Every box lies on the wall plane as seen from home."""
    def flat(q, y):
        f = 9 / (9 + y)
        return [round(q["x"][0] * f, 4), round(q["x"][1] * f, 4), round((q["z"][0] - 1.3) * f + 1.3, 4), round((q["z"][1] - 1.3) * f + 1.3, 4)]

    def box(o):
        b = o.get("plate") or o.get("box")
        return [*b["x"], *b["z"]] if b else flat(o["quad"], o["y"])

    rooms = {}
    for shape, r in m["rooms"].items():
        w, h = r.get("atlas", (1, 1))
        rooms[shape] = {"plate": box(r), "anchors": r["anchors"],
                        "things": [{"y": t["y"], "box": box(t), "uv": [round(v / d, 5) for v, d in zip(t["rect"], (w, h, w, h))]} for t in r.get("things", ())]}
        if r.get("curtain"):
            rooms[shape]["curtain"] = {"y": r["curtain"]["y"], "box": box(r["curtain"])}
    v = m["view"]
    view = {"layers": [{"name": k["name"], "y": k["y"], "box": box(k)} for k in v["layers"]], "cloud": {"y": v["cloud"]["y"], "box": box(v["cloud"])},
            "cottage": box(v["cottage"]), "shore": v["water"]["shore"]}
    out = {"rooms": rooms, "view": view, "bead": bool(m.get("bead"))}
    for k in ("garden", "steam"):
        if m.get(k):
            out[k] = m[k]
    return out


def data(stage_v):
    keep = re.compile(r"(desk|tall)/(wall|things|curtain|glass|view|bead|cottage|water)|sill/|plants|view_|bead_|cottage|water|glass_|luna")
    files = {re.sub(r"\.\w+$", "", k): v for k, v in ART["files"].items() if keep.match(k) and "poster" not in k}
    m = geometry(ART["manifest"])
    frames = {s: len(film(s)) for s in ("desk", "tall")}
    blob = {"stage": f"/assets/stage.js?v={stage_v}", "art": "/assets/art/", "files": files, "manifest": m, "frames": frames,
            "ring": [ring_words(d) for d in range(1, 29)], "tones": "".join(tone(d) for d in range(1, 29)), "plants": plants()}
    text = json.dumps(blob, separators=(",", ":"), ensure_ascii=False).replace("</", "<\\/")
    return f'<script type="application/json" id="data">{text}</script>\n'


PIECES = {f.__name__: f for f in (icon, art, still, screen, framed, phone, crop, window, dial, ring_line, ring_month, ring_day, vary, words,
                                  patterns, stages, note, sill, cards, garden, strip, dock_links, sill_phone)}
