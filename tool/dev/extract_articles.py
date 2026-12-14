"""Extract the pre-migration article content from the Dart sources.

Run before touching the catalogue. The JSON it writes becomes a test fixture:
the migration test asserts the new catalogue still carries exactly these
titles, read times, standfirsts and bodies, so nothing can be lost silently.
"""

import json
import re
import sys


def read_literal(chunk, start):
    """Read a Dart string literal (or run of concatenated ones) at `start`."""
    parts = []
    i = start
    while True:
        while i < len(chunk) and chunk[i] in " \n\r\t":
            i += 1
        if i >= len(chunk):
            break
        if chunk.startswith("'''", i) or chunk.startswith('"""', i):
            q = chunk[i : i + 3]
            j = chunk.index(q, i + 3)
            parts.append(chunk[i + 3 : j])
            i = j + 3
        elif chunk[i] in "'\"":
            q = chunk[i]
            j = i + 1
            buf = []
            while chunk[j] != q:
                if chunk[j] == "\\":
                    buf.append(chunk[j : j + 2])
                    j += 2
                else:
                    buf.append(chunk[j])
                    j += 1
            parts.append("".join(buf))
            i = j + 1
        else:
            break
        # Adjacent literal => Dart string concatenation; keep reading.
        k = i
        while k < len(chunk) and chunk[k] in " \n\r\t":
            k += 1
        if k < len(chunk) and chunk[k] in "'\"":
            i = k
            continue
        break
    text = "".join(parts)
    for esc, real in (("\\'", "'"), ('\\"', '"'), ("\\$", "$"), ("\\n", "\n"), ("\\\\", "\\")):
        text = text.replace(esc, real)
    return text


def field(chunk, name):
    m = re.search(r"\n    %s:\s*" % re.escape(name), chunk)
    if not m:
        return None
    return read_literal(chunk, m.end())


def parse(src):
    out = []
    for chunk in re.split(r"\n  Article\(", src)[1:]:
        ident = field(chunk, "id")
        if not ident:
            continue
        minutes = re.search(r"\n    readMinutes: (\d+),", chunk)
        category = re.search(r"\n    category: ArticleCategory\.(\w+),", chunk)
        icon = re.search(r"\n    icon: ([\w.]+),", chunk)
        out.append(
            {
                "id": ident,
                "title": field(chunk, "title"),
                "category": category.group(1) if category else None,
                "icon": icon.group(1) if icon else None,
                "readMinutes": int(minutes.group(1)) if minutes else None,
                "standfirst": field(chunk, "summary"),
                "body": field(chunk, "body").strip(),
            }
        )
    return out


def main():
    articles = []
    for path in sys.argv[1:-1]:
        with open(path, encoding="utf-8") as handle:
            articles.extend(parse(handle.read()))
    seen = set()
    for art in articles:
        assert art["id"] not in seen, "duplicate %s" % art["id"]
        for key, value in art.items():
            assert value not in (None, ""), "%s has no %s" % (art["id"], key)
        seen.add(art["id"])
    with open(sys.argv[-1], "w", encoding="utf-8", newline="\n") as handle:
        json.dump(articles, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    words = sum(len(a["body"].split()) for a in articles)
    print("%d articles, %d body words -> %s" % (len(articles), words, sys.argv[-1]))
    for art in articles:
        print("  %-22s %-11s %2d min  %4d words" % (art["id"], art["category"], art["readMinutes"], len(art["body"].split())))


main()
