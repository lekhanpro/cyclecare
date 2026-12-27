"""New pictures into docs/site/shots: screens, cut-outs with a soft outer edge, symbols with their colours in, index.json.

    python3 docs/site/demo/pack_shots.py build/shots     after shots_test.dart; without a folder, only index.json
"""
import json, pathlib, re, sys
import numpy as np
from PIL import Image
R = pathlib.Path(__file__).resolve().parents[3]; S = R/"docs/site/shots"; B = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "/nonexistent")
(S/"cut").mkdir(exist_ok=True); (S/"symbols").mkdir(exist_ok=True)
n = 0
for p in B.glob("web-*.png"):
    im = Image.open(p).convert("RGB"); assert im.size == (780, 1688), p
    im.save(S/f"{p.stem[4:]}.webp", quality=93, method=6); n += 1
for p in B.glob("cut-*.png"):
    im = Image.open(p).convert("RGBA"); name = p.stem[4:]
    room = 11*3 if name.startswith("card-") else 14*3 if name.startswith("tabbar-") else 0
    if room:   # the shadow goes out softly, and nothing of the next card is in it
        a = np.asarray(im).astype(float); h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]
        d = np.minimum(np.minimum(x, w-1-x), np.minimum(y, h-1-y))
        f = np.clip((d - 3)/(room - 6), 0, 1); f = f*f*(3-2*f); a[..., 3] *= f
        im = Image.fromarray(a.round().astype("uint8"), "RGBA")
    im.save(S/"cut"/f"{name}.webp", quality=93, method=6); n += 1
sys.path.insert(0, str(R/"tool/symbols")); from palette import ALPHA, COLOURS, DISC
for f in (S/"symbols").glob("*.svg"): f.unlink()
NAMES = "period flow_medium cramps mood happy sleep water temperature heat_pad medicine headache bloating pain_map calm energy_high reminders patterns pregnancy_week garden privacy_lock".split()
def attrs(m):
    out = []
    for c in m[1].split():
        if c in ALPHA: out.append(f'fill="{ALPHA[c][0]}" fill-opacity="{ALPHA[c][1]}"')
        elif c.startswith("l-"): out.append(f'fill="none" stroke="{COLOURS[c[2:]]}" stroke-linecap="round" stroke-linejoin="round"')
        else: out.append(f'fill="{COLOURS[c]}"')
    assert len(out) == 1, m[0]
    return out[0]
for name in NAMES:
    src = (R/f"tool/symbols/svg/{name}.svg").read_text()
    disc = re.search(r'data-disc="(\w+)"', src); body = re.sub(r"^.*?<svg[^>]*>|</svg>\s*$", "", src, flags=re.S).strip()
    body = re.sub(r'class="([^"]+)"', attrs, body); assert "class=" not in body and "<style" not in body, name
    for i, t in enumerate(("light", "dark")):
        k = f"c-{name}-{t}"
        (S/"symbols"/f"{name}-{t}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><clipPath id="{k}"><circle cx="24" cy="24" r="24"/></clipPath><g clip-path="url(#{k})"><path fill="{DISC[disc[1] if disc else "violet"][i]}" d="M0 0h48v48H0z"/>{body}</g></svg>\n')
print(n, "pictures")

SCREENS = [
 ("today","Today","Cycle day 23 on the ring, the next period as a range, and the day's log"),
 ("log","Log","One page for the day: flow, mood, symptoms, pain, sleep and more, as flat symbols"),
 ("symptoms","Log, symptoms","Symptoms with a strength: one more tap makes it stronger"),
 ("words","Your own words","A sentence read on the phone into a log to check before saving"),
 ("calendar","Calendar, month","The month with recorded days, and later days marked as estimates"),
 ("calendar-year","Calendar, year","Twelve months at once"),
 ("period-edit","Edit periods","Tapping days on or off to correct a recorded period"),
 ("insights","Insights","What the recorded cycles say, first page"),
 ("trend","Insights, trend","Cycle lengths over time with their usual range"),
 ("temperature","Insights, temperature","Temperature over the cycle"),
 ("patterns","What goes together","Links found on the phone between two things that were logged"),
 ("compare","Compare cycles","Two cycles side by side, day by day"),
 ("year","Your year","The year as a garden, a flower for every day logged"),
 ("report","Report for a doctor","Choosing what goes into the report"),
 ("report-preview","Report, preview","The report as it will be shared or printed"),
 ("pain-map","Pain map","Where it hurts, how strongly and what it feels like"),
 ("products","Period products","A tampon in for two hours, with a reminder, and today's changes"),
 ("medicines","Medicines","Medicines with times and what was taken"),
 ("reminders","Reminders","Which reminders are on, and at what time"),
 ("breast-check","Breast check","One step of the guided check"),
 ("relax","Relax sounds","Rain and a fireplace playing together, each with its own volume"),
 ("breathe","Breathing","A breathing exercise in progress"),
 ("courses","Courses","Short courses, a page or two a day"),
 ("course-day","A course day","One page of a course"),
 ("articles","Learn","The library of articles"),
 ("article","An article","The reader, with its sources"),
 ("fact","Fact or myth","A claim answered, with the reason"),
 ("care","Care","The companion in its garden, and small things to do"),
 ("garden","The garden","The companions' garden, which grows with the records"),
 ("pregnancy","Pregnancy","The week of a pregnancy"),
 ("movements","Baby's movements","Movements noted, without a count to reach"),
 ("conceive-chart","Trying to conceive, chart","Temperature, mucus and ovulation tests in one chart"),
 ("first-period","First period","What to expect, before the first period"),
 ("after-birth","After birth","Recovery, feeding and the baby's nappies"),
 ("perimenopause","Perimenopause","Hot flushes and longer gaps between periods"),
 ("import","Bring your history","What a file from another app holds, checked before it is added"),
 ("health-connect","Health Connect","Choosing each kind of record to read or write"),
 ("widgets","Widgets","Six widgets for the home screen"),
 ("icon","Secret icon","The app under another name and picture"),
 ("lock","App lock","The lock before the records open"),
 ("backup","Backup","An encrypted backup file, with a password of your own"),
 ("late","Today, late","A period three days later than the estimate"),
 ("stage-periods","Today, on a period","The third day of a period"),
 ("stage-irregular","Today, cycles that vary","A wider range, said plainly"),
 ("stage-conceive","Today, trying to conceive","Today for someone trying to conceive"),
 ("stage-pregnant","Today, pregnant","Today in week 24 of a pregnancy"),
 ("stage-after-loss","Today, after a loss","A quiet Today after a loss"),
 ("stage-perimenopause","Today, perimenopause","Today when cycles spread out"),
 ("stage-off","Today, predictions off","Records only, no estimates"),
 *[(f"theme-{c}", f"Today in {c.title()}", f"The same Today with the colour {c.title()}") for c in ("plum","rose","lavender","ocean","mint","peach","berry","teal")],
 ("partner-room","Partner, Today","The partner's page: a room, with only what was shared"),
 ("partner-quiet","Partner, nothing to estimate","The partner's page when no estimate is shared"),
 ("partner-choose","Sharing choice","Every kind of record is off until it is chosen"),
 ("one-off","One-off code","A code holding only what was chosen, to send by any chat"),
 ("together","Together","Things for two to do on one phone"),
 ("together-card","Together, a card","One question to ask each other"),
]
CUTS = [
 ("tabbar-today","The glass tab bar, lens on Today"),
 ("tabbar-calendar","The glass tab bar, lens on Calendar"),
 ("tabbar-care","The glass tab bar, lens on Care"),
 ("ring","The cycle ring alone, day 23"),
 *[(f"card-{n}", s) for n, s in [("trend","Cycle lengths over time"),("temperature","The temperature curve, higher from day 15"),("pattern","One link: a short night, then a headache"),
   ("compare","Two cycles, side by side"),("words","What was understood from a sentence"),("medicine","One medicine and its week"),("reminder","Reminders of the cycle"),
   ("relax","Rain and a fireplace, playing"),("fact","Fact or myth, answered"),("product","A tampon in, with its time"),("flush","Hot flushes of two weeks"),("pregnancy","The week of a pregnancy")]],
 ("body-front","The pain map's figure from the front, lower belly marked"),("body-back","The pain map's figure from the back, lower back marked"),
 *[(f"widget-{n}", s) for n, s in [("ring","Widget: the cycle ring"),("week","Widget: the week"),("quick-log","Widget: quick log"),("countdown","Widget: days to the next estimate"),("overview","Widget: overview"),("companion","Widget: the companion")]],
]
SYMBOLS = "period flow_medium cramps mood happy sleep water temperature heat_pad medicine headache bloating pain_map calm energy_high reminders patterns pregnancy_week garden privacy_lock".split()
def item(folder, n):
    fs = {t: S / folder / f"{n}-{t}.webp" for t in ("light", "dark")}
    ok = all(f.exists() for f in fs.values())
    return ok, {t: str(f.relative_to(S)) for t, f in fs.items()}, (Image.open(fs["light"]).size if ok else None)
out = {"about": "Real screens of the app, one made-up person (Asha), partner Sam, Saturday 26 December 2026. "
  "Encoded by encode_shots.py: screens to /assets/shots/NAME-MODE-{360,540,780}.avif and NAME-MODE-540.webp; cut-outs, on transparent ground at 3x (each page width is width / 3), to /assets/shots/cut/NAME-MODE.{avif,webp}; "
  "symbols to /assets/shots/symbols/NAME-MODE.svg. ready is false until the picture is in.", "screens": [], "cutouts": [], "symbols": []}
for n, t, s in SCREENS:
    ok, f, _ = item("", n)
    out["screens"].append({"name": n, "title": t, "shows": s, "width": 780, "height": 1688, "files": f, "ready": ok})
for n, s in CUTS:
    ok, f, size = item("cut", n)
    out["cutouts"].append({"name": n, "shows": s, "width": size and size[0], "height": size and size[1], "files": f, "ready": ok})
for n in SYMBOLS:
    out["symbols"].append({"name": n, "files": {t: f"symbols/{n}-{t}.svg" for t in ("light", "dark")}, "ready": (S / "symbols" / f"{n}-dark.svg").exists()})
(S / "index.json").write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n")
print([x["name"] for k in ("screens","cutouts","symbols") for x in out[k] if not x["ready"]])
