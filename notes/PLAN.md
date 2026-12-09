# Gecko Bible: 20-phase plan

English study Bible first. Original languages are optional subtext. Flutter, offline-first, Android first, built by GitHub Actions.

**Status key:** `OK` license seen on a source page or listing. `CHECK` believed usable, confirm before import. `HOLD` do not ship until resolved.

## Rules for every phase
- A phase is done only when the GitHub build passes and its "Done when" line is true.
- No text or data is imported without a row in the source registry, a saved license copy, a pinned version and a checksum.
- Non-commercial (NC) and GPL data stay out unless the app's own license and price are decided to allow them.

## Source registry

### Scripture text
| ID | Source | Use | License | Status | Phase |
|---|---|---|---|---|---|
| S1 | [Berean Standard Bible](https://ebible.org/engbsb/copyright.htm) | Main English OT/NT | Public domain | OK | 3 |
| S2 | [World English Bible with Deuterocanon](https://ebible.org/details.php?id=eng-webbe) | Apocrypha, alternate English | Public domain; name trademarked | OK | 3, 9 |
| S3 | [Open Scriptures Hebrew Bible](https://github.com/openscriptures/morphhb) | Hebrew and Aramaic, word data | Text public domain; data CC BY 4.0 | OK | 4 |
| S4 | [SBL Greek New Testament](https://github.com/LogosBible/SBLGNT) | Greek NT | CC BY 4.0 | OK | 5 |
| S5 | [Swete Septuagint](https://github.com/eliranwong/LXX-Swete-1930) | Greek OT and Apocrypha | Listings disagree (GPL 3.0 / CC BY-NC-SA) | HOLD | 9 |

### Removed and non-canonical books
| ID | Source | Use | License | Status | Phase |
|---|---|---|---|---|---|
| B1 | [1 Enoch, R. H. Charles](https://www.gutenberg.org/ebooks/77935) | 1 Enoch | Public domain (US) | OK | 10 |
| B2 | [Jubilees, R. H. Charles](https://www.betemunah.org/The%20Book%20of%20Jubilees.pdf) | Jubilees | Public domain (US) | OK | 10 |
| B3 | R. H. Charles, Apocrypha and Pseudepigrapha (1913) | 2 Baruch, Testaments of the Twelve and others | Public domain by age; pick a scan | CHECK | 10 |
| B4 | [Ante-Nicene Fathers vol. VIII](https://en.wikisource.org/wiki/Ante-Nicene_Fathers/Volume_VIII/Apocrypha_of_the_New_Testament) | New Testament apocrypha | Public domain by age | CHECK | 11 |
| B5 | [M. R. James, Apocryphal New Testament (1924)](https://archive.org/download/apocryphalnewtes00honerich/apocryphalnewtes00honerich.pdf) | Gospels, Acts, Apocalypses | Confirm per country | CHECK | 11 |
| B6 | [Lake, Apostolic Fathers](https://www.ccel.org/l/lake/fathers/fathers-title.htm) | Didache, Hermas, 1 Clement | Confirm text and site terms | CHECK | 11 |
| B7 | [Gospel of Thomas, public domain translation](https://www.academia.edu/15107954/The_Gospel_of_Thomas_A_Public_Domain_Translation) | Thomas (not in B4 or B5 in full) | Confirm dedication | CHECK | 11 |
| B8 | Meqabyan 1-3 | Ethiopian canon | No free English text confirmed | HOLD | 11 |
| B9 | Ge'ez text of Enoch and Jubilees | Subtext | No open digital text confirmed | HOLD | 18 |
| B10 | [Dead Sea Scrolls, ETCBC](https://github.com/ETCBC/dss) | Fragments | CC BY-NC 4.0 | HOLD | 18 |

Used for phase 11 (exact files in SOURCES.lock.md): CCEL Ante-Nicene Fathers VIII and IX, Lightfoot's Apostolic Fathers, gospels.net public-domain translations and Project Gutenberg 6516. These replace B4-B7.

### Study data
| ID | Source | Use | License | Status | Phase |
|---|---|---|---|---|---|
| D1 | [STEPBible data](https://github.com/STEPBible/STEPBible-Data) (TAHOT, TAGNT, TBESH, TBESG, TEHMC, TEGMC, TVTMS, TIPNR) | Lexicons, grammar codes, verse mapping, names | CC BY 4.0 | OK | 6, 7, 14 |
| D2 | [BDB Enhanced](https://github.com/unfoldingWord/Brown-Driver-Briggs-Enhanced) | Full Hebrew lexicon | CC BY 4.0 | OK | 7 |
| D3 | [Strong's dictionaries](https://github.com/openscriptures/strongs) | Word numbers | Public domain | OK | 7 |
| D4 | [OpenBible.info cross-references](https://www.openbible.info/labs/cross-references/) | Cross-references | CC BY | OK | 12 |
| D5 | [Matthew Henry (CrossWire module)](https://wiki.crosswire.org/EnduserFAQ) | Commentary | Work public domain; check the file's terms | CHECK | 13 |
| D6 | [Easton's Dictionary (1897)](https://en.wikisource.org/wiki/Easton's_Bible_Dictionary_(1897)) | Bible dictionary | Public domain | CHECK | 14 |
| D7 | [Bible Geocoding Data](https://github.com/openbibleinfo/Bible-Geocoding-Data) | Places and maps | CC BY 4.0; OSM parts ODbL; images vary | OK | 15 |
| D8 | [Berean Standard Bible audio](https://bereanbible.com/audio/) (Hays, Souer, Gilbert; files from openbible.com/audio) | Listening | Public domain (CC0), see berean.bible/terms.htm | OK | 17 |
| D10 | [Kokoro-82M](https://github.com/hexgrad/kokoro) | Computer voices | Apache-2.0 | OK | 17 |
| D11 | [torchaudio wav2vec 2.0 English weights](https://pytorch.org/audio/) | Letter timings | MIT | OK | 17 |
| D9 | Book introductions, timeline, reading plans | Original writing for this app | Ours | OK | 8, 15, 16 |

### Fonts (bundled, offline)
| ID | Font | Use | License | Status | Phase |
|---|---|---|---|---|---|
| F1 | [Noto Serif](https://fonts.google.com/noto) | English | OFL | CHECK | 2 |
| F2 | [Noto Serif Hebrew](https://fonts.google.com/noto/specimen/Noto+Serif+Hebrew) | Hebrew and Aramaic | OFL | CHECK | 4 |
| F3 | [Gentium](https://software.sil.org/gentium/) | Polytonic Greek | OFL | CHECK | 5 |
| F4 | [Noto Serif Ethiopic](https://fonts.google.com/noto/specimen/Noto+Serif+Ethiopic) | Ge'ez | OFL | CHECK | 18 |

## Package registry
Versions are the latest on pub.dev on 2026-12-04. Confirm each package's license and compatibility when adding it; `pubspec.lock` records what is actually used.

| Package | Version | Purpose | Phase |
|---|---|---|---|
| flutter_lints | 6.0.0 | Lint rules (installed) | 1 |
| flutter_riverpod | 3.5.0 | State | 2 |
| go_router | 18.1.5 | Navigation | 2 |
| shared_preferences | 2.5.6 | Settings | 2 |
| drift | 2.35.4 | Database | 3 |
| drift_flutter | 0.3.1 | Database setup | 3 |
| drift_dev | 2.35.3 | Code generation (dev) | 3 |
| build_runner | 2.17.1 | Code generation (dev) | 3 |
| path_provider | 2.1.6 | File locations | 3 |
| path | 1.9.1 | Paths | 3 |
| collection | 1.19.1 | List helpers | 4 |
| scrollable_positioned_list | 0.3.8 | Jump to verse | 6 |
| url_launcher | 6.3.3 | Credit links | 8 |
| share_plus | 13.3.1 | Share verses and notes | 16 |
| file_picker | 13.4.1 | Backup and restore | 16 |
| archive | 4.7.1 | Backup files | 16 |
| flutter_local_notifications | 23.0.4 | Reading reminders | 16 |
| timezone | 0.11.2 | Reminder times | 16 |
| intl | 0.20.3 | Dates and languages | 16 |
| flutter_map | 8.4.0 | Maps | 15 |
| photo_view | 0.15.0 | Zoom images | 15 |
| just_audio | 0.10.6 | Audio playback | 17 |
| audio_service | 0.18.19 | Background audio | 17 |
| http | 1.6.0 | Audio and content downloads | 17 |
| crypto | 3.0.8 | Verify downloads | 17 |
| supabase_flutter | 2.18.3 | Optional sync | 18 |
| mocktail | 1.0.5 | Test doubles (dev) | 3 |
| integration_test | Flutter SDK | End-to-end tests (dev) | 19 |
| flutter_launcher_icons | 0.14.4 | App icon (dev) | 20 |
| flutter_native_splash | 2.4.8 | Splash screen (dev) | 20 |
| package_info_plus | 10.2.2 | Version on About screen | 20 |

**Content pipeline:** Python 3.11+ standard library only (`sqlite3`, `xml.etree`, `csv`, `json`, `hashlib`, `urllib`).
**GitHub Actions:** checkout, setup-java, setup-python, subosito/flutter-action, upload-artifact. Flutter pinned to 3.50.1, Java 21.

## Phases

### 1. Foundation
- Work: starter app, build workflow, lock file (done). Actions updated and cleanup merged. Open: choose the app's code license.
- Needs: flutter_lints, GitHub Actions.
- Done when: `main` builds with no deprecation warnings and an APK installs on a phone.

### 2. App shell and design
- Work: navigation, light/dark/sepia themes, font size, saved settings, split `main.dart` into feature folders.
- Needs: flutter_riverpod, go_router, shared_preferences, F1.
- Done when: theme and size survive a restart.

### 3. Content database and English text
- Work: source manifest (URL, version, license, checksum), importer, schema (book, chapter, verse, text edition, token), ship BSB.
- Needs: S1, S2; drift, drift_flutter, drift_dev, build_runner, path_provider, path, mocktail.
- Done when: all 66 books load offline and verse counts match the source.

### 4. Hebrew and Aramaic subtext
- Work: import OSHB, tag each verse's language, store text direction as data, on/off switch saved.
- Needs: S3, F2; collection.
- Done when: Genesis, Daniel 2-7 and Ezra 4-7 display correctly with vowel and chant marks.

### 5. Greek New Testament subtext
- Work: import SBLGNT, left-to-right rendering, handle verses absent from one edition.
- Needs: S4, F3.
- Done when: John and Romans line up with the English.

### 6. Versification and navigation
- Work: map differing verse numbers, book/chapter/verse picker, jump to verse, previous/next.
- Needs: D1 (TVTMS); scrollable_positioned_list.
- Done when: Psalms, Joel and Malachi align in both languages.

### 7. Word study
- Work: tap a word for root, grammar, gloss and every occurrence.
- Needs: D1 (TAHOT, TAGNT, TBESH, TBESG, TEHMC, TEGMC), D2, D3.
- Done when: any Hebrew or Greek word opens an entry.

### 8. Library, introductions and credits
- Work: filters by tradition (Jewish, Protestant, Catholic, Orthodox, Ethiopian, non-canonical); per book: date, language, manuscripts, who accepts it and why; credits screen.
- Needs: D9; url_launcher.
- Done when: every shipped book has an introduction with cited sources and every source is credited.

### 9. Deuterocanon and Apocrypha
- Work: import WEB Deuterocanon, including Esther and Daniel additions. Greek subtext only if S5 is cleared.
- Needs: S2, S5.
- Done when: Catholic and Orthodox filters list the right books.

### 10. Old Testament pseudepigrapha
- Work: import and proofread Enoch, Jubilees and selected Charles texts.
- Needs: B1, B2, B3.
- Done when: chapter counts match the printed editions (1 Enoch has 108).

### 11. New Testament apocrypha and early writings
- Work: choose the exact book list with the owner; import; mark fragmentary texts and gaps.
- Needs: B4, B5, B6, B7, B8.
- Done when: each book shows its translator, date and completeness.

### 12. Cross-references
- Work: import, rank by votes, preview on tap.
- Needs: D4.
- Done when: a verse shows ranked links that open in one tap.

### 13. Commentary
- Work: import Matthew Henry by passage, bottom-sheet reader.
- Needs: D5.
- Done when: commentary opens from any covered passage.

### 14. Dictionary, people and topics
- Work: Bible dictionary, proper names, links from verses.
- Needs: D6, D1 (TIPNR).
- Done when: names and places in a verse open entries.

### 15. Maps and timeline
- Work: places per chapter, offline base map with licensed artwork, original timeline.
- Needs: D7, D9; flutter_map, photo_view.
- Done when: maps work offline and each image shows its credit.

### 16. Personal study tools
- Work: highlights, notes, bookmarks, full-text search (SQLite FTS5), reading plans, reminders, sharing, backup.
- Needs: D9; share_plus, file_picker, archive, flutter_local_notifications, timezone, intl.
- Done when: a backup restores on a fresh install.

### 17. Audio
- Work: download by chapter or book, verify, play in background, follow letter by letter. Built in 0.17.0 with Android's own player (android_kotlin/Playback.kt) instead of just_audio, audio_service and http.
- Needs: D8, D10, D11; crypto; tool/voices (run by the Voices workflow).
- Done when: audio plays with the screen off. Left: make the voices and try it on a phone.

### 18. Extras: sync, Ge'ez, scrolls
- Work: optional account sync; add Ge'ez or scroll fragments only if licensed.
- Needs: B9, B10, F4; supabase_flutter.
- Done when: the app still works fully with no account and no signal.

### 19. Quality, accessibility and performance
- Work: screen reader labels, large text, RTL checks, end-to-end tests, startup and search timing on a low-end phone, rerun code-health scan.
- Needs: integration_test.
- Done when: tests pass in CI and search returns in under one second.

### 20. Beta and release
- Work: icon, splash, About screen, signing keys in GitHub secrets, signed app bundle, privacy policy, store listing, beta testers. iPhone later needs a paid Apple Developer account.
- Needs: flutter_launcher_icons, flutter_native_splash, package_info_plus.
- Done when: a signed release is available to testers.

## After the 20 phases

### 0.19: new look, story books, art, offline downloads, footnotes, poetry layout, topics
- Done: the Gallery look and five tabs, story books (`lib/stories/`, `tool/build_pictures.py`), art beside the scripture (`lib/art/`), the Offline downloads page (`lib/offline/`), Maps, a Doré engraving widget look. The publish run makes the `pictures-1` release the first time. 0.19.0 is published and on the website and README.
- Done in 0.19.1: footnotes and poetry layout (`tool/build_layout.py`, `lib/data/layout.dart`, `lib/reader/verse_tile.dart`).
- Done in 0.19.2: topics (Nave), M'Cheyne plan, Daily Light.
- The website (features and What's new pages) already lists poetry in lines and footnotes, tagged Next update until the version is published.
- Story books: unfoldingWord Open Bible Stories (50 stories, 598 pictures). Text CC BY-SA 4.0, shown unmodified so the trademarked title stays; pictures (c) Sweet Publishing, CC BY-SA 3.0, resized for phones. Pictures come as a pack downloaded on request.
- Art: 100 engravings by Gustave Dore (public domain, Project Gutenberg 8710), shown in Bible study beside the passages they picture.
- Footnotes and poetry layout for the 66 books from the BSB source files, stored apart from the verse text so voice timings and search stay right.
- Done: Topics (Nave) and reading guides ship in the app (0.19.2). The daily-office lectionary and the Book of Common Prayer are done in 0.23.0 (see below).

### 0.23: Greek for the Apocrypha, study notes, daily prayer
- Done in 0.23.0: the Septuagint's Greek under the English of the Apocrypha (not 2 Esdras); Tyndale Open Study Notes (verse notes, a book introduction for each of the 66 books, 423 articles on people and themes), credited as the licence asks; daily prayer (Morning, Noonday, Evening, Compline) with the psalms, readings and collect for every day, and the Psalter, canticles and collects of the Book of Common Prayer (1979).
- Done later, in 0.27.0: the Prayers and Thanksgivings, the catechism, the Pastoral Offices, Holy Baptism, the Eucharist with its propers, the special-day liturgies and the episcopal services, read from the print HTML in the `bcp-source` clone.
- Not done: Introductions for the Apocrypha and the other books (Tyndale has none). Readings for the daily office in a translation other than the app's own text.
- The website already lists these, tagged Next update until the version is published.

### 0.24: Greek words, word audio, listening in the original, Aramaic
- Done in 0.36.0: the app is renamed the Branded 4 Life Study Bible (same app id, so it updates in place), a tree of life icon, and a new Woodsy look (bark, birch and hot-iron orange with slab headings and wood grain) beside the others. Not done: the website, its screenshots and the README banner still use the lapis and gold colours; Woodsy is a choice, not the default.
- Done in 0.35.0: a reading focus switch, an atlas in motion (places appearing in the order they are first named), a fourth home screen widget for a verse being learned, and search by meaning over people, places and dictionary entries. Not done: meaning search over article titles.
- Done in 0.34.0: a calendar of church and Jewish feasts with readings, 30 stories told more than once (in the Bible, in other books and by Josephus) opened side by side, browsing every parable, miracle, prayer and promise by kind, a reading list in the order written, learned words marked under a verse, translation differences highlighted, a reflection prompt, an easier typeface and line spacing, books found by meaning, ten ready-made studies on the website and a booklet PDF. Done afterwards in 0.35.0: the map slider, a memory-verse widget, a reading focus mode and meaning search over names and the dictionary.
- Done in 0.33.0: sharing a study (text, file, PDF or a one-line code) and opening one, search by meaning, five public-domain Bibles in other languages beside the main text, the shared verse picture in the verse widget's look, and two panes on wide screens. Not done: the app's own screens in other languages (needs native review of every string), more languages (Russian, Latin, Arabic, Chinese and Korean wait on numbering and layout), recorded audio, and the books held for rights (Meqabyan, Vermes and Martínez, scroll images, Swete).
- Done in 0.32.0: Josephus in Whiston's English (the Antiquities, the Jewish War, Against Apion and the Life) as 32 books, with Whiston's notes and their Bible links, 232 books in all.
- Done in 0.28.0: the twelve Testaments of the Twelve Patriarchs (Charles), 3 Enoch (Odeberg) and Gregory of Tours's Acts of Andrew (James), 200 books in all. The website and its meta tags follow the published version by themselves (see HANDOFF, 0.29.0); when it is published, change 181 to 200 in the README and the store listing.
- Done in 0.27.0: the rest of the prayer book (see 0.23 above).
- Done in 0.26.0: the Syriac New Testament (Peshitta) with Murdock's English, from the Aramaic page.
- Done in 0.25.0: five more books from scans and typed pages (Apocalypse of Abraham, 2 Baruch, Ascension of Isaiah, Acts of Peter, Pistis Sophia), 186 in all.
- Done in 0.24.0: Greek word guides like the Hebrew; a speaker on every Hebrew and Greek word (the phone's voice); "Read the Hebrew and Greek" in the player; Greek words for the Apocrypha; an Aramaic page in Study (Jesus' words, the Aramaic in the Old Testament, and links to living Aramaic).
- Not done: recorded audio. The options and their licences are in notes/AUDIO_SOURCES.md and wait for the owner's choice.
- The website already lists these, tagged Next update until the version is published.

### 0.20: immersive library
- Done in 0.20.0 (slice 1): the shelf room, covers for all 181 books drawn in code, tradition shading, read-progress lines, the cover view and the switch in the Library.
- Done in 0.21.0 (slice 2): opening the book to the page that lights, swiping pages, "read from here", "remove animations".
- Done in 0.22.0: the carousel of covers for a section. Greek for the Apocrypha was done in 0.23.0.
- A switch from the plain library, which stays the default for older phones and screen readers.
- Shelf room: every section on lit shelves, spine thickness by length, a ribbon for reading progress.
- Covers drawn in code for all 181 books: leather color by shelf, gold tooling, a symbol for each.
- Tap a book: it slides out, turns to its cover and opens.
- The page lights the original gold, letter by letter or word by word, then the English in a blue-white glow. Tap to skip; turn pages; "read from here" opens the reader.
- A carousel through one shelf's covers.
- Original text exists for the Old and New Testament. For the Apocrypha, Greek from the Brenton Septuagint (eBible grcbrent, public domain) is offered but not yet approved. Other books are English only.
- Drawn with Flutter itself: faces of each book are placed with a perspective transform, no 3D engine. Respect "remove animations"; keep pictures of covers cached.
- Prototype: `notes/mockups/immersive_library.dart.txt`.

## Owner decisions needed
- Decided: free for now.
- Open or closed source (before release).
- Exact list of extra books (before phase 10).
- Android only at launch, or iPhone too (before phase 20).
