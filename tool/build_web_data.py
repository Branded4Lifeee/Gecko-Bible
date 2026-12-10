#!/usr/bin/env python3
"""Exports the app's databases into small files for the website.

    python3 tool/build_web_data.py [out_dir]

out_dir defaults to web/public/data. The files are made again from assets/ on
every build and never edited by hand. Layout:

  books.json                  every book (232) with its chapter count and guide
  text/<book>.json            the main text, by chapter: [label, heading, english, original, lang]
  tr/<code>/<book>.json       another translation, by chapter: [[number, text], ...]
  kjv/<book>.json             the King James, kept apart so the server can hold it back in the UK
  manifest.json               counts and sizes, read by the site and checked by the tests

Files are plain JSON; Cloudflare compresses them on the way out.
"""

import gzip
import json
import os
import shutil
import sqlite3
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, 'assets')

# Translations held back in some countries go in their own folder, which the
# Worker checks (web/worker/region.ts). Mirrors ukHeldTranslations in lib/data/region.dart.
HELD = {'kjv'}

LANGUAGES = {'he': 'he', 'arc': 'arc', 'el': 'el'}


def unpack(name, tmp):
    path = os.path.join(tmp, name.removesuffix('.gz'))
    with gzip.open(os.path.join(ASSETS, name)) as src, open(path, 'wb') as dst:
        shutil.copyfileobj(src, dst)
    return path


def write(out, rel, data):
    path = os.path.join(out, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
    return os.path.getsize(path)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'web', 'public', 'data')
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)
    sizes = {}

    with tempfile.TemporaryDirectory() as tmp:
        db = sqlite3.connect(unpack('bible.db.gz', tmp))
        db.execute('ATTACH DATABASE ? AS w', (unpack('writings.db.gz', tmp),))
        db.execute('ATTACH DATABASE ? AS g', (unpack('greek_apocrypha.db.gz', tmp),))
        db.execute('ATTACH DATABASE ? AS t', (unpack('translations.db.gz', tmp),))

        # As lib/data/merge_writings.dart: the writings database carries the
        # extra books and newer copies of a few main ones.
        db.execute(
            'CREATE TEMP TABLE v AS '
            'SELECT book, chapter, ord, label, heading, english, original, lang FROM main.verse '
            'WHERE book NOT IN (SELECT DISTINCT book FROM w.verse) '
            'UNION ALL SELECT book, chapter, ord, label, heading, english, original, lang FROM w.verse'
        )
        db.execute('CREATE INDEX temp.v_at ON v(book, chapter, ord)')

        books = []
        for row in db.execute(
            'SELECT b.id, b.code, b.name, b.section, i.intro, i.canons, i.date, i.year_from, i.year_to, '
            '(SELECT MAX(chapter) FROM v WHERE v.book = b.id) '
            'FROM (SELECT * FROM main.book UNION ALL SELECT * FROM w.book) b '
            'LEFT JOIN w.book_info i ON i.book = b.id ORDER BY b.id'
        ):
            id_, code, name, section, intro, canons, date, y0, y1, chapters = row
            if not chapters:
                continue
            books.append({
                'id': id_, 'code': code, 'name': name, 'section': section, 'chapters': chapters,
                'intro': intro or '', 'canons': canons or '', 'date': date or '',
                'from': y0, 'to': y1,
            })

        verse_count = 0
        for book in books:
            greek = {
                (c, o): text
                for c, o, text in db.execute(
                    'SELECT chapter, ord, original FROM g.greek WHERE book = ?', (book['id'],))
            }
            chapters = [[] for _ in range(book['chapters'])]
            for c, o, label, heading, english, original, lang in db.execute(
                'SELECT chapter, ord, label, heading, english, original, lang FROM v '
                'WHERE book = ? ORDER BY chapter, ord', (book['id'],)
            ):
                if original is None and (c, o) in greek:
                    original, lang = greek[(c, o)], 'el'
                chapters[c - 1].append([label, heading, english, original, LANGUAGES.get(lang)])
                verse_count += 1
            sizes[f"text/{book['id']}.json"] = write(out, f"text/{book['id']}.json", chapters)

        codes = [c for (c,) in db.execute('SELECT DISTINCT code FROM t.verse ORDER BY code')]
        translations = {}
        for code in codes:
            have = []
            for (book_id,) in db.execute(
                'SELECT DISTINCT book FROM t.verse WHERE code = ? ORDER BY book', (code,)
            ):
                by_chapter = {}
                for c, n, text in db.execute(
                    'SELECT chapter, number, text FROM t.verse WHERE code = ? AND book = ? '
                    'ORDER BY chapter, number', (code, book_id)
                ):
                    by_chapter.setdefault(c, []).append([n, text])
                top = max(by_chapter)
                data = [by_chapter.get(c, []) for c in range(1, top + 1)]
                if code == 'kjv':
                    rel = f'kjv/{book_id}.json'
                elif code in HELD:
                    rel = f'held/{code}/{book_id}.json'
                else:
                    rel = f'tr/{code}/{book_id}.json'
                sizes[rel] = write(out, rel, data)
                have.append(book_id)
            translations[code] = {'books': have, 'held': code in HELD}

        write(out, 'books.json', books)
        manifest = {
            'books': len(books),
            'verses': verse_count,
            'translations': translations,
            'files': len(sizes) + 2,
            'bytes': sum(sizes.values()),
            'largest': max(sizes.items(), key=lambda kv: kv[1]),
        }
        write(out, 'manifest.json', manifest)
        print(f"{manifest['books']} books, {verse_count} verses, {manifest['files']} files, "
              f"{manifest['bytes'] / 1048576:.1f} MiB; largest {manifest['largest'][0]} "
              f"{manifest['largest'][1] / 1024:.0f} KiB")


if __name__ == '__main__':
    main()
