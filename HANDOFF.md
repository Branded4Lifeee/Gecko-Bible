# Gecko Bible handoff

## What it is
Offline English study Bible (Flutter, Android first), free for now. Hebrew, Aramaic and Greek subtext can be switched off.

## Working now
- 39 Old Testament and 27 New Testament books (Berean Standard Bible)
- 15 Apocrypha sections (World English Bible), English only
- Hebrew/Aramaic and Greek subtext
- Book and chapter picker, previous/next, last position remembered
- Living page: tap a verse and Words, Links, People, Commentary and marks unfold under it
- Guide: verses for a typed or chosen feeling (nothing saved), urgent-help notice, two study paths
- Lapis and gold look (default; colors in lib/theme.dart), shader backdrop, frosted tab bar, Spectral and Noto Serif Hebrew fonts
- Compare: two passages together (menu, or the Enoch study path)
- App icon (owner-supplied art in tool/icon/source.png) and opening screen; rebuild with tool/make_icons.py
- Four tabs: Read (swipe between chapters), Library (canon switch), Connect (animated cross-reference map), Guide
- Study view (from an unfolded verse): text, original, book date and canon, words, links, people and places, commentary and marks on one page
- Approximate writing date on every book (tool/book_dates.py, docs/DATES.md, needs review) and a plain explanation of each section (lib/data/sections.dart)
- Commentary shown in parts (book introduction, chapter outline, verse heading, short paragraphs, tappable references): lib/study/commentary.dart splits the stored text at display time, wording unchanged
- Plain-English grammar for tagged words (lib/study/grammar.dart; unknown codes are left out, Aramaic verb stems not named); Study view steps between verses
- Search ranks phrase and whole-word matches, matches word starts, filters by part and accepts "quoted phrases"; the feelings finder ranks matches and understands "not ..."
- Links from editors' footnotes (tool/editor_refs.py); Bible verses show which writings point to them
- About page (maker, source link), timeline of books, side-by-side parallels, offline maps of places (Natural Earth, TIPNR) and read aloud (phone's voice)
- Extra books: translators' footnotes (about 2,000), 650 editor links, names matched by spelling, English dictionary lookup
- Jamieson-Fausset-Brown commentary and Smith's dictionary (assets/study.db.gz, tool/build_study.py)
- Word entries with every verse that uses the word
- 1 Enoch and Jubilees (English)
- 98 more ancient writings (English), 181 books in all: see docs/BOOKS.md
- Introduction for every book and a filter by tradition (Jewish, Protestant, Catholic, Orthodox, Ethiopian, outside these)
- Highlights, bookmarks and notes (tap a verse), with a list of them all
- Word search across all books (English)
- Searchable Bible dictionary
- People and places for each verse (People), with every verse that mentions them
- Type a reference (John 3:16) in search to jump there
- Nine reading plans balanced by length, with minutes per day, progress and "Up next"
- Copy a verse; back up and restore marks through the clipboard
- System, light, sepia and dark themes; text size
- Sources and credits screen

## Phase status (see docs/PLAN.md)
| Phase | State | Left to do |
|---|---|---|
| 1 Foundation | Mostly done | Install check on a real phone; code license undecided |
| 2 App shell | Mostly done | Choose Greek font |
| 3 English database | Mostly done | Footnotes and poetry layout are dropped |
| 4 Hebrew/Aramaic | Mostly done | Check marks on a phone |
| 5 Greek | Mostly done | Bundle Greek font; 3 unplaced verses |
| 6 Navigation | Mostly done | Review verse alignment |
| 7 Word study | Mostly done | Show grammar codes in plain English; full BDB |
| 8 Library and credits | Mostly done | Longer introductions; check canon lists |
| 9 Apocrypha | Mostly done | Greek subtext on hold (license) |
| 10 Pseudepigrapha | Started | Enoch, Jubilees, Testament of Abraham; others listed in docs/BOOKS.md |
| 11 Christian writings | Mostly done | Gaps in docs/BOOKS.md; proofread |
| 12 Cross-references | Done | |
| 13 Commentary | Mostly done | Concise edition only |
| 14 Dictionary | Started | No topics; places not mapped |
| 16 Personal study | Mostly done | Reminders, system share sheet, backup to a file, full-text index |
| 15, 17-20 | Not started | |

## Layout
| Path | Contents |
|---|---|
| lib/main.dart, lib/app.dart | Startup and themes |
| lib/data/bible_repository.dart | All database access and models |
| lib/data/user_data.dart | Highlights, bookmarks and notes (user.db, never replaced by updates) |
| lib/data/merge_writings.dart | Merges the two bundled databases on first run |
| lib/search_screen.dart, lib/marks_screen.dart | Search and saved marks |
| tool/build_writings.py, writings.py, import_writings.py, book_info.py, book_dates.py, editor_refs.py | Build assets/writings.db.gz |
| docs/BOOKS.md | Books included and missing |
| lib/reader/ | Reader, verse, picker and display sheet |
| lib/study/ | Living panel, word, name and dictionary screens |
| lib/shell.dart, lib/ui/, shaders/ | Tabs, glass bar, light shader |
| lib/connect/, lib/library/ | Connection map and library |
| lib/guide/ | Guide screen; feelings, verses and study paths in guide_content.dart |
| lib/data/study_repository.dart | Word, commentary and dictionary access |
| tool/import_study.py | Study data and extra book importers |
| lib/settings.dart | Saved preferences and reading-plan progress |
| lib/plans_screen.dart, lib/data/reading_plan.dart | Reading plans |
| tool/import_names.py | People and places |
| lib/about_screen.dart | License credits (keep up to date) |
| tool/build_db.py | Builds assets/bible.db.gz |
| docs/PLAN.md | 20-phase plan and source registry |
| docs/SOURCES.lock.md | Exact source versions |
| test/ | 48 tests against the real database |

## Commands
Flutter 3.50.1.

    flutter pub get
    flutter analyze --no-fatal-infos
    flutter test
    python3 tool/build_db.py <sources-dir>
    python3 tool/build_writings.py <sources-dir>

After rebuilding either database, raise `BibleRepository.contentVersion`.

Android builds run in GitHub Actions as release APKs; set up the permanent key with docs/SIGNING.md. The `android/` folder is generated there and not committed. Download `gecko-bible-apk` from a Build run.

## Where this differs from the plan
- Uses `sqlite3` directly, not Drift.
- Uses Flutter's own state and navigation, not Riverpod or go_router.
- Commentary is Matthew Henry's Concise edition.
- Verse mapping comes from OSHB `VerseMap.xml`, not STEPBible TVTMS.
- The built databases are committed, so builds need no source downloads.
- New books go in `writings.db.gz` (under 1 MB), so the 28 MB `bible.db.gz` no longer needs to change for them. Rebuild the large one only when its own data changes.

## Known issues
- Names in the extra books are matched by spelling and can be wrong; the app says so. Footnotes were not proofread, some are only page references, and footnotes of the Apostolic Fathers, Enoch, Jubilees and Pick's Acts of John are not included. The extra books still have no original-language words.
- Read aloud, the map and the GitHub link have not been tried on a phone. The parallels list was chosen for the app; only the opening verses are checked to exist.
- Shader, blur and motion have not been tried on a phone; check speed and battery.
- Outside the Testaments only books taken from the Ante-Nicene Fathers have links; Apostolic Fathers (Lightfoot text), Enoch, Jubilees, Apocrypha and others have none. Footnotes are only used when they open with a reference; Psalm numbering was not checked entry by entry. Book dates are unverified estimates; people, places and events have no dates. Section explanations were written for this app and need review.
- The verse choices for each feeling and the study-path wording were written for this app and need the owner's review. The urgent-help number (988) is US-specific, and the detection of danger words is simple and can miss things.
- Design mock-ups (Gecko Bible Redesign) include Explorer and Command center ideas that are not built. English words cannot be tapped (no alignment data).
- Greek verses with no English verse number are not shown: Romans 16:24, 3 John 1:15, Revelation 12:18.
- Some Apocrypha verse numbers have no text (for example Sirach 1:5).
- Where Hebrew counts a psalm title as a verse, the Hebrew title appears under English verse 1.
- Verse alignment has only been spot-checked.
- 1 Enoch: a few verse numbers are merged into neighbors (5:6-7, 39:6-7, 91:14); other chapters have not been proofread against print.
- Jubilees: chapter 1 shows an opening paragraph plus 28 numbered verses; check numbering against print.
- A few Hebrew or Greek words have no number or dictionary entry.
- Rebuilding the large database still adds about 28 MB to Git history.
- In the new books, paragraph numbers stand in for verse numbers where the source has none. Many are one long chapter with long paragraphs.
- 2 Enoch has not been compared with Morfill's 1896 edition. The Platt text of Psalms of Solomon names no translator.
- The sources in docs/EXPANSION_SOURCES.md marked † are unverified and are not used in the app.
- The new books were checked at their first and last lines and by automated checks, not proofread throughout. Section headings are detected by rule and some may be misplaced.
- Book introductions and canon lists are short summaries written for this app and need review. Canons differ within traditions (for example 2 Esdras and 4 Maccabees).
- Search shows the best 200 matches. Reading time assumes about 1,000 characters a minute.
- Reading plans were redivided in 0.9.0, so days ticked earlier may cover different chapters.
- Grammar descriptions and commentary splitting are rule-based and only spot-checked.
- Highlights and notes stay on the device and are lost if the app is uninstalled, which builds without the permanent key require for updates; copy a backup first. Reading-plan progress is not in the backup.
- People and places follow STEPBible's ESV-based verse numbers; only spot-checked. The summaries are STEPBible's.
- Flutter reports that `package:flutter/material.dart` is being retired in favor of `material_ui`; migrate before upgrading Flutter.
- Until the signing secrets are added (docs/SIGNING.md), each build has a temporary key: uninstall the old app first.

## Repository rules
- Commits are authored as `GhostKrampus` only.
- Do not add non-commercial or GPL data without a decision from the owner.

## Open decisions
- Open or closed source.
- Nag Hammadi texts: link out or seek permission. 4 Baruch: accept a non-commercial licence or leave out.
