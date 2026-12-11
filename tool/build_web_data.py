#!/usr/bin/env python3
"""Exports the app's databases into small files for the website.

    python3 tool/build_web_data.py [out_dir]

out_dir defaults to web/public/data. The files are made again from assets/ on
every build and never edited by hand. Layout:

  books.json                  every book (232) with its chapter count and guide
  text/<book>.json            the main text, by chapter: [label, heading, english, original, lang, setting]
                              setting is null or {g: 1 (room above), l: [[start, level]...], n: [[at, note]...]}
  art.json                    Doré's engravings with their place (from lib/art/art_content.dart)
  art/<thumb|hero>/<n>.webp   the engravings themselves (copied from assets/art)
  omitted.json                verses the main text skips: {book: {chapter: {verse: peshitta english}}}
  words/<book>.json           original words by chapter, then verse: {verse: [[text, translit, gloss, strong, morph]...]}
  xref/<book>.json            cross-references by chapter: {verse: [[book, chapter, verse, end, votes]...]} strongest first (30 at most),
                              and printed links of the other writings {verse or -1: [[book, chapter, verse, end, loose]...]} under "l"
  mh/<book>.json, jfb/<book>.json   commentary by chapter: [[from verse, text]...]
  names/<book>.json           people and places named, by chapter: {verse: [name id...]}, "g" for guesses
  names.json                  every person and place: [id, name, kind, summary, latitude, longitude,
                              verses naming them, first verse naming them as a search id (below)]
  lex/<H|G><n>.json           lexicon in shards of 500 numbers: {strong: [lemma, translit, gloss, definition]}
  occ/<H|G><n>.json           verses using each word, same shards: {strong: ["book.chapter.verse"...]}
  search/words.json           every English word of the main text, with how many verses use it
  search/<ab>.json            verses using each word, by its first two letters: {word: [first id, gap, gap...]}
                              where an id is book * 10^7 + chapter * 10^4 + verse number
  plans.json                  the app's reading plans; lengths.json: letters in each chapter, {book: [chapter...]}
  paths.json                  the study paths of lib/study/paths_content.dart
  feasts.json                 the feasts of lib/data/calendar.dart; held/daily-light.json: Daily Light (King James)
  prayer/                     the 1979 prayer book: psalter, lectionary (Daily Office and holy days), collects, the daily offices
  charts.json                 family trees and tables, assets/charts.json.gz unpacked
  map.json                    coasts, rivers and lakes as [longitude, latitude, ...] lines
  arcs.bin.gz                 every cross-reference as arcs, assets/arcs.bin.gz as it is
  meaning.bin.gz              assets/meaning.bin gzipped, for finding verses by meaning (lib/data/meaning.dart)
  dict/terms.json             dictionary entries: [[term, source, shard]...]; dict/<letter>.json: {"source|term": body}
  tr/<code>/<book>.json       another translation, by chapter: [[number, text], ...]
  kjv/<book>.json             the King James, kept apart so the server can hold it back in the UK
  daily.json                  the verse of the day, as the app's home screen widget picks it (lib/home_widgets):
                              [[reference, text, book code, chapter, verse], ...] in the order the days take them;
                              day n (days since 1970 by the reader's clock) has entry n % length
  manifest.json               counts and sizes, read by the site and checked by the tests

Files are plain JSON; Cloudflare compresses them on the way out.
"""

import gzip
import json
import math
import os
import re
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


def shard(strong):
    """'H7225G' -> 'H14': lexicon and word-use files hold 500 numbers each."""
    m = re.match(r'([HG])(\d+)', strong or '')
    return f'{m.group(1)}{int(m.group(2)) // 500}' if m else None


def export_study(db, out, books, sizes):
    def put(rel, data):
        if data:
            sizes[rel] = write(out, rel, data)

    for book in books:
        b = book['id']
        words = {}
        for c, v, text, translit, gloss, strong, morph in db.execute(
            'SELECT chapter, verse, text, translit, gloss, strong, morph FROM main.word '
            'WHERE book = ? ORDER BY chapter, verse, pos', (b,)
        ):
            words.setdefault(str(c), {}).setdefault(str(v), []).append([text, translit, gloss, strong, morph])
        put(f'words/{b}.json', words)

        xref = {}
        for c, v, tb, tc, tv, te, votes in db.execute(
            'SELECT chapter, verse, to_book, to_chapter, to_verse, to_end, votes FROM main.xref '
            'WHERE book = ? ORDER BY chapter, verse, votes DESC', (b,)
        ):
            here = xref.setdefault(str(c), {}).setdefault(str(v), [])
            if len(here) < 30:
                here.append([tb, tc, tv, te, votes])
        for c, v, tb, tc, tv, te, loose in db.execute(
            'SELECT chapter, verse, to_book, to_chapter, to_verse, to_end, loose FROM w.link '
            'WHERE book = ? ORDER BY chapter, verse, loose, to_book, to_chapter, to_verse', (b,)
        ):
            here = xref.setdefault(str(c), {}).setdefault('l', {}).setdefault(str(v), [])
            if [tb, tc, tv, te, loose] not in here:
                here.append([tb, tc, tv, te, loose])
        put(f'xref/{b}.json', xref)

        for name, table in (('mh', 'main.commentary'), ('jfb', 's.jfb')):
            notes = {}
            for c, v, body in db.execute(
                f'SELECT chapter, verse, body FROM {table} WHERE book = ? ORDER BY chapter, verse', (b,)
            ):
                notes.setdefault(str(c), []).append([v, body])
            put(f'{name}/{b}.json', notes)

        names = {}
        for c, v, n in db.execute(
            'SELECT DISTINCT chapter, verse, name FROM w.mention WHERE book = ? ORDER BY chapter, verse, name', (b,)
        ):
            names.setdefault(str(c), {}).setdefault(str(v), []).append(n)
        for c, v, n in db.execute(
            'SELECT DISTINCT chapter, verse, name FROM w.guess WHERE book = ? ORDER BY chapter, verse, name', (b,)
        ):
            names.setdefault(str(c), {}).setdefault('g', {}).setdefault(str(v), []).append(n)
        put(f'names/{b}.json', names)

    sizes['names.json'] = write(out, 'names.json', [list(r) for r in db.execute(
        'SELECT id, name, kind, summary, latitude, longitude, '
        '(SELECT COUNT(*) FROM w.mention m WHERE m.name = n.id), '
        '(SELECT MIN(book * 10000000 + chapter * 10000 + verse) FROM w.mention m WHERE m.name = n.id) '
        'FROM w.name n ORDER BY id')])

    lex = {}
    for strong, lemma, translit, gloss, definition in db.execute(
        'SELECT strong, lemma, translit, gloss, definition FROM main.lexicon'
    ):
        k = shard(strong)
        if k:
            lex.setdefault(k, {})[strong] = [lemma, translit, gloss, definition]
    for k, v in lex.items():
        put(f'lex/{k}.json', v)

    occ = {}
    for strong, b, c, v in db.execute(
        'SELECT DISTINCT strong, book, chapter, verse FROM main.word ORDER BY book, chapter, verse'
    ):
        k = shard(strong)
        if k:
            occ.setdefault(k, {}).setdefault(strong, []).append(f'{b}.{c}.{v}')
    for k, v in occ.items():
        put(f'occ/{k}.json', v)


WORD = re.compile(r"[a-z]+")


def search_key(word):
    k = word[:2]
    return k if re.fullmatch(r'[a-z]{1,2}', k) else '_'


def export_search(db, out, sizes):
    """A word index of the main text, so search needs no server."""
    postings = {}
    for b, c, label, english in db.execute('SELECT book, chapter, label, english FROM v ORDER BY book, chapter, ord'):
        m = re.match(r'\d+', label)
        if not m:
            continue
        vid = b * 10**7 + c * 10**4 + int(m.group())
        for w in set(WORD.findall(english.lower())):
            postings.setdefault(w, []).append(vid)
    shards = {}
    counts = {}
    for w, ids in postings.items():
        ids = sorted(set(ids))
        counts[w] = len(ids)
        enc = [ids[0]] + [ids[i] - ids[i - 1] for i in range(1, len(ids))]
        shards.setdefault(search_key(w), {})[w] = enc
    sizes['search/words.json'] = write(out, 'search/words.json', counts)
    for k, v in shards.items():
        sizes[f'search/{k}.json'] = write(out, f'search/{k}.json', v)

    terms = []
    bodies = {}
    for source, table in (('Easton', 'main.dictionary'), ('Smith', 's.smith')):
        for term, body in db.execute(f'SELECT term, body FROM {table} ORDER BY term COLLATE NOCASE'):
            first = term[:1].lower()
            k = first if first.isalpha() and first.isascii() else '_'
            shard = bodies.setdefault(k, {})
            key = f'{source}|{term}'
            if key in shard:  # the same heading twice: keep both articles under it
                shard[key] += '\n\n' + body
            else:
                shard[key] = body
                terms.append([term, source, k])
    terms.sort(key=lambda t: (t[0].lower(), t[1]))
    sizes['dict/terms.json'] = write(out, 'dict/terms.json', terms)
    for k, v in bodies.items():
        sizes[f'dict/{k}.json'] = write(out, f'dict/{k}.json', v)


def export_plans(db, out, sizes):
    """The app's reading plans (lib/data/reading_plan.dart) and how long each chapter is."""
    dart = open(os.path.join(ROOT, 'lib', 'data', 'reading_plan.dart'), encoding='utf-8').read()
    cat = dart[dart.index('static const _catalogue'):dart.index('/// Plans set out by hand')]
    plans = []
    for gm in re.finditer(r"\(\s*'([^']+)',\s*\[(.*?)\n\s{10}\],\s*\)", cat, re.S):
        for pm in re.finditer(r"\(\s*'([^']+)',\s*'([^']+)',\s*\[([^\]]*)\],\s*(\d+),?\s*\)", gm.group(2)):
            runs = [[int(a), int(b)] for a, b in re.findall(r'\((\d+), (\d+)\)', pm.group(3))]
            plans.append({'key': pm.group(1), 'title': pm.group(2), 'group': gm.group(1), 'tracks': [runs], 'days': int(pm.group(4))})
    plans.append({'key': 'mix', 'title': 'Old and New side by side, one year', 'group': 'The whole Bible', 'tracks': [[[1, 39]], [[55, 81]]], 'days': 365})
    if not re.search(r"'mix',\s*'Old and New side by side, one year',\s*\[\s*\[\(1, 39\)\],\s*\[\(55, 81\)\],\s*\],\s*365", dart):
        raise SystemExit('reading_plan.dart changed: check the side by side plan')
    mc = open(os.path.join(ROOT, 'lib', 'data', 'mccheyne_days.dart'), encoding='utf-8').read()
    days = re.findall(r"^  '([^']+)',$", mc, re.M)
    if len(days) != 365:
        raise SystemExit(f'M\'Cheyne: {len(days)} days')
    plans.append({'key': 'mccheyne', 'title': 'M’Cheyne: the Bible in a year, four chapters a day', 'group': 'The whole Bible', 'listing': days, 'days': 365})
    listed = dart[dart.index('static const _listed'):dart.index('/// The chapters to read on each day')]
    for gm in re.finditer(r"\(\s*'([^']+)',\s*\[(.*?)\n\s{6}\],\s*\)", listed, re.S):
        for key, title, text in re.findall(r"\(\s*'([^']+)',\s*'([^']+)',\s*'([^']+)',?\s*\)", gm.group(2)):
            plans.append({'key': key, 'title': title, 'group': gm.group(1), 'listing': text.split(' / '), 'days': len(text.split(' / '))})
    sizes['plans.json'] = write(out, 'plans.json', plans)
    lengths = {}
    for b, c, n in db.execute('SELECT book, chapter, SUM(LENGTH(english)) FROM v GROUP BY book, chapter ORDER BY book, chapter'):
        lengths.setdefault(str(b), []).append(n)
    sizes['lengths.json'] = write(out, 'lengths.json', lengths)
    return len(plans)


OFFICES = ['morning-rite-one', 'morning-rite-two', 'noonday', 'evening-rite-one', 'evening-rite-two', 'compline']


def export_prayer(out, sizes, tmp):
    """The Book of Common Prayer (1979) and the Daily Office lectionary (lib/data/prayerbook.dart)."""
    db = sqlite3.connect(unpack('prayerbook.db.gz', tmp))
    psalter = {}
    for num, verse, text in db.execute('SELECT num, verse, text FROM psalm ORDER BY num, verse'):
        psalter.setdefault(str(num), []).append([verse, text])
    sizes['prayer/psalter.json'] = write(out, 'prayer/psalter.json', psalter)
    lect = {
        'dolect': {f'{y}|{w}|{d}': json.loads(data) for y, w, d, data in db.execute('SELECT year, week, day, data FROM dolect')},
        'holyday': {day: {'title': title, 'collect': collect, 'data': json.loads(data)} for day, title, collect, data in db.execute('SELECT day, title, collect, data FROM holyday')},
        'psalmday': {str(d): [am.split(','), pm.split(',')] for d, am, pm in db.execute('SELECT day, am, pm FROM psalmday')},
    }
    sizes['prayer/lectionary.json'] = write(out, 'prayer/lectionary.json', lect)
    collects = {}
    for rite, grp, title, text, notes in db.execute('SELECT rite, grp, title, text, notes FROM collect ORDER BY rite, grp, ord'):
        collects.setdefault(rite, {}).setdefault(grp, {})[title] = [text, notes]
    sizes['prayer/collects.json'] = write(out, 'prayer/collects.json', collects)
    for sid in OFFICES:
        if not db.execute('SELECT 1 FROM service WHERE id = ?', (sid,)).fetchone():
            raise SystemExit(f'prayer book: no service {sid}')
    # Every service, for the prayer book to browse (lib/prayer/prayer_book_screen.dart).
    index = {}
    for sid, kind, name, body in db.execute('SELECT id, kind, name, body FROM service ORDER BY rowid'):
        index.setdefault(kind, []).append([sid, name])
        sizes[f'prayer/{sid}.json'] = write(out, f'prayer/{sid}.json', {'id': sid, 'kind': kind, 'name': name, **json.loads(body)})
    sizes['prayer/services.json'] = write(out, 'prayer/services.json', index)
    canticles = [[n, t, la, so, no, body.split('\n')] for n, t, la, so, no, body in db.execute('SELECT num, title, latin, source, note, body FROM canticle ORDER BY num')]
    sizes['prayer/canticles.json'] = write(out, 'prayer/canticles.json', canticles)
    db.close()


DART_STRING = re.compile(r"'((?:[^'\\]|\\.)*)'")


def dart_strings(text):
    """The string literals in some Dart source, with escapes undone."""
    return [re.sub(r'\\(.)', r'\1', m) for m in DART_STRING.findall(text)]


def stand_alone(text):
    """As standAlone in lib/home_widgets/home_widgets.dart: quotation marks
    left open or closed by cutting a verse out are dropped."""
    def letter(c):
        return c.isalpha()

    def in_word(i):
        return 0 < i and i + 1 < len(text) and letter(text[i - 1]) and letter(text[i + 1])

    unmatched = set()
    for open_, close in (('\u201c', '\u201d'), ('\u2018', '\u2019')):
        waiting = []
        for i, c in enumerate(text):
            if c == open_:
                waiting.append(i)
            elif c == close:
                if close == '\u2019' and in_word(i):
                    continue
                if waiting:
                    waiting.pop()
                else:
                    unmatched.add(i)
        unmatched.update(waiting)
    kept = ''.join(c for i, c in enumerate(text) if i not in unmatched).strip()
    return '\u2026' + kept if re.match('[a-z]', kept) else kept


def export_daily(db, out, books, sizes):
    """The verse of the day, as verseCards in lib/home_widgets/home_widgets.dart."""
    with open(os.path.join(ROOT, 'lib', 'home_widgets', 'daily_verses.dart'), encoding='utf-8') as f:
        source = f.read()
    refs = dart_strings(source[source.index('['):])
    short = {'songofsongs': 'song', 'songofsolomon': 'song'}

    def plain(name):
        return name.lower().replace(' ', '')

    cards = []
    for ref in refs:
        first, _, last = ref.partition('-')
        m = re.match(r'^\s*(.*?[A-Za-z])\.?\s*(\d+)\s*[:.]\s*(\d+)\s*$', first)
        if not m:
            continue
        wanted = short.get(plain(m[1]), plain(m[1]))
        book = next((b for b in books if plain(b['name']) == wanted), None) or \
            next((b for b in books if plain(b['name']).startswith(wanted)), None)
        chapter, start = int(m[2]), int(m[3])
        if not book or not 1 <= chapter <= book['chapters']:
            continue
        end = int(last) if last else start
        parts = []
        for verse in range(start, end + 1):
            row = db.execute('SELECT english FROM v WHERE book = ? AND chapter = ? AND CAST(label AS INTEGER) = ? '
                             'ORDER BY ord LIMIT 1', (book['id'], chapter, verse)).fetchone()
            parts.append(row[0] if row else '')
        text = ' '.join(parts).strip()
        if not text:
            continue
        cards.append([ref.replace('-', '\u2013'), stand_alone(text), book['code'], chapter, start])
    if not cards:
        raise SystemExit('no verses of the day found in lib/home_widgets/daily_verses.dart')
    # Step through the list so that neighbouring days come from different books.
    step = 89
    while math.gcd(step, len(cards)) != 1:
        step += 1
    daily = [cards[i * step % len(cards)] for i in range(len(cards))]
    sizes['daily.json'] = write(out, 'daily.json', daily)


def export_feasts(out, sizes):
    """The feasts of lib/data/calendar.dart, and Daily Light (King James words, so held back in the UK)."""
    dart = open(os.path.join(ROOT, 'lib', 'data', 'calendar.dart'), encoding='utf-8').read()
    body = dart[dart.index('const feasts = <Feast>['):dart.index('Feast feast(String id)')]
    feasts = []
    for block in re.split(r'\n  Feast\(', body)[1:]:
        head, readings = block.split('[', 1)
        kind = re.search(r'FeastKind\.(\w+)', head).group(1)
        before, after = head.split(f'FeastKind.{kind}')
        fid, name = dart_strings(before)
        about = ''.join(dart_strings(after))
        reads = []
        for args in re.findall(r'Reading\(((?:[^()]|\([^()]*\))*)\)', readings):
            parts = dart_strings(args)
            reads.append([parts[0], parts[1] if len(parts) > 1 else parts[0]])
        feasts.append({'id': fid, 'name': name, 'kind': kind, 'about': about, 'readings': reads})
    if len(feasts) != 18 or not all(f['readings'] and f['about'] for f in feasts):
        raise SystemExit(f'calendar.dart: {len(feasts)} feasts read; check the parser')
    sizes['feasts.json'] = write(out, 'feasts.json', feasts)
    with gzip.open(os.path.join(ASSETS, 'daily_light.json.gz')) as f:
        light = json.load(f)
    sizes['held/daily-light.json'] = write(out, 'held/daily-light.json', light)
    return len(feasts)


ANY_STRING = re.compile(r"'((?:[^'\\]|\\.)*)'|\"((?:[^\"\\]|\\.)*)\"")


def export_credits(out, sizes):
    """The sources and credits of lib/about_screen.dart, word for word."""
    dart = open(os.path.join(ROOT, 'lib', 'about_screen.dart'), encoding='utf-8').read()
    body = dart[dart.index('_credits = ['):dart.index('];', dart.index('_credits = ['))]
    credits = []
    for block in re.findall(r'\(\s*((?:\'(?:[^\'\\]|\\.)*\'|"(?:[^"\\]|\\.)*"|\s|,)+)\)', body):
        parts = [re.sub(r'\\(.)', r'\1', a or b) for a, b in ANY_STRING.findall(block)]
        if len(parts) == 2:
            credits.append(parts)
    if len(credits) < 40:
        raise SystemExit(f'about_screen.dart: only {len(credits)} credits read; check the parser')
    sizes['credits.json'] = write(out, 'credits.json', credits)
    return len(credits)


def export_tyndale(out, sizes, tmp):
    """Tyndale Open Study Notes: the notes and introduction of each book, and the articles."""
    t = sqlite3.connect(unpack('tyndale.db.gz', tmp))
    books = {}
    for b, c1, v1, c2, v2, body in t.execute('SELECT book, c1, v1, c2, v2, body FROM note ORDER BY book, seq'):
        books.setdefault(b, {'notes': []})['notes'].append([c1, v1, c2, v2, body])
    for b, purpose, author, date, setting, body in t.execute('SELECT book, purpose, author, date, setting, body FROM intro'):
        books.setdefault(b, {'notes': []})['intro'] = {'purpose': purpose, 'author': author, 'date': date, 'setting': setting, 'body': body}
    for b, data in books.items():
        sizes[f'tyndale/{b}.json'] = write(out, f'tyndale/{b}.json', data)
    articles = [list(r) for r in t.execute('SELECT id, kind, title, body FROM article ORDER BY id')]
    sizes['tyndale/articles.json'] = write(out, 'tyndale/articles.json', articles)
    t.close()
    if len(books) < 66 or len(articles) < 400:
        raise SystemExit('tyndale.db: fewer notes or articles than expected')


def export_cited(db, out, sizes):
    """Where the ancient writings point at a verse (the app's citedBy), by the verse pointed at."""
    cited = {}
    for fb, fc, fv, tb, tc, tv, te in db.execute(
        'SELECT book, chapter, verse, to_book, to_chapter, to_verse, to_end FROM w.link ORDER BY book, chapter, verse'
    ):
        cited.setdefault(tb, {}).setdefault(str(tc), []).append([tv, te or tv, fb, fc, fv])
    for b, data in cited.items():
        sizes[f'cited/{b}.json'] = write(out, f'cited/{b}.json', data)


def dart_value(src):
    """Reads the Dart constants the app writes its content in: calls such as
    Name('a', b: [...]), lists, strings (adjacent ones joined) and identifiers.
    A call becomes {'_': name, 'args': [...], **named}."""
    token = re.compile(r'''\s*(?:(?://[^\n]*\n|const\s+|<[A-Za-z_][\w<>, ?]*>(?=\s*[\[{(]))\s*)*('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"|-?\d+(?:\.\d+)?|[A-Za-z_][A-Za-z0-9_.]*|[()\[\],:])''')
    pos = 0

    def peek():
        m = token.match(src, pos)
        return m.group(1) if m else None

    def take():
        nonlocal pos
        m = token.match(src, pos)
        if not m:
            raise SystemExit(f'cannot read Dart near {src[pos:pos + 40]!r}')
        pos = m.end()
        return m.group(1)

    def value():
        t = take()
        if t[0] in '\'"':
            parts = [t]
            while (peek() or ' ')[0] in '\'"':
                parts.append(take())
            return ''.join(re.sub(r'\\(.)', r'\1', x[1:-1]) for x in parts)
        if re.fullmatch(r'-?\d+(?:\.\d+)?', t):
            return float(t) if '.' in t else int(t)
        if t in ('true', 'false', 'null'):
            return {'true': True, 'false': False, 'null': None}[t]
        if t == '(':
            out = []
            while peek() != ')':
                out.append(value())
                if peek() == ',':
                    take()
            take()
            return out
        if t == '[':
            out = []
            while peek() != ']':
                out.append(value())
                if peek() == ',':
                    take()
            take()
            return out
        if peek() == '(':
            take()
            call = {'_': t, 'args': []}
            while peek() != ')':
                if re.fullmatch(r'[A-Za-z_]\w*', peek() or '') and token.match(src, token.match(src, pos).end()) and token.match(src, token.match(src, pos).end()).group(1) == ':':
                    name = take()
                    take()
                    call[name] = value()
                else:
                    call['args'].append(value())
                if peek() == ',':
                    take()
            take()
            return call
        return t

    return value()


def dart_const(path, name):
    """The value of `const name = ...;` in a Dart file of the app."""
    dart = open(os.path.join(ROOT, path), encoding='utf-8').read()
    start = re.search(rf'\bconst {name}\s*=\s*', dart)
    if not start:
        raise SystemExit(f'{path}: no const {name}')
    return dart_value(dart[start.end():])


def export_lists(out, sizes):
    """The app's own lists, written as Dart constants: passages by kind, stories
    told side by side or told again, and where the copies differ."""
    def call(c, fields):
        return {**{f: c['args'][i] for i, f in enumerate(fields) if i < len(c['args'])}, **{k: v for k, v in c.items() if k not in ('_', 'args')}}
    kinds = [call(k, ['id', 'title', 'under', 'items']) for k in dart_const('lib/data/kinds.dart', 'kinds')]
    parallels = dart_const('lib/compare/parallels.dart', 'parallels')
    retold = [call(r, ['group', 'title', 'under', 'first', 'others']) for r in dart_const('lib/data/retold.dart', 'retold')]
    groups = dart_const('lib/data/retold.dart', 'retoldGroups')
    variants = [call(v, []) for v in dart_const('lib/data/variants.dart', 'variants')]
    intro = dart_const('lib/data/variants.dart', 'variantsIntro')
    if not (len(kinds) > 5 and all(k['items'] for k in kinds) and len(parallels) > 10 and len(retold) > 10 and len(variants) > 5 and all(v.get('early') for v in variants)):
        raise SystemExit('kinds, parallels, retold or variants: check the parser')
    aramaic = {
        'words': [call(w, []) for w in dart_const('lib/study/aramaic_screen.dart', 'jesusWords')],
        'passages': [call(p, ['book', 'reference', 'about']) for p in dart_const('lib/study/aramaic_screen.dart', 'aramaicPassages')],
        'links': [call(l, ['title', 'about', 'url']) for l in dart_const('lib/study/aramaic_screen.dart', '_links')],
    }
    if len(aramaic['words']) < 5 or not all(w.get('aramaic') and w.get('reference') for w in aramaic['words']):
        raise SystemExit('aramaic_screen.dart: check the parser')
    data = {'kinds': kinds, 'parallels': parallels, 'retold': retold, 'retoldGroups': groups, 'variants': variants, 'variantsIntro': intro, 'aramaic': aramaic}
    sizes['lists.json'] = write(out, 'lists.json', data)
    for name in ('quotes', 'guides', 'vocab'):
        with gzip.open(os.path.join(ASSETS, f'{name}.json.gz')) as f:
            sizes[f'{name}.json'] = write(out, f'{name}.json', json.load(f))


def export_topics(out, sizes, tmp):
    """Nave's Topical Bible: the list of topics, and each topic's parts in shards of 100."""
    t = sqlite3.connect(unpack('topics.db.gz', tmp))
    index = [list(r) for r in t.execute('SELECT id, term FROM topic ORDER BY term COLLATE NOCASE')]
    shards = {}
    for topic, depth, text, see, refs in t.execute('SELECT topic, depth, text, see, refs FROM part ORDER BY topic, ord'):
        shards.setdefault(topic // 100, {}).setdefault(str(topic), []).append([depth, text, see or '', refs or ''])
    sizes['topics/index.json'] = write(out, 'topics/index.json', index)
    for k, v in shards.items():
        sizes[f'topics/{k}.json'] = write(out, f'topics/{k}.json', v)
    t.close()


def export_peshitta(db, out, sizes):
    """The Syriac New Testament with Murdock's English, by book: {chapter: [[verse, syriac, english]]}."""
    books = {}
    for b, c, v, syriac, english in db.execute('SELECT book, chapter, verse, syriac, english FROM p.verse ORDER BY book, chapter, verse'):
        books.setdefault(b, {}).setdefault(str(c), []).append([v, syriac, english])
    for b, data in books.items():
        sizes[f'peshitta/{b}.json'] = write(out, f'peshitta/{b}.json', data)


def export_stories(out, sizes):
    """The 50 story books' words, covers and small pictures, and, when the
    pictures release has been downloaded (PICTURES names the folder), every
    full picture of the stories and the engravings as its own file."""
    with open(os.path.join(ASSETS, 'stories.json'), encoding='utf-8') as f:
        stories = json.load(f)['stories']
    dart = open(os.path.join(ROOT, 'lib', 'stories', 'story_data.dart'), encoding='utf-8').read()
    books = [{'number': int(n), 'title': t, 'first': int(a), 'last': int(b)}
             for n, t, a, b in re.findall(r"StoryBook\((\d+), '((?:[^'\\]|\\.)*)', (\d+), (\d+)\)", dart)]
    if len(stories) != 50 or len(books) != 7:
        raise SystemExit('stories: expected 50 stories in 7 books')
    for name in os.listdir(os.path.join(ASSETS, 'stories')):
        if name.endswith('.webp'):
            dst = os.path.join(out, 'stories', name)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(os.path.join(ASSETS, 'stories', name), dst)
            sizes[f'stories/{name}'] = os.path.getsize(dst)
    pictures = os.environ.get('PICTURES')
    have = {'stories': False, 'art': False}
    for name in ('stories', 'art'):
        index = pictures and os.path.join(pictures, f'{name}.json')
        if not index or not os.path.exists(index):
            continue
        items = json.load(open(index))['items']
        with open(os.path.join(pictures, f'{name}.pack'), 'rb') as pack:
            for key, item in items.items():
                pack.seek(item['at'])
                for i, length in enumerate(item['parts']):
                    rel = f'pictures/{name}/{key}/{i + 1}.webp' if name == 'stories' else f'pictures/art/{key}.webp'
                    path = os.path.join(out, rel)
                    os.makedirs(os.path.dirname(path), exist_ok=True)
                    with open(path, 'wb') as f:
                        f.write(pack.read(length))
                    sizes[rel] = length
        have[name] = True
    sizes['stories.json'] = write(out, 'stories.json', {'books': books, 'stories': stories, 'pictures': have})


def export_paths(out, sizes):
    """The study paths of lib/study/paths_content.dart."""
    dart = open(os.path.join(ROOT, 'lib', 'study', 'paths_content.dart'), encoding='utf-8').read()
    start = dart.index('const studyPaths = [') + len('const studyPaths = ')
    raw = dart_value(dart[start:])
    kinds = {'WordLook': 'word', 'PlaceLook': 'place', 'CompareLook': 'compare', 'VerseLook': 'verse'}
    paths = []
    for p in raw:
        pid, group, title, opening, steps = p['args']
        paths.append({'id': pid, 'group': group, 'title': title, 'opening': opening, 'steps': [
            {'title': st['args'][0], 'read': st.get('read', []), 'note': st.get('note', ''), 'question': st.get('question', ''),
             'looks': [[kinds[l['_']], *l['args']] for l in st.get('looks', [])]}
            for st in steps]})
    if len(paths) != dart.count('  StudyPath(\n') or not all(p['steps'] for p in paths):
        raise SystemExit('paths_content.dart: check the parser')
    sizes['paths.json'] = write(out, 'paths.json', paths)
    return len(paths)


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
        db.execute('ATTACH DATABASE ? AS l', (unpack('layout.db.gz', tmp),))
        db.execute('ATTACH DATABASE ? AS p', (unpack('peshitta.db.gz', tmp),))
        db.execute('ATTACH DATABASE ? AS s', (unpack('study.db.gz', tmp),))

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
            settings = {}
            for c, o, gap, lines in db.execute(
                'SELECT chapter, ord, gap, lines FROM l.layout WHERE book = ?', (book['id'],)
            ):
                s_ = settings.setdefault((c, o), {})
                if gap:
                    s_['g'] = 1
                if lines:
                    s_['l'] = [[int(a), int(b)] for a, b in (x.split(':') for x in lines.split(','))]
            for c, o, at, text in db.execute(
                'SELECT chapter, ord, at, text FROM l.note WHERE book = ? ORDER BY chapter, ord, n',
                (book['id'],)
            ):
                settings.setdefault((c, o), {}).setdefault('n', []).append([at, text])
            chapters = [[] for _ in range(book['chapters'])]
            for c, o, label, heading, english, original, lang in db.execute(
                'SELECT chapter, ord, label, heading, english, original, lang FROM v '
                'WHERE book = ? ORDER BY chapter, ord', (book['id'],)
            ):
                if original is None and (c, o) in greek:
                    original, lang = greek[(c, o)], 'el'
                chapters[c - 1].append(
                    [label, heading, english, original, LANGUAGES.get(lang), settings.get((c, o)) or None])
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
        export_study(db, out, books, sizes)
        export_search(db, out, sizes)
        export_plans(db, out, sizes)
        export_prayer(out, sizes, tmp)
        export_feasts(out, sizes)
        export_daily(db, out, books, sizes)
        export_paths(out, sizes)
        export_credits(out, sizes)
        export_tyndale(out, sizes, tmp)
        export_cited(db, out, sizes)
        export_lists(out, sizes)
        export_topics(out, sizes, tmp)
        export_peshitta(db, out, sizes)
        export_stories(out, sizes)
        # Finding by meaning: the app's file, gzipped since the site serves it as it is.
        with open(os.path.join(ASSETS, 'meaning.bin'), 'rb') as f:
            packed = gzip.compress(f.read(), 9, mtime=0)
        with open(os.path.join(out, 'meaning.bin.gz'), 'wb') as f:
            f.write(packed)
        sizes['meaning.bin.gz'] = len(packed)
        # Every cross-reference as arcs (lib/connect/arc_data.dart), as the app has it.
        shutil.copyfile(os.path.join(ASSETS, 'arcs.bin.gz'), os.path.join(out, 'arcs.bin.gz'))
        sizes['arcs.bin.gz'] = os.path.getsize(os.path.join(out, 'arcs.bin.gz'))
        # Family trees and tables (lib/data/charts.dart).
        with gzip.open(os.path.join(ASSETS, 'charts.json.gz')) as f:
            sizes['charts.json'] = write(out, 'charts.json', json.load(f))
        # Coasts, rivers and lakes for the maps (lib/study/bible_map.dart).
        with gzip.open(os.path.join(ASSETS, 'map.json.gz')) as f:
            sizes['map.json'] = write(out, 'map.json', json.load(f))
        by_name = {b['name'].lower(): b for b in books}
        by_code = {b['code']: b for b in books}

        # Doré's engravings, as placed in the app.
        dart = open(os.path.join(ROOT, 'lib', 'art', 'art_content.dart'), encoding='utf-8').read()
        heroes = {int(n) for n in re.search(r'heroNumbers = \{([^}]*)\}', dart).group(1).replace('/', ' ').split(',') if n.strip()}
        art = []
        for n, title, passage in re.findall(r"Engraving\((\d+), '((?:[^'\\]|\\.)*)', '([^']*)'\)", dart):
            m = re.fullmatch(r'(.+?) (\d+):(\d+)(?:-(\d+))?', passage)
            b = by_name.get(m.group(1).lower()) if m else None
            if not b:
                raise SystemExit(f'engraving {n}: no book for {passage!r}')
            key = f'{int(n):03d}'
            size = 'hero' if int(n) in heroes else 'thumb'
            dst = os.path.join(out, 'art', size, f'{key}.webp')
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(os.path.join(ASSETS, 'art', size, f'{key}.webp'), dst)
            sizes[f'art/{size}/{key}.webp'] = os.path.getsize(dst)
            art.append({'n': int(n), 'title': title.replace("\\'", "'"), 'passage': passage, 'book': b['id'],
                        'chapter': int(m.group(2)), 'from': int(m.group(3)),
                        'to': int(m.group(4) or m.group(3)), 'image': f'art/{size}/{key}.webp'})
        if len(art) != 100:
            raise SystemExit(f'expected 100 engravings, found {len(art)}')
        sizes['art.json'] = write(out, 'art.json', art)

        # Verses the main text skips (lib/data/omitted_verses.dart), with
        # Murdock's English of the Peshitta for where the King James is held back.
        dart = open(os.path.join(ROOT, 'lib', 'data', 'omitted_verses.dart'), encoding='utf-8').read()
        omitted = {}
        for code, body in re.findall(r"'([0-9A-Z]+)': \{(.*?)\n  \}", dart, re.S):
            b = by_code[code]
            for chapter, nums in re.findall(r'(\d+): \[([^\]]*)\]', body):
                for v in (int(x) for x in nums.split(',') if x.strip()):
                    row = db.execute('SELECT english FROM p.verse WHERE book = ? AND chapter = ? AND verse = ?',
                                     (b['id'], int(chapter), v)).fetchone()
                    omitted.setdefault(str(b['id']), {}).setdefault(chapter, {})[str(v)] = (row[0] if row else None) or None
        sizes['omitted.json'] = write(out, 'omitted.json', omitted)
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
