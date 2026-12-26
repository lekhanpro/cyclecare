"""Renders every phone picture for the website and encodes it.

    python tool/site/render/pictures.py render   (needs bpy; about 25 minutes)
    python tool/site/render/pictures.py encode   (needs Pillow and ffmpeg)

Raw renders go to build/site-render/, finished files to docs/site/media/.
"""
import concurrent.futures
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
RAW = ROOT / "build/site-render"
MEDIA = ROOT / "docs/site/media"
FRAMES = 40

HERO = ["--size", "2600", "1820", "--samples", "40"]
TILE = ["--size", "940", "1204", "--samples", "40"]
JOBS = {
    "hero-mid": ["hero-mid", "home-light", *HERO, "--crop", ".355", ".645", ".1", ".935"],
    "hero-left": ["hero-left", "calendar-light", *HERO, "--crop", ".08", ".35", ".08", ".82"],
    "hero-right": ["hero-right", "log-light", *HERO, "--crop", ".65", ".92", ".08", ".82"],
    "report": ["right", "report-check-light", *TILE],
    "patterns": ["left", "patterns-light", *TILE],
    "pain": ["right", "pain-light", *TILE],
    "article": ["left", "article-light", *TILE],
    "import": ["left", "import-light", *TILE],
    "front": ["front", "black", "--size", "900", "1800", "--samples", "40"],
    **{f"lock-{i:02}": ["turn", "lock-dark", "--size", "720", "920", "--samples", "28", "--frame", str(i / (FRAMES - 1))]
       for i in range(FRAMES)},
}


def run(name):
    out = RAW / f"{name}.png"
    if out.exists():
        return
    scene, shot, *rest = JOBS[name]
    subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("phone.py")), scene, str(out), "--shot", shot, "--threads", "2", *rest],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(name, flush=True)


def encode():
    from PIL import Image, ImageChops, ImageFilter

    def shaded(name, drop=26, blur=30, strength=.34):
        """Adds a soft plum shadow under the phone and trims the empty edge."""
        im = Image.open(RAW / f"{name}.png").convert("RGBA")
        pad = 90
        big = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad))
        big.paste(im, (pad, pad))
        a = big.getchannel("A")
        s = ImageChops.offset(a, 0, drop).filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * strength))
        base = Image.new("RGBA", big.size, (74, 30, 52, 0))
        base.putalpha(s)
        base.alpha_composite(big)
        return base.crop(base.getchannel("A").point(lambda v: 255 if v > 3 else 0).getbbox())

    for name in () if "film" in sys.argv else ("hero-mid", "hero-left", "hero-right", "report", "patterns", "pain", "article", "import", "front"):
        im = shaded(name)
        print(name, im.size)
        for w in (420, 840):
            small = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
            small.save(MEDIA / f"phone-{name}-{w}.avif", quality=62, speed=5)
            small.save(MEDIA / f"phone-{name}-{w}.webp", quality=82, method=6)

    if "stills" in sys.argv:
        return
    flat = RAW / "film"
    flat.mkdir(exist_ok=True)
    for i in range(FRAMES):
        im = Image.open(RAW / f"lock-{i:02}.png").convert("RGBA")
        bg = Image.new("RGBA", im.size, "#2a1420")
        bg.alpha_composite(im)
        bg.convert("RGB").save(flat / f"{i:02}.png")
    bg.convert("RGB").save(MEDIA / "phone-lock.webp", quality=84, method=6)
    # Only rendered frames: blending new ones in between tears the reflections.
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "20", "-i", str(flat / "%02d.png"),
                    "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-colorspace", "bt709", "-color_primaries", "bt709",
                    "-color_trc", "bt709", "-c:v", "libx264", "-crf", "17", "-preset", "slow", "-movflags", "+faststart",
                    str(MEDIA / "phone-lock.mp4")], check=True)


if __name__ == "__main__":
    if sys.argv[1] == "render":
        RAW.mkdir(parents=True, exist_ok=True)
        with concurrent.futures.ThreadPoolExecutor(2) as ex:
            list(ex.map(run, JOBS))
    else:
        encode()
