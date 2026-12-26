#!/usr/bin/env python3
"""Compiles the app's own sentence reader and forecast (Dart, from lib/) for
the website, into docs/site/js/demo.min.js:

    python3 tool/site/build_bundles.py

Then run docs/site/build.py. The result is committed, so building the pages
needs only Python. The phone pictures are made by tool/site/render/pictures.py.
"""
import pathlib
import subprocess
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent.parent
OUT = REPO / "docs/site/js/demo.min.js"

with tempfile.TemporaryDirectory() as tmp:
    js = pathlib.Path(tmp) / "demo.js"
    subprocess.run(["dart", "compile", "js", "-O2", "--no-source-maps", "-o", js, "tool/site/demo.dart"], cwd=REPO, check=True)
    text = js.read_text().replace("//# sourceMappingURL=", "// ")
    OUT.write_text("// CycleCare's own reader and forecast, compiled from lib/ by tool/site/build_bundles.py\n" + text)
print(OUT.name, OUT.stat().st_size // 1024, "KB")
