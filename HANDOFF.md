# Gecko Bible handoff

## What it is
Offline English study Bible (Flutter, Android first), free for now. Hebrew, Aramaic and Greek subtext can be switched off.

## Working now
- 39 Old Testament and 27 New Testament books (Berean Standard Bible)
- 15 Apocrypha sections (World English Bible), English only
- Hebrew/Aramaic and Greek subtext
- Book and chapter picker, previous/next, last position remembered
- Tap a verse for cross-references, Hebrew/Greek words and commentary
- Word entries with every verse that uses the word
- 1 Enoch and Jubilees (English)
- Searchable Bible dictionary
- System, light, sepia and dark themes; text size
- Sources and credits screen

## Phase status (see docs/PLAN.md)
| Phase | State | Left to do |
|---|---|---|
| 1 Foundation | Mostly done | Install check on a real phone; code license undecided |
| 2 App shell | Mostly done | Bundle Noto Serif |
| 3 English database | Mostly done | Footnotes and poetry layout are dropped |
| 4 Hebrew/Aramaic | Mostly done | Bundle Hebrew font; check marks on a phone |
| 5 Greek | Mostly done | Bundle Greek font; 3 unplaced verses |
| 6 Navigation | Mostly done | Jump to a typed reference; review verse alignment |
| 7 Word study | Mostly done | Show grammar codes in plain English; full BDB |
| 8 Library and credits | Started | Credits only; no introductions or tradition filters |
| 9 Apocrypha | Mostly done | Greek subtext on hold (license) |
| 10 Pseudepigrapha | Started | Enoch and Jubilees only; proofread |
| 12 Cross-references | Done | |
| 13 Commentary | Mostly done | Concise edition only |
| 14 Dictionary | Started | No people index or links from verses |
| 11, 15-20 | Not started | |

## Layout
| Path | Contents |
|---|---|
| lib/main.dart, lib/app.dart | Startup and themes |
| lib/data/bible_repository.dart | All database access and models |
| lib/reader/ | Reader, verse, picker and display sheet |
| lib/study/ | Verse study sheet, word and dictionary screens |
| lib/data/study_repository.dart | Word, commentary and dictionary access |
| tool/import_study.py | Study data and extra book importers |
| lib/settings.dart | Saved preferences |
| lib/about_screen.dart | License credits (keep up to date) |
| tool/build_db.py | Builds assets/bible.db.gz |
| docs/PLAN.md | 20-phase plan and source registry |
| docs/SOURCES.lock.md | Exact source versions |
| test/ | 10 tests against the real database |

## Commands
Flutter 3.50.1.

    flutter pub get
    flutter analyze --no-fatal-infos
    flutter test
    python3 tool/build_db.py <sources-dir>

After rebuilding the database, raise `BibleRepository.contentVersion`.

Android builds run in GitHub Actions. The `android/` folder is generated there and not committed. Download `gecko-bible-apk` from a Build run.

## Where this differs from the plan
- Uses `sqlite3` directly, not Drift.
- Uses Flutter's own state and navigation, not Riverpod or go_router.
- Commentary is Matthew Henry's Concise edition.
- Verse mapping comes from OSHB `VerseMap.xml`, not STEPBible TVTMS.
- The built database is committed, so builds need no source downloads.

## Known issues
- Greek verses with no English verse number are not shown: Romans 16:24, 3 John 1:15, Revelation 12:18.
- Some Apocrypha verse numbers have no text (for example Sirach 1:5).
- Where Hebrew counts a psalm title as a verse, the Hebrew title appears under English verse 1.
- Verse alignment has only been spot-checked.
- 1 Enoch: a few verse numbers are merged into neighbors (5:6-7, 39:6-7, 91:14); other chapters have not been proofread against print.
- Jubilees: chapter 1 shows an opening paragraph plus 28 numbered verses; check numbering against print.
- A few Hebrew or Greek words have no number or dictionary entry.
- The database is about 28 MB compressed. Each rebuild adds that much to Git history, and old unpacked copies are not deleted from the device.
- Flutter reports that `package:flutter/material.dart` is being retired in favor of `material_ui`; migrate before upgrading Flutter.
- Debug builds are signed with a temporary key: uninstall the old app before installing a new one. Fix in phase 20.

## Repository rules
- Commits are authored as `GhostKrampus`, with no assistant or tool attribution.
- Do not add non-commercial or GPL data without a decision from the owner.

## Open decisions
- Open or closed source.
- Exact list of extra books (needed for phases 10 and 11).
