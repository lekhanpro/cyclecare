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
ART, SOUND = {}, {}
CFG = {}


def setup(cfg, art_files, sound_files):
    CFG.update(cfg)
    ART.update(art_files)
    SOUND.update(sound_files)


def day_month(iso, long=False, month=True):
    d = datetime.date.fromisoformat(iso)
    return f"{d.day} {d:%B}" if long else f"{d.day} {d:%b}" if month else str(d.day)


def span(a, b, long=False):
    same = a[:7] == b[:7]
    return f"{day_month(a, long, not same)} to {day_month(b, long)}"


# ── Pictures ──────────────────────────────────────────────────────────────

DARK = "(prefers-color-scheme: dark)"
MISSING = []


def icon(name):
    return f'<svg class="i" aria-hidden="true"><use href="#i-{name}"/></svg>'


def art(key):
    if key not in ART:
        sys.exit(f"No picture '{key}' in docs/site/art")
    return "/assets/art/" + ART[key]


# Used while the picture of a page of the app is not in yet, so the site always builds with real screens.
STAND_IN = {"log": "words", "symptoms": "words", "patterns": "trend", "compare": "trend", "year": "calendar", "calendar-year": "calendar", "temperature": "trend",
            "report-preview": "report", "pain-map": "words", "products": "today", "medicines": "today", "reminders": "today", "import": "words",
            "first-period": "stage-periods", "after-birth": "stage-after-loss", "widgets": "today", "conceive-chart": "stage-conceive"}


def real(name):
    if (SHOTS / f"{name}-light-540.webp").exists():
        return name
    MISSING.append(name)
    return STAND_IN[name]


def screen(name, alt, eager="", sizes="(max-width: 700px) 70vw, 320px"):
    name = real(name)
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


def always_dark(s):
    """For a deep sheet: the app's dark screens, whatever the page wears."""
    s = re.sub(r'<source type="image/avif" srcset="[^>]*>', "", s)
    return s.replace(f' media="{DARK}" data-dark', "").replace("-light-540.webp", "-dark-540.webp")


def framed(name, alt, theme="", sizes="(max-width: 700px) 70vw, 320px"):
    s = screen(name, alt, "", sizes)
    return f'<div class="scr">{always_dark(s) if theme else s}</div>'


def crop(name, alt, w, h):
    s = f"/assets/shots/{name}"
    return (f'<picture><source type="image/avif" media="{DARK}" data-dark srcset="{s}-dark.avif"><source type="image/webp" media="{DARK}" data-dark srcset="{s}-dark.webp">'
            f'<source type="image/avif" srcset="{s}-light.avif"><img class="crop" src="{s}-light.webp" width="{w}" height="{h}" alt="{alt}" loading="lazy" decoding="async"></picture>')


def has_cut(name):
    if (SHOTS / "cut" / f"{name}-light.webp").exists():
        return True
    MISSING.append(f"cut/{name}")
    return False


def cut(name, alt):
    """A card or widget of the app on clear ground, at twice its size."""
    d = (SHOTS / "cut" / f"{name}-light.webp").read_bytes()
    w, h = webp_size(d)
    return crop(f"cut/{name}", alt, w, h).replace('class="crop"', 'class="cutout"')


def webp_size(d):
    kind = d[12:16]
    if kind == b"VP8X":
        return int.from_bytes(d[24:27], "little") + 1, int.from_bytes(d[27:30], "little") + 1
    if kind == b"VP8L":
        n = int.from_bytes(d[21:25], "little")
        return (n & 0x3FFF) + 1, (n >> 14 & 0x3FFF) + 1
    return int.from_bytes(d[26:28], "little") & 0x3FFF, int.from_bytes(d[28:30], "little") & 0x3FFF


def poster(rest_name, alt="", eager=""):
    """A still from the stage: the first paint, and the page without WebGL, script or motion."""
    name, cls = rest_name.split()
    out = [f'<picture class="poster {cls}">']
    for mode in ("dark", "light"):
        media = f' media="{DARK}" data-dark' if mode == "dark" else ""
        out.append(f'<source type="image/avif"{media} srcset="{art(f"poster-{name}-{mode}.avif")}">')
        if mode == "dark":
            out.append(f'<source type="image/webp"{media} srcset="{art(f"poster-{name}-{mode}.webp")}">')
    load = 'fetchpriority="high"' if eager else 'loading="lazy" decoding="async"'
    out.append(f'<img src="{art(f"poster-{name}-light.webp")}" width="1080" height="1080" alt="{alt}" {load}></picture>')
    return "".join(out)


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


FIRST = datetime.date.fromisoformat(RING[0]["date"])
assert (FIRST.year, FIRST.month, FIRST.day) == (2026, 12, 4), "the beads fold into December 2026, where day 28 is the 31st"


def kept(d):
    """What the app's month shows for this day: recorded, estimated, or nothing but its number."""
    return "rec" if d <= 5 else "est" if tone(d) in "fo" else "est due" if (FIRST + datetime.timedelta(days=d - 1)).isoformat() >= RING[22]["from"] else "bare"


def ring_month():
    out = ['<svg class="beads own" viewBox="0 0 308 222" role="img" aria-label="The same beads as December 2026: day 1 is the 4th. The recorded period is filled. Estimated fertile days and the next period are dashed.">']
    for n in range(1, 32):
        x, y = 22 + n % 7 * 44, 22 + n // 7 * 44
        out.append((bead(x, y, 19, 1 if "due" in kept(n - 3) else n - 3, "est" in kept(n - 3)) if n > 3 and kept(n - 3) != "bare" else "") + f'<text x="{x}" y="{y + 5}">{n}</text>')
    return "".join(out) + "</svg>"


def beadset():
    """The same 28 beads as page elements. The stage lifts them out of the glass and lays them out."""
    grid = "".join(f'<span style="--c:{n % 7};--w:0">{n}</span>' for n in (1, 2, 3))
    beads = "".join(f'<i class="t-{tone(d)} {kept(d)}"><b>{d}</b><em>{d + 3}</em></i>' for d in range(1, 29))
    return f'<div class="month-grid" aria-hidden="true"><p>December</p>{grid}</div><div class="beadset" aria-hidden="true">{beads}</div>'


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
            '<div class="est-small"><p>The full bead is the most likely day.</p><p>Worked out by the app’s own code from made-up cycles.</p>'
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
        out.append(f'<div class="say" data-say{"" if i == 0 else " hidden"}><blockquote class="pane said">{line}</blockquote><div class="logrow"><p class="t1">Your log</p><ul>{chips}</ul>{left}</div></div>')
    return ('<div class="says" id="says">' + "".join(out)
            + f'<p class="again js-only"><button class="btn quiet sm" type="button" id="say-next">Try another{icon("again")}</button></p></div>')


def used_symbols():
    return sorted({symbol_of(e) for s in DEMO["words"] for e in s["entries"]} | {p for _, _, p in SOUNDS})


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


# ── Findings, side by side ────────────────────────────────────────────────

def insight_rail():
    items = (("patterns", "What goes together", "Two things you logged that keep turning up on the same days.", "The page What goes together: links between two things that were logged."),
             ("compare", "Two cycles, side by side", "Lay this month over any other and see what changed.", "Two cycles compared, day by day."),
             ("trend", "How regular you are", "Cycle lengths over time, next to the usual range.", "Insights, trend: in this sample, cycles of 27 to 30 days."),
             ("year", "Your year, as a story", "What the year looked like. It is made on your phone and stays there.", "Your year: a story made from the records of one year."),
             ("report", "A report you can hand over", "Choose the months and what goes in. Leave the rest out.", "The report screen: choose 3, 6 or 12 months and which symptoms to include."))
    cells = "".join(f'<li><div class="ph">{framed(n, alt, "dark")}</div><h3>{t}</h3><p>{d}</p></li>' for n, t, d, alt in items)
    return f'<div class="rail"><div class="pin"><ul>{cells}</ul></div></div>'


# ── Nine stages of life ───────────────────────────────────────────────────

STAGES = (
    ("first-period", "A first period", "What to expect, in plain words. No estimates until there is something to estimate from.", "First period: what to expect, before the first period.", "period"),
    ("stage-periods", "Periods", "Dates, symptoms, reminders.", "The Today screen: day 3 of a period.", "period"),
    ("stage-irregular", "Irregular cycles", "Wider ranges, or no date at all when there is no honest one.", "The Today screen: period in about 10 days, with a wide range.", "luteal"),
    ("stage-conceive", "Trying for a baby", "Ovulation tests, temperature and an estimated fertile window.", "The Today screen: most fertile days, estimated.", "fertile"),
    ("stage-pregnant", "Pregnancy", "Week by week. Period estimates stop.", "The Today screen: 24 weeks and 3 days.", "ov"),
    ("after-birth", "After a birth", "Recovery, feeds and nappies. Estimates wait until your periods return.", "After birth: recovery, feeding and nappies.", "foll"),
    ("stage-after-loss", "After a loss", "Quiet. Estimates stay off until your periods return.", "The Today screen: no estimates for now.", "luteal"),
    ("stage-perimenopause", "Perimenopause", "Hot flushes, sleep, and cycles that do what they like.", "The Today screen: it has been a while since the last recorded period.", "ov"),
    ("stage-off", "None of that", "Turn predictions off and keep a private log.", "The Today screen with period predictions turned off.", "foll"),
)
START_STAGE = 3


def stages():
    keys = "".join(f'<li style="--n:{i};--c:var(--{c})"><button type="button" data-stage="{k}" id="st-{k}"{" class=on" if i == START_STAGE else ""}><b>{t}</b><span>{d}</span></button></li>' for i, (k, t, d, _, c) in enumerate(STAGES))
    screens = "".join(f'<div data-screen="{k}"{"" if i == START_STAGE else " hidden"}>{screen(k, a, "", "(max-width: 700px) 62vw, 320px")}</div>' for i, (k, _, _, a, _) in enumerate(STAGES))
    return f'<div class="dial"><ul class="tabs" id="stage-tabs" style="--at:{START_STAGE}">{keys}</ul></div><p class="stage-say js-only" id="stage-say" aria-hidden="true">{STAGES[START_STAGE][2]}</p><figure class="stage-ph"><div class="ph" id="stage-phone"><div class="scr">{screens}</div></div></figure>'


# ── Care ──────────────────────────────────────────────────────────────────

SOUNDS = (("rain", "Rain", "rain"), ("fireplace", "Fireplace", "campfire"), ("waves", "Waves", "waves"))
COURSES = ("Understand your cycle", "Easier periods", "Sleeping better before a period", "Eating well and iron", "Moods before a period", "Getting ready to see a doctor about pain")


def sounds():
    keys = "".join(f'<button class="sound" type="button" aria-pressed="false" data-sound="{SOUND[k + ".ogg"]}" data-alt="{SOUND[k + ".m4a"]}"><span class="disc pane"><i></i><i></i><i></i><img src="/assets/symbols/{p}.svg" width="48" height="48" alt=""></span>{t}<small class="js-only">Play</small></button>' for k, t, p in SOUNDS)
    mix = f'<figure class="mix">{cut("card-relax", "Two sounds playing together in the app, each with its own volume.")}</figure>' if has_cut("card-relax") else ""
    return f'<div class="sounds" role="group" aria-label="Three sounds from the app">{keys}</div>{mix}'


def breathe():
    tones = ("period", "luteal", "ov", "luteal")
    def ring(n, r, w, off):
        return "".join(f'<path style="--c:var(--{tones[i % 4]})" transform="rotate({360 / n * i + off:.1f} 200 200)" d="M200 200C{200 - w} {200 - r * .45:.0f} {200 - w * .7:.0f} {200 - r * .92:.0f} 200 {200 - r}C{200 + w * .7:.0f} {200 - r * .92:.0f} {200 + w} {200 - r * .45:.0f} 200 200Z"/>' for i in range(n))
    return ('<div class="breathe"><div class="stack"><h3 class="d3">In for four. Out for six.</h3><p class="t2">The app has breathing exercises that you follow with your eyes. This is one of them, more or less.</p>'
            '<p class="js-only"><button class="btn quiet" type="button" id="breath" aria-pressed="false"><span>Breathe with the flower</span></button></p><p class="breath-say" id="breath-say" role="status"></p></div>'
            f'<svg class="bloom" viewBox="0 0 400 400" aria-hidden="true"><g class="two-l">{ring(8, 190, 74, 22.5)}</g><g>{ring(8, 140, 58, 0)}</g><circle cx="200" cy="200" r="17" fill="#e9b25e"/></svg></div>')


def courses():
    tones = ("period", "foll", "ov", "fertile", "luteal", "period")
    return "<ol>" + "".join(f'<li style="--c:var(--{c})">{t}</li>' for t, c in zip(COURSES, tones)) + "</ol>"


FRIENDS = (("luna", "Luna"), ("miso", "Miso"), ("maple", "Maple"), ("pip", "Pip"))
KIND = {"luna": "a bunny", "miso": "a cat", "maple": "a bear", "pip": "a fox"}


def friends():
    return '<div class="pals">' + "".join(f'<figure><img src="{art(k + ".webp")}" width="512" height="512" alt="{n}, {KIND[k]}" loading="lazy" decoding="async"><figcaption>{n}</figcaption></figure>' for k, n in FRIENDS) + "</div>"


# ── The body, the phone ───────────────────────────────────────────────────

def body_care():
    def phone(n, alt, t):
        return f'<figure><div class="ph">{framed(n, alt)}</div><figcaption>{t}</figcaption></figure>'

    def card(c, n, alt, t):
        return f'<figure>{cut(c, alt)}<figcaption>{t}</figcaption></figure>' if has_cut(c) else phone(n, alt, t)
    return ('<div class="table-top">' + phone("pain-map", "The pain map: where it hurts, how strongly and what it feels like.", "Pain map")
            + card("card-product", "products", "A tampon in for two hours, with a reminder.", "Period products, with a timer")
            + card("card-medicine", "medicines", "Medicines of the day, and what was taken.", "Medicines")
            + card("card-reminder", "reminders", "Reminders, each with its own switch.", "Reminders") + "</div>")


LOOKS = (("classic", "CycleCare"), ("calendar", "Calendar"), ("notes", "Notes"), ("weather", "Weather"), ("moon", "Moon"))


def home_screen():
    pics = [art(f"icon-{k}.webp") for k, _ in LOOKS]
    out = (f'<div class="homescreen"><div class="mask"><button class="coin" type="button" id="coin" data-looks=\'{json.dumps([[p, n] for p, (_, n) in zip(pics, LOOKS)])}\' aria-describedby="coin-name"><span><img src="{pics[0]}" width="256" height="256" alt="The app’s icon. Press to change it."><img src="{pics[1]}" width="256" height="256" alt=""></span></button>'
           '<output id="coin-name" aria-live="polite">CycleCare</output><p class="small js-only">Press the icon.</p><p class="nojs">It can be called Calendar, Notes, Weather or Moon, with an icon to match.</p></div>')
    for cls, c, alt in (("w1", "widget-ring", "Widget: the cycle ring"), ("w2", "widget-week", "Widget: the week"), ("w3", "widget-quick-log", "Widget: log with one tap"), ("w4", "widget-companion", "Widget: the companion")):
        if has_cut(c):
            out += f'<figure class="wg {cls}">{cut(c, alt)}</figure>'
    return out + "</div>"


ACCENTS = (("plum", "Plum"), ("rose", "Rose"), ("lavender", "Lavender"), ("ocean", "Ocean"), ("mint", "Mint"), ("peach", "Peach"), ("berry", "Berry"), ("teal", "Teal"))
SEEDS = {"plum": "#793F58", "rose": "#BC667D", "lavender": "#8975AC", "ocean": "#537CA1", "mint": "#547C68", "peach": "#B98263", "berry": "#9B4D6C", "teal": "#4C837C"}


def swatches():
    return ('<div class="swatches" role="radiogroup" aria-labelledby="h-paint">'
            + "".join(f'<label class="swatch" style="--c:{SEEDS[k]}"><input type="radio" name="accent" value="{k}"{" checked" if k == "plum" else ""}><i></i><span>{t}</span></label>' for k, t in ACCENTS) + "</div>")


def _hex(h):
    return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def _lum(c):
    f = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c]
    return .2126 * f[0] + .7152 * f[1] + .0722 * f[2]


def accents():
    """The accent for buttons, light and dark, moved only until its words can be read (5:1)."""
    out = [f':root{{--wall-light:url({art("wall-plum-light.avif")});--wall-dark:url({art("wall-plum-dark.avif")})}}']
    for k, seed in SEEDS.items():
        if k == "plum":
            continue
        c = _hex(seed)
        while 1.05 / (_lum(c) + .05) < 5.4:
            c = [v * .985 for v in c]
        d = _hex(seed)
        while (_lum(d) + .05) / (_lum(_hex("#32212a")) + .05) < 6.4:
            d = [v + (1 - v) * .03 for v in d]
        say = lambda c: "#" + "".join(f"{round(v * 255):02x}" for v in c)
        out.append(f':root[data-accent={k}]{{--wall-light:url({art(f"wall-{k}-light.avif")});--wall-dark:url({art(f"wall-{k}-dark.avif")});--plum:{say(c)};--focus:{say(c)}}}'
                   f':root[data-accent={k}][data-theme=dark],:root[data-accent={k}] .deep{{--plum:{say(d)};--focus:{say(d)}}}')
    return "\n".join(out)


# ── The wall of pictures ──────────────────────────────────────────────────

SHEET = json.loads((SRC / "art/symbols.json").read_text())


def symbol_count():
    return str(SHEET["different"])


def symbol_field():
    names = json.dumps(SHEET["names"], ensure_ascii=False).replace("'", "&#39;")
    sheet = f'image-set(url({art("symbols.avif")}) type("image/avif"),url({art("symbols.webp")}) type("image/webp"))'.replace('"', "&quot;")
    return (f'<div class="field" id="field" style="--sym:{sheet}" data-sheet="{art("symbols.avif")}" data-cols="{SHEET["cols"]}" data-rows="{SHEET["rows"]}" data-names=\'{names}\' role="img" '
            f'aria-label="A wall of {SHEET["different"]} small round pictures from the log, such as cramps, headache, tired, running, water and sleep."><output class="js-only" id="lens-name" aria-hidden="true" hidden></output></div>')


# ── History ───────────────────────────────────────────────────────────────

def history():
    out, n = [], 0
    lengths = [28, 29, 27, 30, 28, 26, 28, 31, 29, 28, 27, 28, 30, 29, 28, 26, 27, 29, 28, 30, 28, 27, 29, 28, 31, 28, 27, 29, 30, 28, 28, 27, 29, 28, 30, 28, 27, 29, 28, 28, 30, 27, 28, 29, 28, 31, 28, 27, 29, 28, 28, 30]
    day, starts = 9, []
    for x in lengths:
        starts.append(day)
        day += x
    for i, year in enumerate((2023, 2024, 2025, 2026)):
        a, b = i * 365, (i + 1) * 365
        bars = "".join(f'<rect class="p" x="{(s - a) / 365 * 1000:.1f}" y="6" width="13" height="22" rx="6.5"/>' for s in starts if a <= s < b - 5)
        out.append(f'<p style="--n:{i}"><span>{year}</span><svg viewBox="0 0 1000 34" preserveAspectRatio="none" aria-hidden="true"><rect x="1" y="4" width="998" height="26" rx="13"/>{bars}</svg></p>')
    return (f'<div class="years" role="img" aria-label="Four years of periods, 2023 to 2026, filling in line by line. Made-up data.">{"".join(out)}</div>'
            f'<figure class="ph im-phone">{framed("import", "What a file from another app holds, checked before it is added.")}</figure>')


# ── For two ───────────────────────────────────────────────────────────────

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
    return (f'<div class="can pane"><h3 class="t1">What Sam can see</h3><div class="js-only">{sw}</div><ul class="nojs plain">{plain}</ul>'
            f'<p class="locked">{icon("lock")}<span>Daily notes, sex, tests, weight and medication. These have no switch. They cannot be shared.</span></p>'
            f'<button class="btn quiet js-only" type="button" id="late" aria-pressed="false">What if I am late?</button></div>'
            f'<div class="their"><div class="sees-it pane" id="note" aria-live="polite"><p class="to">On Sam’s phone: Asha, today</p>'
            f'<p class="ln" data-ln="late" hidden><span>No estimate right now.</span></p>{ink}<p class="ln" data-ln="none" hidden><span>No update right now.</span></p></div>'
            '<p class="under-note" id="late-note"><span class="nojs">If a period is late, their page only says “No estimate right now”. </span><span class="lt">They are not told that it is late.</span></p></div>')


CARDS = ("Which photo of us was never taken, and should have been?", "Fetch one blanket. Share it badly.",
         "You may switch off one sound for ever. Which one goes?", "There is a door in the wall that was not there yesterday. Who opens it?",
         "What did you tell a friend about me, early on?", "You get your own chat show. What is it called, and who is on first?",
         "Turn off the big light. Give it a minute before anybody speaks.", "When did a plan of ours fall apart and turn out better?")


def cards():
    return (f'<div class="deck" id="deck" data-cards=\'{json.dumps(CARDS, ensure_ascii=False)}\'><div class="card c3" aria-hidden="true"></div>'
            f'<div class="card c2" aria-hidden="true"><p></p></div><div class="card c1" id="card"><p aria-live="polite">{CARDS[0]}</p></div></div>'
            '<div class="stack"><h3 class="t1" id="together">Together, on one phone</h3><p>Questions, guessing games and small plans. No scores, no streaks, and it never looks at your cycle.</p>'
            f'<p class="js-only"><button class="btn quiet sm" type="button" id="card-next">Another card{icon("again")}</button></p></div>')


# ── Airplane mode ─────────────────────────────────────────────────────────

def flight():
    return ('<svg class="flight" viewBox="0 0 1200 170" aria-hidden="true"><path class="way" d="M20 150C260 30 520 10 760 60S1100 130 1180 40"/>'
            '<g class="jet"><path d="M30 0c0-3.600-4-5.600-9-5.600H8L-9-25h-7l8 19.400h-13L-28-14h-5.500L-29 0l-4.500 14h5.500l7-8.400H-8L-16 25h7L8 5.600h13c5 0 9-2 9-5.600Z"/></g></svg>')


# ── Header, menu, footer ──────────────────────────────────────────────────

NAV = (("The app", "/#today", "app"), ("Insights", "/#insights", "chart"), ("For two", "/partner/", "two"), ("Privacy", "/#privacy", "lock"), ("Help", "/support/", "help"))
CURRENT = {"partner": 2, "privacy": 3, "support": 4}
DAYS = ((1, "Today", "today"), (4, "Honest estimates", "estimates"), (6, "Logging", "log"), (9, "The ring and the calendar", "calendar"), (12, "Insights and the report", "insights"),
        (14, "Every stage of life", "stages"), (17, "Care and companions", "care"), (19, "Pain, products, medicines", "body"), (21, "Icons, widgets, colours", "yours"), (22, "Bring your history", "import"),
        (23, "For two", "two"), (25, "Privacy", "privacy"), (27, "What is not done yet", "unfinished"), (28, "The garden", "start"))


def head_nav(page):
    items = "".join(f'<a href="{"/privacy/" if i == 3 and page != "index" else h}"{" aria-current=page" if CURRENT.get(page) == i else ""}>{t}</a>' for i, (t, h, _) in enumerate(NAV))
    return f'<nav aria-label="Main">{items}</nav>'


def day_list():
    return "".join(f'<li><a href="/#{a}"><span>Day {d}</span>{t}</a></li>' for d, t, a in DAYS)


def dock_links():
    return "".join(f'<a href="{h}">{icon(i)}<span>{t}</span></a>' for t, h, i in (NAV[0], NAV[1], NAV[3], NAV[4]))


def bead_rule():
    return '<div class="rule" aria-hidden="true">' + "".join(f'<i class="t-{tone(d)}"></i>' for d in range(1, 29)) + "</div>"


# ── What the scripts need to know ─────────────────────────────────────────

def data(stage_v):
    walls = {k[5:-5]: art(k) for k in ART if k.startswith("wall-") and k.endswith(".avif")}
    blob = {"stage": f"/assets/stage.js?v={stage_v}", "walls": walls, "film": [real("today"), real("late")], "day": 23, "tones": "".join(tone(d) for d in range(1, 29)), "ring": [ring_words(d) for d in range(1, 29)]}
    text = json.dumps(blob, separators=(",", ":"), ensure_ascii=False).replace("</", "<\\/")
    return f'<script type="application/json" id="data">{text}</script>\n'


PIECES = {f.__name__: f for f in (icon, art, poster, screen, framed, crop, dial, ring_line, ring_month, ring_day, beadset, vary, words, patterns, insight_rail, stages,
                                  sounds, breathe, courses, friends, body_care, home_screen, swatches, symbol_count, symbol_field, history, note, cards, flight,
                                  day_list, dock_links, bead_rule)}
