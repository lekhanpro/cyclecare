#!/usr/bin/env python3
"""Fingerprints of the legal text, block by block.

    python3 docs/site/legal.py   write legal.sums from the present pages

check.py fails when a listed block is no longer in its page word for word, so
legal text only ever changes on purpose: edit it, then run this.
"""
import hashlib
import html
import pathlib
import re

SRC = pathlib.Path(__file__).resolve().parent
PAGES = ("privacy", "terms", "delete-data")
BLOCK = re.compile(r"<(h1|h2|h3|p|li|th|td)\b[^>]*>(.*?)</\1>", re.S)


def blocks(name):
    body = (SRC / f"pages/{name}.html").read_text().split("\n---\n", 1)[1]
    for m in BLOCK.finditer(body):
        yield " ".join(html.unescape(re.sub(r"<[^>]+>", "", m[2])).split())


def fingerprint(text):
    return hashlib.sha256(text.encode()).hexdigest()[:16]


if __name__ == "__main__":
    out = [f"{name} {fingerprint(b)} {b[:60]}" for name in PAGES for b in blocks(name)]
    (SRC / "legal.sums").write_text("\n".join(out) + "\n")
    print(f"{len(out)} blocks")
