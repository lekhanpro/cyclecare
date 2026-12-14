"""Generate the migrated article catalogue from the pre-migration fixture.

The 26 existing articles are written out mechanically rather than retyped, so
the migration cannot drop or reword a line. The only change per article is
`summary:` becoming `standfirst:`; bodies are copied byte for byte, and the
authoring markup they already use (`## ` and `- `) is exactly what the block
parser reads.
"""

import json
import sys

HEADER = '''import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import 'article.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The articles that existed before the typed-body migration
//
// GENERATED from test/fixtures/pre_migration_articles.json by
// tool/dev/gen_core_articles.py. The fixture was extracted from the previous
// `_kOriginalArticles` in education_screen.dart and `kNewArticles` in
// new_articles.dart, and the migration test compares this list against it
// field by field — so an edit here that changes a word will fail the build
// until the fixture is updated deliberately.
//
// Edit the content by editing this file and the fixture together. The
// generator exists to make the one-time migration verifiable, not to make the
// content read-only.
//
// Content rules, unchanged: describe mechanisms, name the symptoms worth
// escalating, and stop there. No dosages, no diagnoses, no "you have".
// ─────────────────────────────────────────────────────────────────────────────

/// The %d articles carried over from before the migration, in their original
/// order.
final List<Article> kCoreArticles = List.unmodifiable(<Article>[
'''

FOOTER = '''
]);
'''


def dart_string(value, indent):
    """A Dart literal for `value`, as a triple-quoted block when multiline."""
    assert "\\" not in value and "$" not in value, "needs escaping: %r" % value
    if "\n" not in value:
        assert "'" not in value or '"' not in value
        if "'" in value:
            return '"%s"' % value
        return "'%s'" % value
    assert "'''" not in value
    pad = " " * indent
    # Leading newline so the body starts at column 0 of the next line, and a
    # trailing one so the closing quotes sit on their own line, exactly as the
    # previous hand-written bodies were laid out.
    return "'''\n%s\n%s'''" % (value, pad)


def main():
    with open(sys.argv[1], encoding="utf-8") as handle:
        articles = json.load(handle)

    out = [HEADER % len(articles)]
    for art in articles:
        out.append("  Article(\n")
        out.append("    id: %s,\n" % dart_string(art["id"], 4))
        out.append("    title: %s,\n" % dart_string(art["title"], 4))
        out.append("    category: ArticleCategory.%s,\n" % art["category"])
        out.append("    icon: %s,\n" % art["icon"])
        out.append("    readMinutes: %d,\n" % art["readMinutes"])
        out.append("    standfirst: %s,\n" % dart_string(art["standfirst"], 4))
        out.append("    body: %s,\n" % dart_string(art["body"], 4))
        out.append("  ),\n")
    out.append(FOOTER.lstrip("\n"))

    text = "".join(out)
    with open(sys.argv[2], "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    print("%d articles -> %s (%d lines)" % (len(articles), sys.argv[2], text.count("\n")))


main()
