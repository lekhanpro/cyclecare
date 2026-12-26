#!/usr/bin/env python3
"""Builds the website's heavier scripts into docs/site/js/:

    demo.min.js   the app's own sentence reader and forecast (Dart, from lib/)
    coil.min.js   the clay ring (three.js, tool/site/coil/main.js)

    cd tool/site && npm ci && python3 build_bundles.py

Then run docs/site/build.py. Both results are committed, so building the pages
needs only Python.
"""
import pathlib
import subprocess
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parent.parent
OUT = REPO / "docs/site/js"

with tempfile.TemporaryDirectory() as tmp:
    js = pathlib.Path(tmp) / "demo.js"
    subprocess.run(["dart", "compile", "js", "-O2", "--no-source-maps", "-o", js, "tool/site/demo.dart"], cwd=REPO, check=True)
    text = js.read_text().replace("//# sourceMappingURL=", "// ")
    (OUT / "demo.min.js").write_text("// CycleCare's own reader and forecast, compiled from lib/ by tool/site/build_bundles.py\n" + text)
subprocess.run([HERE / "node_modules/.bin/esbuild", HERE / "coil/main.js", "--bundle", "--minify", "--format=iife",
                "--global-name=coilKit", "--target=es2020", "--legal-comments=inline", f"--outfile={OUT / 'coil.min.js'}"], cwd=HERE, check=True)
for name in ("demo.min.js", "coil.min.js"):
    print(name, (OUT / name).stat().st_size // 1024, "KB")
