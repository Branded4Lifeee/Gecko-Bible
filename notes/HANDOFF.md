# Branded 4 Life Study Bible handoff (the app was called Gecko Bible until 0.36.0)

> 2026-12-10: the old GitHub Pages site (docs/) and its tools are archived in archive/ (see archive/README.md). The website is now branded4life.net, built from web/. Notes below about docs/ and the site tools describe the archive.

Versions 0.34.0 to 0.37.0, not yet published. 0.33.0 was published on 2026-12-09 at 01:18 UTC (v0.33.0; before it v0.29.0, v0.28.0, v0.23.0 and v0.19.0). One Publish run on the newest push builds and publishes 0.37.0 (and so everything in 0.34.0 to 0.36.0). After publishing 0.36.0 or later also change the README's two download links from `gecko-bible.apk` to `branded-4-life.apk`; the website switches by itself (build_site_pages.py `{{apk}}`) once the published version is 0.36.0 or later. After the owner publishes, run `git fetch --tags`, `python3 tool/build_site_pages.py` and `python3 tool/check_site.py`, drop the last "Next update" tags and the README's "In the next update" section (move its bullets into "Recently added") and push.

## What it is
Offline English study Bible (Flutter, Android first), free for now. Hebrew, Aramaic and Greek subtext can be switched off.

## New in 0.37.0 (plans)
- lib/data/reading_plan.dart: `ReadingPlan.all` is now built from `_catalogue` (key, title, runs of book ids, days, under a group heading) and `_listed` (days set out by hand: "book.chapter,chapter ..." with " / " between days), plus M'Cheyne and the side-by-side year. 57 plans; the keys of the first ten never change (progress is saved under them). `group` heads each section of the plans page; the reader's own plans are under "Your plans". Book ids: Old Testament 1-39, Apocrypha 40-54 (47 is 1 Maccabees), New Testament 55-81 (57 Luke, 59 Acts), 82 1 Enoch, 83 Jubilees. To add a plan add a line to `_catalogue` or `_listed`; test/plans_share_test.dart checks every plan's chapters exist and no day is empty.
- `luke` is "The Birth, Death and Resurrection of Jesus": Luke one chapter a day, 24 days (the owner's request; "1 boom a day" was read as one chapter a day).
- Sharing a plan: `StudyKind.plan` in lib/data/study_share.dart (same `geckoStudy` file and `gecko-study:` code). The file holds the chapters in order, `plan: {days, key?}`; a ready-made plan carries its key so the receiving app just follows its own copy (`addPlan`); otherwise it becomes one of the reader's own plans, and a second copy of the same plan is not added. Plans have no PDF or booklet. `showOpenStudy` now needs `settings`; it is reached from Plans, the lists page and the notes page.
- Plan screen: "Share plan" in the menu, and an "About <book>" button on each day that opens the book guide. No per-day notes were written; that remains open (the study paths hold the hand-written notes, questions and things to look into).

## New in 0.36.0 (the rebrand)
- Name: "Branded 4 Life Study Bible" in the app (title, About, tour, share text, PDF footer and cover credit), "Branded 4 Life" where room is short (launcher label set in .github/workflows/build.yml, widgets, shared picture, tour, notification text). Kept on purpose so nothing breaks: the Android application id `io.github.ghostkrampus.gecko_bible` (so it updates over Gecko Bible and keeps the data), the repository and website address (GhostKrampus/Gecko-Bible), the study share code format (`geckoStudy`), the backup file format, the `gecko/widgets` channel, `GeckoBibleApp`, `GeckoWidget`, the GeckoMarks font and all Dart/Kotlin package names. Old backups restore (only the file name of new backups changed).
- Release file: the APK is now `branded-4-life.apk` (workflow, tool/release_info.py's update.json and notes, the in-app downloaded copy `branded-4-life-<build>.apk`). Phones on 0.33 to 0.35 read update.json for the address, so they still update. The website's download link uses `{{apk}}` in tool/site and tool/build_site_pages.py: the old file name until 0.36.0 is the published version, then the new one. The README is not generated, so its two links change by hand after publishing.
- Woodsy: `Appearance.woodsy` (lib/settings.dart), `Woodsy` colours and `appTheme(..., woodsy: true)` in lib/theme.dart (always dark; Zilla Slab headings through `headingFont(context)`; squarer chips, cards, dialogs and sheets), `WoodGrain` in lib/ui/wood_grain.dart (a painted overlay over every page, only in Woodsy), `PictureTheme.woodsy` and `PicturePalette.woodsy`, and `WOODSY` in tool/make_widgets.py (a fifth widget theme, 84 layouts). The default appearance is still Dark, so nobody's look or widget changed on updating; Woodsy is chosen in the reading display sheet. To make it the default change `Appearance.dark` to `Appearance.woodsy` in `Settings.appearance`.
- Icon: tool/brand.py draws the tree of life (a ring, a crown above, roots below) as a hot-iron glow on wood; tool/make_icons.py writes the launcher icons, the splash colour (`brand_deep`), and assets/brand/mark.webp (shown on the About screen); tool/make_site_art.py makes the website icons from it. tool/icon/mark.png and preview.png are the full-size mark and a preview. The widgets' Icon artwork look (gold cross) was not touched.
- Not changed, on purpose: the website's own colours, the website cover and screenshots, and the README banner colours are still the lapis and gold ones; only names, icons and wording changed there. The history in CHANGELOG, notes and the "What's new" page still says Gecko Bible.

## New in 0.35.0
- Reading focus: `Settings.focusReading` (lib/settings.dart), a switch at the top of lib/reader/display_sheet.dart. In lib/reader/reader_screen.dart `_focus` hides the original line, the other translation, art blocks, footnote marks, the notes about skipped verses, the map and its button, without changing the saved settings (they come back when it is off). Tests: widget_test (reading focus shows only the words), chapter_map_test.
- Atlas in motion: lib/study/atlas_screen.dart (`AtlasScreen`, opened by a button at the top of lib/study/maps_screen.dart). `BibleRepository.placeDebuts()` gives every place with a position and the first Bible verse naming it (mention.book <= 83, ordered by book, chapter, verse). The map is a fixed view (latitude 8 to 46, longitude 10 to 52, so Spain and Tarshish fall outside and are left out) drawn from assets/map.json.gz like the other maps; a slider and a play button (75 ms steps, about 15 seconds for the lot) show how many places have appeared and open the newest one. Tests: test/atlas_test.dart.
- Verse to learn widget: `WidgetKind.memory` (id 'memory', lib/home_widgets/widget_look.dart), `memoryCards()` in lib/home_widgets/home_widgets.dart (up to 12 verses being learned, soonest due first, each like a verse card plus `due`, a day number), `HomeWidgets(repository, settings, userData:)` and the shell listens to `userData` so a new verse reaches the widget. `WidgetOpen.memory` opens MemoryScreen. Kotlin: `MemoryWidget`, `Kind.MEMORY`, `drawMemory` and `anotherMemory` (action ANOTHER_MEMORY, request code 23) in android_kotlin/Widgets.kt; it draws with `drawVerse` (new `caption` argument, "N due today" or "learning"). The layouts are the verse layouts (tool/make_widgets.py `SHAPE`), so the four looks and the four themes come free; `python3 tool/make_widgets.py` writes android_res and WidgetLayouts.kt (68 layouts). The picture of each look in assets/widget_looks/memory_*.webp is a copy of the verse widget's (tool/render_widget_looks.py does not list memory). The build workflow now expects four appwidget providers in the manifest. Kotlin is only compiled by the build, so this part has not been run on a phone.
- Names and entries by meaning: `MeaningIndex.embedAllInSteps` (lib/data/meaning.dart) works out phrases in steps of 300 and lets the screen draw between them; lib/search_screen.dart embeds every person and place (`BibleRepository.allNames()`, name and summary) and every Easton and Smith entry (term and the first 260 letters) the first time a search is made (about 12,850 phrases, about a second in the test run), then lists up to four under "Names and entries close in meaning" unless already shown. Not done: article titles (they are only titles in the app).
- Not done, by decision: nothing from the list planned for 0.34.0 is left except the article titles above.

## New in 0.34.0
- Calendar: lib/data/calendar.dart holds `feasts` (11 church, 7 Jewish, each with plain text and readings), `feastsOfYear(year)` and `upcomingFeasts(from, count, kinds)`. Church dates come from lib/prayer/church_year.dart (`easterDays`, `adventDays`); Jewish dates from the fixed Hebrew calendar (Dershowitz and Reingold: `_newYear`, month lengths from the year's length; Rosh Hashanah, Yom Kippur, Sukkot and Hanukkah belong to Hebrew year G+3761, Purim, Passover and Shavuot to G+3760). The date is the day the feast begins at sundown the evening before. test/calendar_kinds_test.dart checks 2024 to 2027 against known dates. Screen: lib/study/calendar_screen.dart (Study band "Feasts and seasons" and a Today row within 14 days).
- References: lib/data/refs.dart `resolveRef` reads "Psalms 23", "Luke 2:1-20" (range start used) and book codes ("AJ12 7" is Antiquities 12, chapter 7; "1EN 6"; "JUB 5"); `spoken` writes them for people. Used by the calendar, Told again and Browse by kind.
- Told again: lib/data/retold.dart (30 entries in three groups) and lib/compare/retold_screen.dart; each opens CompareScreen, which gained `alternates` (label, passage) chips for accounts whose book names are too long. Josephus chapters were chosen by reading the chapter openings of the Whiston text in the app (for example AJ12 7 is the cleansing of the temple, BJ06 4 the burning of the temple, AJ18 3 the passage about Jesus). Every reference is checked to resolve in test/calendar_kinds_test.dart.
- Browse by kind: lib/data/kinds.dart (8 kinds) and lib/study/kinds_screen.dart; the test checks every verse exists.
- Order written: `TimelineScreen(userData:)` has a button that keeps the books shown, oldest first, as a list "In the order written" (with the canon name if filtered); doing it again adds nothing.
- Words you know: `LivingPanel._words` reads `SettingsScope.maybeOf(context).vocabCards`, marks words in box 4 or higher with a check and shows "You know N of M words here".
- Where translations differ: lib/data/word_diff.dart (`differences`, a word-level longest common run, ignoring case and punctuation) used in the verse study screen's "Other translations", with a FilterChip.
- Reflect: `_ReflectDialog` in lib/study/mark_bar.dart adds "Reflection, <date>" and the answered questions to the verse's note.
- Reading comfort: `ReadingFont` and `Settings.lineSpacing` (1, 1.15, 1.3) in lib/settings.dart; lib/reading_font.dart (`readingFamily`, `readingSpacing`, read through `SettingsScope`) is used by lib/reader/verse_tile.dart and the study screen's translations; chips are in lib/reader/display_sheet.dart. Atkinson Hyperlegible (OFL) is in assets/fonts and pubspec, credited in the About screen. Other screens that set 'Spectral' directly are unchanged.
- Books by meaning: `MeaningIndex.embedAll(texts)` and `rankDocs(query, docs, limit, least)` in lib/data/meaning.dart work out phrases for any text at run time with the same piece vectors (no new file); lib/search_screen.dart embeds each book's name and introduction on first use and shows "Books close in meaning" (least 0.45, four books, only when the scope is All).
- Ready-made studies: tool/studies.py lists ten studies, checks each place exists in the app's databases and makes the codes (gzip with mtime 0, base64url); tool/build_site_pages.py fills `{{studies}}` on tool/site/pages/studies.html, and docs/site/studies.js copies a code. test/study_tools_test.dart opens every code on docs/studies.html with `readStudy` and fails if any place is skipped.
- Booklet: `studyPdfBytes(booklet: true)` makes half-size pages (`bookletPage`: half of the sheet, so two print on one and fold) with a cover; "Send as a booklet" is in the share sheet.
- Not done, by decision: the map slider (the Bible's places drawn over time), a fourth home screen widget (a memory verse), a reading focus mode, and meaning search over articles, names and dictionary entries (the articles have only titles in the app; books were done instead). The features are covered by tests but have not been tried on a phone.

## New in 0.33.0
- Share a study: lib/data/study_share.dart (format and reading), lib/study/share_study.dart (the share sheet and the open dialog), lib/study/study_pdf.dart (the PDF). A `Study` is a reading list or notes; an entry is book, chapter, verse (0 means the whole book or chapter) with an optional note and highlight. The file is one line of JSON `{"geckoStudy":1,"kind":"list|notes","title":..,"entries":[[code,chapter,verse,note?,highlight?]..]}` using the book's code, so ids can change between versions; the code is `gecko-study:` plus base64url of the gzipped file and is found even in the middle of a pasted message. Reading is strict about shape and limits (5000 entries, title 120 characters, note 20000) and counts places in books this version lacks as skipped. Adding keeps what the reader already has: a place already in a list is not added twice and an existing note is kept. Entry points: Lists (menu "Share" on a list, and "Open a study someone sent") and Notes and highlights (share icon: "Share my notes", "Share <folder>", open). No QR code: scanning needs a camera plugin and most studies are too big for one.
- Phone side: `Device.shareFile(name, mime)` (lib/device/device.dart, android_kotlin/DeviceChannel.kt `shareFile`) hands a file from cacheDir/share to the phone's share sheet through `ShareProvider` (android_kotlin/ShareProvider.kt now answers `getType` by file extension and gives a display name). The Kotlin is only compiled by the build, so watch the push build.
- PDF: the `pdf` package (pubspec) with Spectral regular and semibold and Noto Serif Hebrew embedded from assets/fonts. A chapter in a list is printed in full, a verse with its note, a whole book by name; at most `mostVerses` (4000) verses. A4, or US letter where `pageFormatFor` says so (US, CA, MX, PH, CL, CO, VE). The embedded fonts have no Greek, so a verse printed in the PDF is English only; the original line is not printed. Tests: test/study_share_test.dart, test/study_pdf_test.dart.
- Find by meaning: lib/data/meaning.dart (`MeaningIndex.find`) over assets/meaning.bin (10.7 MB, in pubspec assets), shown in lib/search_screen.dart as "Close in meaning". Model2Vec static embeddings (minishlab/potion-base-8M, MIT) with the WordPiece tokenizer rewritten in Dart; the verse vectors were made once by tool/build_meaning.py (`python3 tool/build_meaning.py <sources>` where <sources>/potion/ holds config.json, model.safetensors and tokenizer.json; needs numpy, safetensors and tokenizers) and are cut to 128 numbers, stored as signed bytes. A search is integer dot products over 52,628 verses, shown when the closeness is at least 0.45. Honest limits: good on everyday topics and feelings, weaker on abstract questions, and a phrase is only an average of its word pieces, so word order does not count. test/fixtures/meaning.json is a small file made by tool/make_meaning_fixture.py for fast tests (test/meaning_test.dart also runs the real file). If the download size matters, this is the file to make optional (an Offline downloads pack).
- Two panes: lib/reader/reader_screen.dart. At 900 logical pixels or more (`twoPanes`) a tapped verse's study panel opens in a side column (`_sideWidth` 420) beside the chapter, and the chapter is held to 720 (`_widest`). Below 900 nothing changes. Test: test/tablet_test.dart.
- Bibles in other languages: `Translation` (lib/data/bible_repository.dart) gained spanish, german, french, italian and vietnamese, so they are in the reading display sheet's "Another translation" and in the verse's other translations; `translationsVersion` is 2 (the phone unpacks translations.db again on update; the file is 11.3 MB, was 3.1). Editions: eBible spaRV1909, deu1912, fraLSG, ita1927, vie1934, all public domain (see SOURCES.lock.md). `python3 tool/build_translations.py <dir>` where <dir> holds every folder in `EDITIONS` (it needs the two English folders as well; they can be fetched again from ebible.org/Scriptures/<name>_usfm.zip). The English rows are unchanged. The other five are held to the main text's numbering by `aligned`: a Psalm numbered with its title as verse 1 or 2 is moved back, and a chapter that still lacks a verse the main text has, or runs past its end, is left out (12 Spanish chapters, 44 French, none for German, Italian and Vietnamese). The reader and the study panel show nothing for a left-out chapter. Looked at and not added: Russian Synodal and Latin Vulgate (Psalms numbered as the Septuagint, so most would be wrong), Arabic, Chinese and Korean (right-to-left and wide-script layout not yet looked at on a phone), Portuguese (eBible marks it a draft under review). Interface translation (the app's own screens) was judged not feasible without native review of every string. Tests: test/translations_test.dart.
- Share as a picture: lib/study/verse_picture.dart draws the shared verse in the look of the verse widget (`WidgetKind.verse`'s `Settings.widgetLook`: art, page, words, engraving) and the app's appearance (`PictureTheme.of`; System is light by day and dark by night, as the widgets are). The colours are in lib/study/picture_palette.dart and test/picture_test.dart fails if they drift from tool/make_widgets.py's DARK, LIGHT and SEPIA. The three pictures it uses are copies of the widget art (assets/widget_looks/piece_cross.webp, piece_engraving.webp and piece_initial.webp, written by tool/make_widget_art.py along with the widget ones). The picture is 1080 by 1350, portrait, not the widget's shape: the art and engraving sit at the top and fade out, the page look keeps its frame, corners and gold first letter, the words look puts the original large. `SettingsScope` (lib/settings_scope.dart, above the app's pages) lets the picture screen read the look and appearance; where nothing holds them it starts in the artwork look. The reader passes the verse's `original` and `language` through `MarkBar`. The look chips on the screen change only the picture, not the widget. Seen only in test renders with the real fonts, not on a phone.
- Not done: the store listing and the in-app tour do not mention any of this. Tablet layout has not been tried on a real tablet.

## New in 0.32.0
- Josephus, 32 books (ids 201 to 232, added to the end of the writings list so no saved place moves; new section "Josephus"). Codes: AJ00 (Antiquities preface) and AJ01 to AJ20; BJ00 (War preface) and BJ01 to BJ07; AP01 and AP02 (Against Apion); VITA (the Life). Names are "Antiquities, Book 18", "Jewish War, Book 7", "Against Apion, Book 2", "The Life of Josephus". Each book of Josephus is one app book; his chapters are chapters, his numbered sections are verses (labels are his numbers, so a gap such as 2.6.8 to 2.6.10 is in the source), and the chapter title is the heading on its first section. Against Apion and the Life are one chapter of sections.
- Source: Whiston's translation from Project Gutenberg 2846, 2848, 2849, 2850 (checksums in SOURCES.lock.md), read from `<sources>/josephus/` by tool/import_josephus.py (`antiquities(path, n)`, `wars(path, n)`, `apion(path, n)`, `life(path)`; n 0 is a preface). `python3 tool/build_writings.py <sources> <main-sources>` rebuilds assets/writings.db.gz (3.9 MB, was 2.2); the registry is the end of tool/writings.py; dates are in tool/book_dates.py; build_writings.py looks in import_josephus when the other parser modules have no parser of that name.
- Parser details: a chapter is real only when text follows its heading (the Antiquities repeat a table of contents at the start of some books); a chapter of one paragraph has no section number; chapter headings may be Roman (CHAPTER V.); a title can run on after a blank line; some sections are printed inside the paragraph before them and are split off. Chapter titles are re-cased (small words lowered).
- Footnotes: 862 of Whiston's notes are in the note table. In the Antiquities and the War the marker is a bare number after a word (stuck or spaced, sometimes [15] or an HTML anchor in the source); a number counts as a marker only when it is the next one, or up to three on, after the last (`_is_marker`), so real numbers stay. A marker repeated at the end of a section is dropped (Antiquities 1.3.4). Notes with no marker in the source: Jewish War 2 note 24 and Life note 27 are left out; Against Apion 2 note 11 sits with the marker before it; Against Apion 1 note 1 (on the title) is on section 1.
- Bible links: `bible_references()` in import_josephus.py reads "Matthew 24:21; Mark 13:19" style citations from the notes (full book names only), giving 567 links (all marked loose, since they are mentions in commentary). They show in both directions through `citedBy`. Links to Josephus himself ("Antiq. B. XIII. ch. 3.") are not made.
- Guides: tool/guides/josephus.txt (32 entries); the build checks every part and verse. Dates: Jewish War about AD 75 to 79, Antiquities 93 to 94, Against Apion and the Life 94 to 100, compared with Wikipedia's Josephus page, Britannica and World History Encyclopedia (rows added to notes/DATES.md).
- App: section note in lib/data/sections.dart, leather and a scroll emblem in lib/library/shelves/scene.dart, credit row in lib/about_screen.dart, `BibleRepository.contentVersion` 12. Website: docs/site/data.js made again (these books are tagged "Next update" until 0.32.0 is published), a Josephus colour group in docs/site/app.js and library.js. Counts in tests are now 232.
- Tests: test/josephus_test.dart (32 books and their ids and dates, his numbering and the quoted passages, no footnote numbers left in any verse, notes under their verses, Bible links both ways).
- Not done: the store listing still says 200 books (change it when 0.32.0 is published). The tour in the app does not mention the shelf. Josephus's own cross-references between his books ("Antiq. B. XIII. ch. 3. sect. 1") are plain text. Philo and the Targums were not added (no clean public-domain English source found yet).

## New in 0.31.0
- Every word: lib/study/word_heat.dart. `HeatLayout` lays the chapters of the 66 books (`Canon.protestant`) along a strip, 1.5 px between books; `at(x, width)` finds the chapter under a touch (a touch in a gap counts as the last chapter of the book before), `span` gives where a chapter is drawn, so the drawing and the touch agree (test/word_heat_test.dart checks every chapter at three widths). `WordHeat` paints it, one bar per chapter, brightness by the square root of the verses that use the word. `WordScreen` (lib/study/word_screen.dart) is now stateful: the strip and the chips for the six books that use the word most sit above the definition; a chip lists only that book's verses; touching the strip pops a `Passage` for the chapter. The counts come from `StudyRepository.occurrences`, so they are verses, not word counts.
- Your Bible at a glance: lib/mine/reading_map_screen.dart, a Mine row after Reading plans. One square per chapter, lit when `chaptersSeen` (chapters read in the reader plus ticked plan days) holds it; "The 66 books" or "Every book"; counts by book and by shelf (`book.section`). A square pops a `Passage`. Tests: test/reading_map_test.dart.
- Learn Hebrew and Greek: `python3 tool/build_vocab.py [--show]` writes assets/vocab.json.gz: 24 Greek and 22 Hebrew letters (name, sound, an example word found in the lexicon by its plain spelling and checked against the word table) and the 120 commonest nouns, verbs and adjectives of each language by use in the word table (morph codes pick the part of speech; `LEAVE_OUT` drops little words the lexicon counts as nouns, numerals and the Aramaic "that"; `GLOSS` replaces thin or confusing lexicon glosses, so read it if a gloss looks wrong). Dart: lib/data/vocab.dart (`Vocab.load/parse`), lib/data/flashcards.dart (`Flashcards`: Leitner boxes 1 to 5, waits of 1, 3, 7, 16 and 35 days, a miss goes to box 1 due tomorrow, learned from box 4; saved as one line "strong,box,due;..." in `Settings.vocabCards`; `merged` keeps the further-along entry), lib/study/learn_screen.dart (`LearnScreen`, `AlphabetScreen`, `PracticeScreen`: rounds of up to 12 words, up to 6 of them new, a missed word comes round once more). Study band `learn`, picture 46. The backup (lib/data/backup.dart) carries the schedule under `vocab` and merges it on restore. Tests: test/learn_test.dart. The sound guides of the letters are plain English approximations (not a particular scholarly pronunciation); the owner may want them read once.

## New in 0.30.0
- Book guides: all 200 books. The text is in tool/guides/*.txt (one entry per book: `who:`, `about:`, `parts:` as `token Label | ...`, `verses:` as `c:v | c:v-w`, `watch:`); `python3 tool/build_guides.py` checks every part and verse against the real text (parts in order, ranges inside real verse counts, all 200 books once, no forbidden words) and writes assets/guides.json.gz. Dart: lib/data/guides.dart (`BookGuides.load/parse/of`), lib/study/book_guide_screen.dart (`openGuide`, `BookGuideScreen`), lib/study/book_guides_screen.dart (the searchable list, Study band `guides`, picture 31). The Library's book details has a "Read the book guide" button. Tests: test/guides_test.dart. Dates are not reference-checked beyond what each book's own note says.
- The Old Testament in the New: `python3 tool/build_quotes.py` finds New Testament verses that quote the Old by comparing the English word runs of NT-to-OT cross-reference pairs (rarity of the shared run, formula phrases such as "it is written", content-word filters), adds the hand-kept echoes of books outside the Old Testament from tool/quotes_outside.txt, and writes assets/quotes.json.gz (274 quotations, 146 echoes, 19 + 1 outside). Dart: lib/data/quotes.dart, lib/study/quotes_screen.dart (`sharedWords` sets the shared words in bold; three views: by New Testament book, by Old Testament book, outside). Study band `quotes`, picture 57. Tests: test/quotes_test.dart. A quotation the finder missed is added to tool/quotes_outside.txt only if it is outside the 66 books; for the 66, tune the filters in build_quotes.py and rerun.
- Charts and family trees: the data is plain Python in tool/charts/ (trees.py for the lines; tables1.py and tables2.py for the charts); `python3 tool/build_charts.py` checks every place (and the end of every printed range such as "2 Kings 11:21–12:21") against the real text, warns when a person's name is not in the verse it points to, reads Luke's line straight out of Luke 3:23–38, and writes assets/charts.json.gz. A tree is flattened to rows with an indent: one child continues the line, several children branch. A table cell is text or a place; the Gospels side by side sets `chips` so each place shows as "Matthew 1:18". Dart: lib/data/charts.dart, lib/study/charts_screen.dart (`ChartsScreen`, `FamilyTreeScreen`, `ChartTableScreen`); Study band `charts`, picture 63. Tests: test/charts_test.dart. Dates are given as "about" and have not been checked against a reference work; the owner should read the kings, rulers and journeys charts once.
- Where the copies differ: lib/data/variants.dart (six longer passages and the intro texts) and lib/study/variants_screen.dart; the skipped verses are listed from lib/data/omitted_verses.dart with the text from `omittedText`. Study band `variants`, picture 15. Tests: test/variants_test.dart (every place and range end exists; the count of sixteen). The statements about which manuscripts have or lack each passage are the commonly reported ones and have not been checked against an apparatus; the owner should have them read once.
- Not done: the store listing and the tour in the app do not mention these pages.

## New in 0.29.0
- Every connection: all 216,365 cross-references drawn at once as arcs over a line from Genesis to Revelation. App: Study band `web` ("Every connection", after Connections; picture number 38) opens `WebScreen` (lib/connect/web_screen.dart); the data and the drawing are lib/connect/arc_data.dart (pure Dart: `ArcData.parse`, `drawArcs`, `ArcKind`), so a test or a tool can use them without Flutter. The screen unpacks the file in an isolate (`compute`), draws 1800 x 560 pixels in another and keeps both for the session. Touch a book: it is drawn again with that book's links bright and the rest at an eighth of their weight (`highlight`); the card lists the five books it is joined to most (`partners`) and "Open {book}" pops a `Passage` the same way Connections does.
- The file: `python3 tool/make_arcs.py` writes assets/arcs.bin.gz (app, listed in pubspec) and docs/site/arcs.bin.gz (website), the same bytes, 0.53 MB. Format in the docstring of that script. It is made from the `xref` table of assets/bible.db.gz (OpenBible.info, CC BY, votes of 3 or more); the app never fetches it. The 66 books only: the Apocrypha have no rows, so there is no Apocrypha line in the legend. A verse the main text skips takes the place of the nearest one; a link to a run of verses is drawn to the first verse. The 1 to 255 weight is the votes on a log scale.
- To see the picture as a PNG: `dart run tool/render_arcs.dart assets/arcs.bin.gz out.png [width] [height] [BOOKCODE]`. docs/site/img/arcs.webp (2000 x 660) is the still picture shown before the script draws it and in the README; remake it with `dart run tool/render_arcs.dart assets/arcs.bin.gz poster.png 2000 660`, then save as WebP, quality 70.
- Tests: test/arcs_test.dart (the file holds every row of the xref table, the website copy is identical, books and places in order, kinds add up, drawing fills the picture and a highlight changes it, and the screen draws, tells about a book and opens it).
- The website was rebuilt as a small multi-page site. Pages are written in tool/site/pages/*.html and wrapped by tool/site/layout.html; `python3 tool/build_site_pages.py` writes docs/*.html and docs/sitemap.xml. docs/404.html is by hand. Then run `python3 tool/check_site.py` (broken links, missing alt text, anything loaded from another site). Pages: index (front page), features (every tab, in depth), connections (the full picture), library (all 200 books, filter and search), updates (CHANGELOG.md, newest first), sources (the credits list, read from lib/about_screen.dart), privacy.
- One setting runs the "Next update" tags: the generator reads the newest `v` tag of the repository as the published version (or `--released 0.19.0`). `{{new:0.24.0}}` in a page becomes a gold "Next update" tag while that version is not published; `{{when:0.24.0}}...{{/when}}` and `{{if-next}}...{{/if-next}}` show text only while something is unpublished; `{{books}}` is the number of books the published app has (181 now; books carry the version that added them in docs/site/data.js, field 7, set in tool/make_site_data.py), `{{books_all}}` the newest (200). **After you publish: run `git fetch --tags`, then `python3 tool/build_site_pages.py`, check, commit and push.** (Done for v0.28.0: the site and README say 200 books and only Every connection is still tagged "Next update"; repeat once 0.29.0 is published and drop the README's "In the next update" section.) The tags vanish, the hero and meta text switch to 200 books, and "On its way to the download" disappears. Also change 181 to 200 by hand in README.md (the books table, the install text and the "In the next update" section) and notes/STORE_LISTING.md.
- docs/site/data.js is made by `python3 tool/make_site_data.py` (the voice-samples folder is now optional: without it the Psalm 23 timings already in data.js are kept). It no longer holds a sample of the arcs; the full file does that job.
- docs/site/arcs.js draws the same picture in the browser from docs/site/arcs.bin.gz: it unzips with DecompressionStream, or with a small inflate of its own where that is missing; it draws in a Web Worker (or on the page if workers are missing), 2600 pixels wide at most; checked pixel for pixel against the Dart drawing. Click a book, then a chapter; the three colors are switches; `connections.html#ISA` or `#ISA-53` opens a book or chapter. docs/site/common.js (top bar, menu, index) and library.js (the Library page) are the other scripts; app.js is the front page only.
- Wording kept: no "children" and no links to other sites on the pages (the download and issue links go to GitHub as before). The credits page shows other sites' names as text only.
- Not done: the README's other sections still describe 0.19.0 (they are right for the download); the store listing now says 200 (updated after v0.28.0 was published). The tour in the app does not mention the new page.

## New in 0.28.0
- Fourteen books added to the end of the writings list (ids 187 to 200, so no saved place moves): the twelve Testaments of the Twelve Patriarchs (TREU, TSIM, TLEV, TJUD, TISS, TZEB, TDAN, TNAP, TGAD, TASH, TJOS, TBEN; new section "Twelve Patriarchs"), 3 Enoch (ENOC3, section "Other writings") and Acts of Andrew, Gregory of Tours's summary with the quoted pieces and the Martyrdom (AANDJ, section "Acts"; the older ANF text "Acts and Martyrdom of Andrew", AANDR, stays). 200 books in all; the test files that count books now say 200.
- The owner supplied three files; nothing was fetched from other websites. Checksums and licence reasoning are in SOURCES.lock.md. Charles's Testaments (1908, reprinted 1917) are read from the scan's text layer, 3 Enoch from a typed copy of Odeberg (1928), and the Acts of Andrew by `pdftotext -bbox-layout` with word positions, because the margin labels naming the sources sit beside the text.
- Parsers in tool/import_scans.py: `testament_of(path, KEY)`, `enoch3(path)`, `acts_of_andrew(path)`. Fix tables in tool/scan_fixes.py; `FIXES["ANDREW"]` starts from tool/andrew_fixes.py (350 phrase fixes generated where two independent OCR readings of the page images agreed and the replacement is a word the app already uses; keep that file, scan_fixes imports it). `python3 tool/check_scans.py <sources>/scans ENOCH3|ANDREW|T_LEVI ...` lists the words the app's own text never uses.
- Printed marks kept on purpose: Charles's [ ] interpolations and ( ) supplied words (his corner marks for words missing in the Armenian are dropped, the words stay); Odeberg's brackets, alternative readings and the lists of names as typed; James's daggers around corrupt readings and his comments in square brackets. 3 Enoch chapters have Odeberg's own numbers. Chapters 15, 22 and 48 are printed in parts that each number their verses from 1; they keep the part headings (15a, 22b, 48c with Alternative reading 1 to 3) and the verses are numbered straight through (so 22 has verses 1 to 35). In the Acts of Andrew, chapter 1 holds Gregory's prologue as verses 1 and 2 and his first paragraph as verse 3 (heading "The summary begins").
- A verse label must start with a digit: `Verse.number` (lib/data/bible_repository.dart) parses it, 46 places use it, and a label like "A1" crashes bookmarks, paths and notes. Letter labels were tried first and caught by the test run; tool/build_writings.py now stops the build on any label that does not start with a digit.
- What was cleaned: Testaments (stray letters left by the printed quotation and corner marks: a lone i, f or x; asterisk and bullet marks; two slips in Joseph and Reuben), 3 Enoch (quotes, verse numbers read as letters, bracket types), Acts of Andrew (margin labels, footnote marks, periods read for commas before a lowercase word, names checked against the page images: Carpianus, Cratinus, Callisto, Sosias, Medias, Leontius, Euclia, Philomedes, Antiphanes of Megara, Virinus, Alcman, Iphidamia, Aegeates).
- Left as printed: "Warus" in the Acts of Andrew (the page image confirms it); archaic spellings in 3 Enoch (immeasureable, musick, intreated); the 72-name lists.
- Dates: from the translators' introductions and the general picture; not checked against a reference page (DATES.md says not checked). Andrew's range (about AD 150–260) is mine, not James's.
- Rights, not code: Odeberg died in 1973, so 3 Enoch is public domain in the United States (published 1928) but still under copyright in the United Kingdom until the end of 2043. Charles (d. 1931) and James (d. 1936) are free everywhere. The region lock (lib/data/region.dart, `BibleRepository.inUk`) hides only the KJV translation and has no way to hide a single book; if the owner wants 3 Enoch hidden in the UK, that is new code (filter `books` by `inUk` in the repository, with a test beside the one in test/region_test.dart).
- On hold until the owner supplies documented permission (a file, the translator's name and who granted it): Meqabyan 1 to 3 (the only English text found was a 2015 blog translation with no licence), Vermes and Martínez on the Dead Sea Scrolls, high-resolution manuscript images. The owner asked for no links to other websites in the app; nothing in this version links out, and new notes record sources by name, file and checksum instead of by address.
- Skipped verses: the main text is the Berean Standard Bible, which follows the oldest Greek manuscripts, so 16 verses the King James has are not in it (list in lib/data/omitted_verses.dart; test/omitted_test.dart checks the list against the King James text, so it cannot drift). The reader (`_page` in lib/reader/reader_screen.dart) puts an `OmittedNote` (lib/reader/omitted_note.dart) after the verse before each gap; a tap opens the verse from `BibleRepository.omittedText`, which reads the King James where offered and Murdock's English of the Peshitta otherwise (in the United Kingdom). Before this, the King James "beside" setting could not show them, because it only lines up with verses the main text has. Not covered: words skipped inside a verse (1 John 5:7's "in heaven, the Father, the Word and the Holy Spirit", John 5:3's "waiting for the moving of the water").
- The website lists it, tagged Next update until it is published (see 0.29.0).

## New in 0.27.0
- The rest of the Book of Common Prayer: 49 services added to the `service` table of assets/prayerbook.db.gz (now 0.37 MB; `BibleRepository.prayerBookVersion` is 2). Kinds: `prayers` (Prayers, Thanksgivings), `catechism`, `pastoral` (12), `baptism`, `eucharist` (17: both rites, Prayers of the People, other Great Thanksgivings, Proper Prefaces, Penitential Orders, Decalogue, Exhortation, Offertory Sentences, Communion under Special Circumstances, An Order for Celebrating, Additional Directions), `special` (6) and `episcopal` (8). The ids and the files each is read from are listed in tool/bcp_services.py.
- They are read from the print-layout pages of bcponline's BCP-Source (https://github.com/bcponline/BCP-Source, clone at <sources>/bcp-source, commit in SOURCES.lock.md): `python3 tool/build_prayerbook.py <sources>/vittv-bcp <sources>/bcp-source`. Without the second folder the build makes only the older tables.
- tool/bcp_print.py reads one page into items. What it knows about those pages: lines are hard-wrapped with `<br/>`; a page footer (`p.leftfoot`/`p.rightfoot` plus `<hr>`) can cut a paragraph or a table row in two, and `merge_pages` joins them again; speakers sit in `td.vrpeople` cells (blank means the celebrant, People, Answer, Deacon, Bishop, Candidate and so on); rubrics are `p.rubric`; a line wholly in italics is a prayer's title (if numbered), a direction, or the people's reply. Source slips it repairs before parsing: unclosed `<p>` (the catechism's menu paragraph swallowed the rest of the page), `<font>` tags, a table row closed twice (`</tr></tr>`) or never opened (the cells were silently dropped: "Lift up your hearts" in Rite One, a bishop's question in the priest's ordination).
- Hyphens: a word the print broke at a line end is joined without the hyphen ("every-where" becomes everywhere); the few true compounds are in `KEEP_HYPHEN` (only-begotten, never-failing, post-communion, four-letter).
- Item kinds in the JSON: `text` (optional `speaker`: officiant, people, all), `rubric`, `heading`, `option` ("or this"), and for the Catechism `question` and `answer`. `ServiceView` (lib/prayer/service_view.dart) draws all of them; lib/prayer/prayer_book_screen.dart lists the groups (`_groups`) and a line under some rows (`_blurbs`).
- Checked: every source page was compared word by word with its output, and the only words left out are the speaker labels turned into formatting and page footers. test/prayerbook_test.dart has tests for the groups, clean text (no footers, double spaces, markup), the catechism's 124 questions and 134 answers, speakers in Baptism, and the screen.
- Page numbers in the rubrics ("see page 383") are the printed book's and are kept as printed; they mean nothing in the app. A later pass could turn them into links.
- The website lists it, tagged Next update until it is published (see 0.29.0).
- Still not read from the print pages: the Psalter (we use Vittv's), the Collects (Vittv's), the Daily Office pages (Vittv's), the Historical Documents, the Tables and Calendar, and the church-year lectionary pages. The Historical Documents (the Articles of Religion, the Chicago-Lambeth Quadrilateral, the Creeds of Nicaea and Athanasius) are the next small candidates.

## New in 0.26.0
- The Syriac New Testament (Peshitta) beside Murdock's English, reached from the Aramaic page in Study ("Read the Peshitta"). `python3 tool/build_peshitta.py <dir with Peshitta.zip and Murdock.zip>` (needs `pip install pysword`) writes assets/peshitta.db.gz (0.7 MB): table `verse(book, chapter, verse, syriac, english)`, New Testament only (the CrossWire Old Testament is empty). Book ids are the app's (55 to 81). Sources, checksums and the slips mended: SOURCES.lock.md ("The Syriac New Testament").
- lib/data/peshitta.dart: `PeshittaRepository` (reached as `repository.peshitta`: `books`, `chapters(book)`, `chapter(book, chapter)`), `peshittaCredit`. It is unpacked once to `peshitta-1.db` (`BibleRepository.peshittaVersion`; bump it when the asset changes). The repository's constructor takes it as the eighth optional database, and test/test_repository.dart opens it.
- lib/study/peshitta_screen.dart: `PeshittaScreen` (the books) and `SyriacChapterScreen` (a chapter, right to left, with a chapter chooser and "Read this chapter", which pops a `Passage` all the way back to the shell). Font: Noto Sans Syriac, bundled (assets/fonts, OFL), family `NotoSansSyriac`.
- Murdock has no verse of his own at ten places; the screen says "Murdock reads this verse together with the one before it."
- The Aramaic page lost its link to Sacred Texts' Peshitta (copyright unknown there).
- Tests: test/peshitta_test.dart. Credits: lib/about_screen.dart (also the five books of 0.25.0). Not on the README or website yet.
- Ideas not done: the Syriac Old Testament (needs a licensed source; the ETCBC text is non-commercial and transliterated), Etheridge's 1846 English as a second translation, tapping a Syriac word for its meaning.

## New in 0.25.0
- Five books added to the end of the writings list (ids 183 to 187, so no saved place moves): Apocalypse of Abraham (APABR), 2 Baruch (2BAR), Ascension of Isaiah (ASCIS), Acts of Peter (APETE), Pistis Sophia (PISTI). 186 books in all.
- They come from scans and typed pages, not from the Wikisource and ANF files the other writings use. Parsers are in tool/import_scans.py (`abraham` reads the Marquette PDF's text layer and tells footnotes from text by type size; `baruch` cleans the OCR of Charles 1918; `ascension` and `acts_of_peter` read typed Early Christian Writings pages; `pistis_sophia` reads Project Gutenberg 76266). tool/build_writings.py now looks in import_scans when import_writings has no parser of that name.
- Hand fixes are in tool/scan_fixes.py: `FIXES` (per book, phrase by phrase), `TYPED_WORDS` (typed pages), `WORDS` (OCR mistakes anywhere). `python3 tool/check_scans.py <sources>/scans [CODE]` lists the words the app's own text never uses; read what it prints before adding a fix, and add legitimate rare words to `KNOWN`. Sources and checksums: SOURCES.lock.md ("Five more books").
- Verse numbers: Baruch's and the Ascension's are the source's; Abraham, Acts of Peter and Pistis Sophia have none, so verses are cut after a sentence at about 600 letters (Pistis Sophia: paragraphs, with long ones cut at about 650, and a new chapter about every 6,500 letters; a Document always starts a chapter). The introductions say so.
- Rebuild: `python3 tool/build_writings.py <sources> <main-sources>` (about 10 seconds). The test files that count books (181 before) now say 186.
- Not advertised on the README or website yet: those still say 181 until the owner publishes.
- Still waiting for links or files from the owner: Testaments of the Twelve Patriarchs, 3 Enoch, the full Acts of Andrew, Meqabyan 1 to 3. Recorded audio still needs the owner's choice (notes/AUDIO_SOURCES.md).

## New in 0.24.0
- Greek word guides, a speaker for every Hebrew and Greek word, reading the original in the player, and an Aramaic page in Study. All use the phone's own voices, so nothing new is downloaded and no new licence applies. What recorded audio could be added, and the licence questions, are in notes/AUDIO_SOURCES.md.
- Greek sound guide: lib/study/greek_sound.dart (`sayGreek`, `plainGreek`, `speakableGreek`), data lib/study/greek_marks.dart (generated: each accented or marked letter to its plain letter and mark). A modern-style respelling with the stressed syllable in capitals. Deliberately labeled approximate. `soundOf` in lib/study/pronounce.dart picks the Hebrew or Greek guide.
- Word audio: lib/voice/original_speech.dart (`speakableHebrew` strips points and cantillation, `speakableOriginal(Verse)`, `speechLanguage`, `WordVoice.say` and `sayGuide`, and the shared `wordVoice`), lib/study/word_speaker.dart (`WordSpeaker`). `Speech.canSpeak(language)` asks the phone whether a voice is installed; if not, the English guide is said and a snackbar says why.
- Player: `Settings.listenOriginal` (voice sheet switch "Read the Hebrew and Greek"). `ReadingPlayer` speaks each verse's original in he-IL or el-GR, with the English shown below (lib/voice/listen_screen.dart); verses with no original are read in English. People's recordings are not used in this mode, and the letters light only for English.
- Apocrypha words: `BibleRepository.wordsAt(passage)` (books 40 to 54 take their Greek words from the New Testament forms, matched by spelling: `StudyRepository.wordsOfGreek`). Meanings may not fit; the screens say so.
- Aramaic page: lib/study/aramaic_screen.dart (`jesusWords`, `aramaicPassages`, links), a band in Study with id `aramaic`. test/aramaic_test.dart checks that each word is in the verse it names, as the Greek spells it. Genesis 31:47 is not tagged Aramaic in the database (the verse holds both languages), so the page lists it but the test only requires it to be found.
- Not done: recorded audio of words or chapters. Needs a choice of source and licence (notes/AUDIO_SOURCES.md).
- Tests added: test/aramaic_test.dart, test/word_audio_test.dart; extended test/pronounce_test.dart and test/voice_test.dart.

## New in 0.23.0
- Greek for the Apocrypha, Tyndale study notes and the daily prayer office (all below). Three new optional databases, each unpacked once like the layout one.

## Greek for the Apocrypha (0.23.0)
- `python3 tool/build_apocrypha_greek.py <sources-dir> [report]` (the folder holds `grcbrent/` and `eng-Brenton/`, the eBible USFM of Brenton's Septuagint, public domain) writes assets/greek_apocrypha.db.gz (0.4 MB): one table, `greek(book, chapter, ord, original)`, 5,948 verses over app books 40 to 54 except 53 (2 Esdras has no Greek).
- The app's English is the WEB, whose verse numbers differ from Brenton's in places. Where a chapter is numbered alike, verses pair by number. Elsewhere each Greek verse is matched to the English verse it renders by comparing Brenton's own English (numbered as his Greek is) with the app's, and a pair is kept only when the two read alike; the rest stay English alone. The report lists what was left out.
- `BibleRepository.chapter(passage)` reads `original` from the main database and falls back to this one; the language is then Greek. The database is unpacked once to `greek-1.db` (bump `BibleRepository.greekVersion` when the asset changes). test/apocrypha_greek_test.dart.
- The old tests that said Tobit had no original now use 2 Esdras (id 53), the one Apocrypha book left without.

## Tyndale Open Study Notes (0.23.0)
- `python3 tool/build_tyndale.py <folder>` (the unzipped Tyndale Open Study Notes: StudyNotes.xml, BookIntroSummaries.xml, BookIntros.xml, Profiles.xml, ThemeNotes.xml) writes assets/tyndale.db.gz (3.0 MB). Tables: `note(seq, book, c1, v1, c2, v2, body)` (16,923 notes), `intro(book, purpose, author, date, setting, body)` (66 books), `article(id, kind, title, body)` (423, kinds people and themes).
- It adapts the work (CC BY-SA 4.0) and every place that shows it says so: `tyndaleCredit` in lib/data/tyndale.dart, the About page, README and website. Only formatting is changed; the words are as published. Keep the credit wherever notes, introductions or articles are shown.
- Mini markup in `body`, one block to a line: `# ` heading, `- ` item, `> ` quote, else a paragraph; inline `<b> <i> <q> <sc> <h>` and `<a r="book.chapter.verse">`. lib/study/tyndale_text.dart (`blocksOf`, `piecesOf`, `plainOf`, `TyndaleText`) draws it.
- lib/data/tyndale.dart: `TyndaleRepository` (reached as `repository.tyndale`): `notesAt(passage)` (single-verse notes first, then ranges that start at the verse, then earlier ranges that cover it), `intro(book)`, `articles`, `article(id)`. Empty where the database is missing. Unpacked once to `tyndale-1.db` (bump `tyndaleVersion`).
- UI (lib/study/tyndale_views.dart): `StudyNotes` (the Notes layer under a verse, in `LivingPanel`, and a section in `StudyScreen`), `TyndaleIntroScreen` and `openIntro` (from "Read the full introduction" and from `BookDetails`, which now takes the repository and an `onGo`), `ArticlesScreen` (search and All, People, Themes) and `ArticleScreen`, reached from the "Themes and people" band in Study. Intros cover the 66 books of the Protestant canon only.
- test/tyndale_test.dart.

## Daily prayer and the Book of Common Prayer (0.23.0)
- `python3 tool/build_prayerbook.py <sources-dir>/vittv-bcp` writes assets/prayerbook.db.gz (0.24 MB). The source is the structured data of Vittv's "bcp" reader (MIT; the 1979 Book of Common Prayer from the public domain E-text of 1993, corrected against the print) with the Daily Office lectionary tables of Reuben L. Lillie (MIT), pinned in notes/SOURCES.lock.md. Credit string: `prayerBookCredit` in lib/data/prayerbook.dart.
- Tables: `psalm(num, verse, text)` (verses split at " * " for the two halves), `psalmday(day, am, pm)` (the 30-day cycle), `canticle`, `service(id, kind, name, body)` (JSON: sections of items rubric, text, season, and so on; both rites), `collect(rite, grp, ord, title, text, notes)`, `dolect(year, week, day, data)` (810 days of the Sunday-to-Saturday lectionary, years One and Two), `holyday`, `occasion`. Rite one is traditional, rite two modern.
- lib/prayer/church_year.dart works out the day: Easter (computus), Advent (the Sunday on or before 24 December minus 21 days, so Advent begins the church year and Year One is when the year Advent starts in is even), the week key and the collect of the day, holy days and their eves.
- lib/data/prayerbook.dart: `PrayerBookRepository` (reached as `repository.prayer`): `appointment(date)` gives psalms, readings and the collect for the day (holy days and eves override), plus the lookups for the Psalter, canticles, services and collects. `PsalmRef.parse` reads references like `25`, `[8]` (the whole psalm is optional) and `110:1–5(6–7)` (verses in round brackets may be left out). `parseCitation` (lib/prayer/scripture_ref.dart) turns a citation such as `Isa 5:8-12, 18-23` or `12-2:1` into verse ranges and `versesOf` reads them from the app's own Bible, so readings are shown in the English the person has chosen. Every appointed reading from 2026 to 2028 was checked against the app's Bible text.
- UI: `DailyPrayerScreen` (the day, a stepper, Modern or Traditional, four offices and the prayer book), `OfficeScreen` (a service with the psalms, the readings and the collect put in where the rubric calls for them; opening sentences are shown for the season), and lib/prayer/prayer_book_screen.dart (`PrayerBookScreen`, services, Psalter by number and by day, canticles, collects). `Settings.prayerTraditional` keeps the wording choice. A row "Daily prayer" is on Today (tour target `prayer`) and a band in Study.
- Not in the data: the Prayers and Thanksgivings, the catechism, the Pastoral Offices and the Eucharist's propers, which the source does not have. `tool/build_prayerbook.py` could be taught to read them from the older print HTML (the clone `bcp-source`, not used so far).
- test/prayerbook_test.dart: the calendar, appointments, psalms, citations, and the screens.

## New in 0.22.1
- The carousel page scrolls (a `CustomScrollView`: the heading and row, then the words in a `SliverFillRemaining`), so a short screen or large text no longer overflows. `_take` asks the row's `RenderBox` (`_row` key) where it is for the fly-from position. test/shelves_small_test.dart runs shelves, cover, open book and carousel at 320x568 with text 1x and 2x.

## New in 0.22.0
- Carousel of covers for a shelf section (below)

## New in 0.21.0
- Open the book: the page that lights (below)

## New in 0.20.0
- The shelf-room Library (below), off by default

## Shelf room (0.20.0)
- A switch in the Library header (`Settings.shelfLook`, off by default) swaps the plain list of names for shelves of books. Story books, the tradition chips and the footer rows are the same in both looks. The Library is now a `CustomScrollView`; the shelves are a `SliverList` so only the rows near the screen are drawn.
- Nothing is an image. lib/library/shelves/scene.dart draws the books: `Stage` (flat scene seen in perspective), `face()` maps a drawing onto a four-cornered shape, `drawBook(canvas, stage, spec, pose, open:)` draws a spine, cover, page block and edges lit from above left. Leather comes from the section (`_leathers`), the emblem on a book from `emblemOf(book)`. `open` (0 to 1) is for slice 2: it already swings the cover and shows the title page.
- lib/library/shelves/shelf_room.dart: `arrange(books, width)` makes `SectionHeading` and `ShelfRow` items (a shelf is filled left to right; a section starts a new shelf; thickness is 19 + chapters/2, 23 to 40). `ShelfRoom` is the sliver. Each row is a stack of cached layers: the shelf and books (`_ShelfPainter`, repaints only when the book taken down changes), the same again with books outside the chosen tradition darkened (faded in over 380 ms), and `_OverPainter` for the read-progress line and the screen-reader nodes (one per book, from `semanticsBuilder`). A touch finds the spine by its rectangle.
- lib/library/shelves/cover_screen.dart: `takeDown()` pushes a see-through route. The book flies from its spine (pose from the global rectangle the shelf gives) to the middle, turns from `pi/2` to `restingYaw`, with a lamplight glow, then the details fade in. A drag turns it. Back or the close button flies it home first. Choosing a chapter or "Read" pops a `Passage`.
- lib/library/book_details.dart: `BookDetails`, shared by the cover and the plain list's bottom sheet.
- Tests: test/shelves_test.dart (arrangement, switching, cover, reading from it, back button, screen reader names, tradition shading).
- With the phone's "remove animations" on, the cover is simply there and goes away at once, and the shading changes without fading.

## Carousel (0.22.0)
- lib/library/shelves/carousel.dart: `browseCovers()` opens `ShelfCarousel` for one section; the button is beside each section heading in `ShelfRoom` (`onBrowse`). `carouselPose(place, width, middle)` gives a book's pose for a fractional place from the front (five slots, sliding on out past two). `_RowPainter` draws the books far to near with a reflection for those near the front. Drag moves the row (120 px a book), a fling carries it on, a touch at the side brings that book forward, a touch on the front book or "Take it down" calls `takeDown` and a chosen passage closes the row on the way out. It is adjustable for a screen reader (`onIncrease`/`onDecrease` with the next and previous names).
- The row has no animation switch of its own beyond jumping to the place when "remove animations" is on.

## Open the book (0.21.0)
- lib/library/shelves/page.dart: `BookPage` (a few verses of one chapter; title like "Genesis 1:1-2"; `passage` for "read from here"; `original`, `english`, `scale`), `pagesOf(book, chapter, verses, height:)` which packs verses onto a page by measuring text with the real styles (a single verse too long is shrunk, down to half size), `paintPage` (vellum, title, lit original, rule, lit English, hint line), `lightOriginal` (gold, a letter at a time, new letters glow white-gold) and `lightEnglish` (blue-white, a word at a time), `LightPage` (a widget that runs the lighting; tap skips; `still` shows it complete). Pages are drawn 362 units wide and scaled.
- lib/library/shelves/open_book.dart: `PageBook` lays chapters out into pages only as they are asked for (so Psalms costs nothing until you swipe far), and `OpenBook` is a `PageView` of `LightPage`s with a close button and "Read from here". The lighting restarts each time a page comes into view.
- lib/library/shelves/cover_screen.dart: tapping the cover or "Open the book" runs a 2.4 second animation: the book turns to face you, the cover swings open to a title page, and the page grows to fill the screen; then `OpenBook` takes over. Back or the cross closes the book first (the animation runs backward) and a second back puts the book on its shelf.
- Where the book has an original (`Verse.original`: Hebrew and Aramaic from the Old Testament, Greek from the New) the page lights it first; otherwise the English alone lights. Greek is set in the phone's own Greek serif (`greekFont` is null; tests set it to stand in a font).
- Light on time: gold takes 42 ms a letter (2.4 to 8 seconds) and the English 95 ms a word (1.8 to 6.5 seconds).
- Greek for the Apocrypha (Brenton Septuagint, eBible grcbrent) is still offered and not approved. Not done: pages do not remember where you were.

## New in 0.19.2
- Topics (Nave's Topical Bible), M'Cheyne's reading plan and Daily Light (below)

## New in 0.19.1
- Poetry in lines and footnotes in the reader (below)

## Topics
- `python3 tool/build_topics.py <sources-dir>` (the folder holds `nave/Nave.zip`) writes assets/topics.db.gz (1.3 MB). It reads the SWORD zLD module the way tool/import_study.py does, puts the 49 swallowed digits back (`mended`), turns "Col" with a chapter above 4 back to 2 Corinthians, and checks every passage against the chapters and verses of assets/bible.db.gz (five that do not exist are left out and printed).
- Tables: `topic(id, term)`, `part(topic, ord, depth, text, see, refs)` where `refs` is a line like "7.12.13-12.15 19.2.12" (book, chapter, verse, then "-" and chapter.verse), and `ref(book, c1, v1, c2, v2, topic)` to find the topics that name a verse. A verse of 0 is a whole chapter.
- lib/data/topics.dart: `TopicRepository` (reached as `repository.topics`): `all`, `search`, `named`, `parts`, `about(passage)`. Empty where the database is missing. Unpacked once to `topics-1.db` (bump `BibleRepository.topicsVersion`).
- UI: the Topics band in Study (lib/study/topics_screen.dart: `TopicsScreen`, `TopicScreen`, `openTopic`) and the Topics tab under a verse in `LivingPanel` (shown only where some subject names the verse). A tapped passage pops a `Passage` up to the reader like the other study pages.
- 708 "See" links in Nave name topics it does not have; they show as plain words.

## Reading guides
- M'Cheyne: `python3 tool/build_mccheyne.py <mccheyne.pdf>` (needs pdftotext) writes lib/data/mccheyne_days.dart, one line a day of four readings. `ReadingPlan.listed` carries a plan set out day by day (`listing`); `schedule()` returns it as it is. The plan is `mccheyne` in `ReadingPlan.all`. Parts of chapters are kept whole, so Luke 1 is read on two days.
- Daily Light: `python3 tool/build_daily.py <sources-dir>` (the folder holds `daily-light/dlvol1.htm` and `dlvol2.htm`) writes assets/daily_light.json.gz (300 KB). 732 readings (29 February has its own). Each quotation is matched to its reference where the count agrees and every quotation shares at least half its longer words with the chapter it names (656 readings); the other 76 list their places together at the foot.
- lib/data/daily_light.dart (`DailyLight.load()`, `of(date, evening:)`) and lib/today/daily_light_screen.dart (`DailyLightScreen`, `eveningAt`, from 4 pm). A row on Today opens it. It is not shown in the United Kingdom (`repository.inUk`) because its verses are the King James Version, which is held back there.

## Footnotes and poetry layout
- `python3 tool/build_layout.py <sources-dir>` (the folder tool/build_db.py reads) writes assets/layout.db.gz. It re-parses the BSB USFM exactly as build_db.py does, so every verse's text is rebuilt and compared with assets/bible.db.gz first; a verse that does not match is left out and printed. Run it after any change to the English text or to tool/build_db.py's parsing.
- Two tables, keyed by (book, chapter, ord): `layout` (gap before, and the line starts and levels as offsets in the verse's text, counted in UTF-16 code units) and `note` (offset and text). The words are not copied, so search, voice timings and every other reader of the text are untouched.
- Levels: 1 to 4 indent steps (`\q1` to `\q4`, `\li1` to `\li4`), 0 a line that runs from the margin, 7 a line set at the right (`\qr`, "Selah"), 8 centered.
- Covers the 66 BSB books (4,846 footnotes) and the poetry of the Apocrypha from the WEB files, without notes; the Apocrypha's translators' notes are the older ones in study.db.
- lib/data/layout.dart has the types; `BibleRepository.setting(passage)` reads a chapter and returns a `ChapterSetting`. The database is unpacked once to `layout-1.db` (bump `BibleRepository.layoutVersion` when the asset changes) and is optional: without it the reader shows plain text.
- lib/reader/verse_tile.dart draws verses. A chapter is "in lines" when any verse has more than one line or an indented one; then a verse with lines gets its number in a margin and each line at its indent. Everything else is running text with the number in front. Footnote marks are `WidgetSpan`s whose `Semantics` label is "Footnote a"; tapping opens the notes under the verse. The reader keeps which are open in `notesOpen`.
- No hanging indent: a wrapped line goes back to its own line's indent. Flutter has no text indent, so a true hang needs measuring the first line.
- "Footnote marks" in the reading display sheet is `Settings.showNotes`.
- The BSB source says "A Psalms of David" in the title of Psalm 3; the text is the publisher's.

## New in 0.19.0
- A new look for the whole app ("Gallery"): lapis and gold, five tabs (Today, Read, Study, Library, Mine), a Doré engraving heading each page (below)
- Story books and art beside the scriptures (below)
- One Offline downloads page (below)
- A fourth home screen widget look, Doré engraving, offered beside the three that already existed, which are unchanged
- Study path headings fit very large text, a larger voice button on Listen, and the date on Today in American order

## The look and where things live
- Tabs (lib/shell.dart, lib/ui/gallery_nav.dart): Today 0, Read 1, Study 2, Library 3, Mine 4. Today holds one large Read button and the few things that matter today.
- Study (lib/study/study_home.dart): side by side, study paths, learn by heart, connections, dictionary, maps, timeline and "How are you?". Mine (lib/mine/mine_screen.dart): notes, lists, plans, offline downloads, widgets, backup, how to use the app, About.
- Radio and the voice choice sit behind the headphones in the reader (lib/reader/reader_screen.dart).
- Pages use `GalleryScaffold` (lib/ui/gallery.dart): an engraving heading by number (`heroArt`), `plain: true` for pages with their own pinned content, `bottom` for a pinned bar. The old glass bar is gone; the shader backdrop is only in Listen and the tour.
- Tests move between tabs with test/nav.dart (`goTo`, `reach`, `openStudy`, `openMine`).

## Story books and art
- Story books: lib/stories/. Seven books (`storyBooks`) in the Library hold the fifty stories. Words, titles and a small picture of each ship in the app (assets/stories.json, assets/stories/).
- Art: lib/art/. A hundred Doré engravings (`engravings`); `placeOf` finds the first verse each one pictures, and the reader, the study panel and study paths show them beside the scripture (`ArtBlock`). Tap one for `ArtScreen`. "Art beside the text" in the reading display sheet turns them off.
- Small copies (assets/art/thumb/) and wide ones for some (assets/art/hero/) ship in the app. Sharp copies are downloaded.
- Full pictures live in the release `pictures-1` of this repository: two packs (`stories`, `art`), each with a list of where every item sits and its checksum. The app fetches one story or engraving as a range of a pack and keeps it until it is removed.
- The publish run makes that release the first time (the `pictures` job in .github/workflows/build.yml). Until then the app says the pictures aren't ready. It downloads about 825 MB of sources on GitHub, which takes a few minutes.
- `tool/build_pictures.py` makes the packs and what ships in the app. Covers are chosen by hand (`COVERS`), as are the engravings' titles and passages (`ENGRAVINGS`) and the wide ones (`HEROES`). A test checks the app and the tool agree.
- To change a published pack, give the new one a new release name (`pictures-2`) in the app and the workflow; installed versions go on using the old one.
- The story words must stay exactly as published: the name "unfoldingWord® Open Bible Stories" is a trademark that requires it.
- Only 2 of the 100 engravings are from the Apocrypha (Bel, and Heliodorus). A fuller set of Doré's plates has more.

## Offline downloads
- lib/offline/. One page under Mine for story book pictures, art and voices, with sizes. `Downloads` queues one at a time and reports progress; `VoiceDownloadsScreen` fetches a voice book by book.

## New in 0.18.0
- Study paths and learning verses by heart (below)
- Christian radio (below)
- Reading lists, your own plans, several plans at once and a bookshelf
- King James and American Standard under each verse, readable pronunciations, verse pictures, note folders, a backup reminder, recent places and a way back after links
- The King James is held back in the United Kingdom (below)

## Study paths
- The text of the paths is in lib/study/paths_content.dart: readings, a short note, a question and things to look into for each step. Screens are in lib/study/paths_screen.dart.
- **The owner should read the notes and questions** before sharing widely. They aim to say only what the text and the sources say, without taking one church's side.
- A path's `id` must never change once released, and steps are saved by position: add new steps at the end.
- Readings name a book in full, such as "John 1:1-18" or "Psalms 23". test/paths_test.dart checks that every reading, verse, place and word in the paths exists.
- Every book also has a path, one step per chapter, built from the book's introduction.
- Written answers are in the user database (table `step`), shown under Bookmarks and notes, and included in backups.
- Today shows "Continue your study" for the path last opened until it is finished.

## Learn by heart
- lib/memory/memory_screen.dart. A verse is added from the buttons under it, or from the starting suggestions.
- Practice goes read, fill the gaps, then from memory; the reader says whether they knew it. Each success sends the verse further off (`memoryGaps` in lib/data/user_data.dart: 1, 3, 7, 14, 30, 90 days); a miss starts it again.
- Today shows how many are due. There is no notification for it.

## Christian radio
- Code in lib/radio/. The sound uses the same Android player, notification and lock screen controls as reading aloud (android_kotlin/Playback.kt, `stream`). Starting one stops the other.
- The station list comes from Radio Browser (https://api.radio-browser.info), a free list kept by volunteers. It is asked only when the radio screen is opened, and told when a station is played, which is how it ranks them.
- Only secure (https) stations that passed the directory's last check are shown. Talk-only stations and those tagged with other faiths are dropped (lib/radio/station.dart). The tags are written by volunteers, so some stations will be wrong: a long press hides one.
- Styles (`RadioKind`) are worked out from each station's tags and name. A style button appears only when the list has a station of that style.
- Nothing is stored or recorded. Pausing disconnects; playing joins the broadcast again. Song titles are not shown.
- Off where the phone shows it is in the United Kingdom, because linking there to stations without a UK license can break copyright law.
- The app does not license any music. Each station answers for what it broadcasts.

## K-LOVE
- lib/radio/klove.dart shows K-LOVE's own web player (https://listen.klove.com/) in a web view inside the app (the webview_flutter package). The app does not take their stream. Links stay in the window; anything that is not https is refused, so the browser is never opened.
- Their terms (klove.com/policies/terms-of-use) allow personal, non-commercial use and require written consent to republish their content. They say nothing about showing the page inside another app. Asking them is the safe course before sharing widely.
- The page stays loaded while the window is hidden. It has none of the lock screen controls of the other stations, and Android may stop it with the screen off.
- Reading aloud, a radio station, the tour or the United Kingdom check closes it.

## United Kingdom
- lib/data/region.dart judges the country from the mobile network, SIM and time zone, with no permission and no network use. There the King James is not offered (`ukHeldTranslations`) and radio is off.
- Take `kjv` out of the list if permission is granted. This limits what a published version shows; it does not remove the text from the download or from the public repository.

## New in 0.17.0
- A Listen screen that follows the reading letter by letter, and a bar that stays while moving around the app
- Seven choices of reader: the phone, Barry Hays, Bob Souer, Jordan Gilbert (recordings), Hannah, Bella and Emma (computer voices). Michael, a computer voice, stands in where the men have no recording
- Playback with the screen off, lock screen controls, speed, sleep timer, downloads kept for offline use

## Publish a version
1. Raise the version in `pubspec.yaml`, and `appVersion` and `appBuild` in `lib/app_info_screen.dart`. The build number must always go up.
2. Add that version at the top of `CHANGELOG.md`. This is the text people see before updating.
3. Push to `main` and wait for the Build to pass.
4. On GitHub open Actions, Build, "Run workflow", tick "Publish this version for everyone" and run it. (Pushing a tag such as `v0.14.0` does the same.)

The workflow signs the APK and publishes the release. Installed apps notice it within a day of being opened with internet, and can download and install it themselves.

## Make the voices
The app's own voices are made on GitHub and published as releases of this repository (`audio-hays`, `audio-souer`, `audio-gilbert`, `audio-af_heart`, `audio-af_bella`, `audio-bf_emma`, `audio-am_michael`). The app's updater ignores them.

1. On GitHub open Actions, Voices, "Run workflow", choose `all` and run it. It takes about a day of GitHub's free time, in about 130 parts.
2. If some parts fail or run out of time, run it again: finished books are skipped.
3. To add one voice later, run it with that voice's name, for example `af_heart`.

Books can be heard in the app as each part finishes. Until a book has been made for a computer voice, the app says it is not ready and the phone reads instead. The recordings of people play right away; their letters light up as `people` parts finish. A push that changes tool/voices/ only makes a short sample (the `voice-samples` download of that run) and publishes nothing.

## Website and README
- The site is `docs/` (index.html, 404.html, site.webmanifest and `site/`). It loads nothing from other sites. GitHub Pages publishes it from branch `main`, folder `/docs`, on every push: https://ghostkrampus.github.io/Gecko-Bible/
- Everything in `docs/` is public on the website, so project notes live in `notes/`.
- `python3 tool/make_site_data.py <voice-samples folder>` rewrites data.js from the app's databases (shelf, words, cross-reference arcs, map, guide verses, Psalm 23 timings). The folder is the sample download of the Voices workflow, which also gave docs/site/audio/ (MP3).
- `python3 tool/make_site_art.py` redraws the website's fonts and icons and the README's banner, buttons and captioned screens. Needs fontTools and Pillow.
- The app-*.webp pictures in docs/site/img (660 px wide) are screenshots of the real app, and screen-*.webp are the captioned cards the README uses, made from them by tool/make_site_art.py (edit its SCREENS list to add one). To retake the screenshots, write a throwaway widget test that opens GeckoBibleApp over the real databases (test_repository.dart), a PictureStore whose fetch reads the pictures-1 packs from disk, and takes goldens at 780x1688 with a 2x pixel ratio, then shrink them to webp and delete the test and its shots. The widget previews in docs/site/img (verse_*, continue_*, plan_*) are copies of assets/widget_looks.
- Written by hand and refreshed for 0.19.0: the five-tab look, story books, engravings, Offline downloads and the Doré widget look, and the picture credits (Open Bible Stories and Sweet Publishing, CC BY-SA; Doré, public domain) in the sources list of both.
- "Why I made this" (site and README) was written for the owner from his words and is his to edit.
- Written by hand, so update if they change: book counts by shelf and canon (README), 181 (186 from 0.25.0) and 216,000, the minimum Android version and the download size (site and README), and the questions (site and README).

## Voices
All voices were started on 2026-12-05. If parts fail, run it again (see "Make the voices" above). Nothing is published by pushing.

- The files live in releases `audio-<voice>`: one `<BOOK>.pack` per book (each chapter's sound, then its timings) with an `index.json` per voice. The app fetches one chapter as one range of a pack and checks its SHA-256 (lib/voice/voice_store.dart). People's recordings come from openbible.com; their packs hold timings only.
- tool/voices/: `book_text.py` reads the text as the app does, `synth.py` speaks it, `align.py` finds each letter in the sound, `timing.py` turns that into a time for every character, `pack.py` writes the files, `make.py` and `plan.py` split the work into jobs, `sample.py` makes the sample.
- After a change to any text, its readings no longer match: run Voices again for the books concerned. The app copes with a small difference, but the lighting drifts.
- A finished book is skipped when Voices runs again. To remake one, delete its `.pack` and `.json` from the release first.
- App side: lib/voice/ (player, store, listen screen, letter painter, voice sheet, mini player) and android_kotlin/Playback.kt (player, media session, notification).
- The phone voice follows word by word where the phone reports words, otherwise at an even pace.
- Nothing is downloaded until a voice is played or "All of <book>" is tapped.

## New in 0.16.0
- A first-launch tour over the real app, which can be replayed from Today
- Widgets redrawn in three looks, chosen per widget in the app, with buttons to share, show another verse and tick a day
- Share a verse, backup to a file (marks and plan progress) and an optional daily reminder
- Smaller download: x86_64 is no longer packaged

## New in 0.15.0
- Three Android home screen widgets: Verse of the day, Continue reading and Today's reading
- They use the colors of the look chosen in the app (dark, light, sepia or system)
- A tap opens that place in the app

## Home screen widgets
- The widgets never open the database. The app hands them their words (lib/home_widgets/home_widgets.dart) when it opens, when settings or plan progress change and when it is left; Android keeps that copy.
- Before the app has been opened once they say "Open Gecko Bible to fill this in".
- Four widgets (Verse of the day, Continue reading, Today's reading, Verse to learn), each in four looks (Icon artwork, Manuscript page, Original words, Doré engraving) and the four app themes. The look is chosen per widget kind under Mine, Home screen widgets; every widget of one kind shares it. Icon artwork is what a new widget starts with.
- **The first three looks are what people already have on their home screens. Keep their colors and layouts as they are**; new looks are added beside them. The engraving look uses the colors of the app's pages and is the only one a test ties to lib/theme.dart.
- "Add to home screen" asks the phone's launcher (Android 8 or later). Where it cannot be asked the screen says how to add one by hand.
- The verse of the day comes from the list in lib/home_widgets/daily_verses.dart (the 66 books only), picked by the date on the phone. It changes shortly after midnight, or the next time the phone wakes. "Another verse" steps on for the rest of that day. Quotation marks left open by a neighboring verse are dropped, and a mid-sentence start is marked with "…".
- The plan widget gets the next 30 unread days. A day ticked on the widget is kept by Android and recorded by the app the next time it is opened; the backup and the Today screen show it from then.
- Layouts, shapes, colors and fonts under android_res/ (names starting `gw_`, and font/) and android_kotlin/WidgetLayouts.kt are written by `python3 tool/make_widgets.py`. Change the script, not the files. A test pins the colors of every look.
- The pictures are cut from the app icon, and from the Doré engravings in assets/art/hero/, by `tool/make_widget_art.py` (Pillow, numpy). The previews in the app (assets/widget_looks/) are drawn by `tool/render_widget_looks.py` (Playwright, Pillow), which imitates the Android filling code; run it after changing a layout.
- The filling and tapping is android_kotlin/Widgets.kt and MainActivity.kt. The build adds the three receivers to the manifest with `make_widgets.py manifest`.
- On Android 11 and older the corners of the artwork may show square.

## The tour
- Code in lib/tour/: the steps and their wording (tour_steps.dart), the dimmed layer and card (tour_overlay.dart) and `TourTarget`, which names a part of a screen so a step can light it up.
- It starts on the first launch of this version, for people who updated too, until it is finished or skipped. "How to use the app" under Mine replays it.
- Where a step says to tap or swipe, doing so moves on; Next always works.
- It closes itself if the Guide shows urgent help, so nothing covers the call button, and if a widget tap opens something else (then it is offered again next time).
- A new feature needs a `TourTarget` and a step. test/tour_test.dart walks the whole tour and fails if a target stops being reachable by tapping.

## Reminder, sharing and backup
- The daily reminder is off until turned on under Plans. Android asks for the notification permission then. It is not exact to the minute, and is set again after a restart or an update.
- Sharing, saving and opening files go through android_kotlin/DeviceChannel.kt; the app asks for no storage permission.
- A backup holds highlights, bookmarks, notes and their folders, lists, verses being learned, study progress and answers, chapters read and ticked plan days. Restoring adds to what is there.

## New in 0.14.0
- Published downloads on the GitHub Releases page (how to publish: see "Publish a version" above)
- An optional message when a newer version is published, with the full changelog (CHANGELOG.md, also in the app under About)
- Download and install inside the app

## Updates and going online
- The internet permission is used for updates (lib/update/), downloading voices and radio. Reading and study work with no connection. The install-packages permission is only for updates; the notification and start-after-restart permissions are for the reminder and playback controls.
- It asks for `releases/latest/download/update.json` after opening or returning, at most once a day after a successful answer. No connection, no release or a bad answer does nothing.
- The message opens by itself once per version and only on Today; after that a card stays on Today until the version is installed or skipped. About has "Check for updates" and a switch to turn the automatic check off.
- Nothing is downloaded until the reader taps. The APK goes to the app's cache, its size and SHA-256 are compared with update.json, then it is handed to Android's installer, which asks the reader to confirm (and, the first time, to allow installs from Gecko Bible). A browser download is offered if that fails.
- Only addresses under this project's releases are accepted, and Android refuses an APK signed with a different key.
- Google Play does not allow apps to update themselves. A Play build would need this removed.
- Versions before 0.14.0 cannot notice updates; install 0.14.0 or later once by hand.
- The `release` job in .github/workflows/build.yml runs when the Build workflow is started by hand with "publish" ticked, or for tags starting with `v`. It fails without the signing key, if the version was already published, or if pubspec.yaml and CHANGELOG.md do not agree (tool/release_info.py).
- Nothing is shown while the app is closed (no phone notification).

## New in 0.13.0
- Study material for the Apocrypha, 1 Enoch and Jubilees (table below), and cleaner 1 Enoch verses
- One search for references, books, people and places, feelings, stories told twice, the reader's notes, the dictionary and verses
- A Today screen, which the app now opens on
- Redesigned timeline, side-by-side list and reading plans
- A map above the text that lights the places named in the verses on screen
- Crisis line chosen by the phone's country, with other countries listed
- Book dates compared with reference pages: 32 changed (notes/DATES.md)

## Working now

### Texts
- 39 Old Testament and 27 New Testament books (Berean Standard Bible)
- 15 Apocrypha sections (World English Bible), 1 Enoch and Jubilees, English only
- 103 more ancient writings (English), 186 books in all: see notes/BOOKS.md
- Hebrew, Aramaic and Greek subtext for the 66 books
- Introduction for every book, a filter by tradition and a plain explanation of each section (lib/data/sections.dart)

### Screens
- Five tabs: Today, Read, Study, Library, Mine. Back from another tab returns to Today
- Today: one large Read button (today's plan reading or where you left off) with Listen, search, then only what needs you: an update, the day of each followed plan, verses due, the study path under way, a backup reminder
- Read: swipe between chapters, book and chapter picker, last position remembered
- Tap a verse and Words, Links, People, Commentary and marks unfold under it
- Study view: text, original, book date and canon, words, links, people and places, commentary and marks on one page
- Chapter map: tap "N places on the map" under the chapter heading
- Study: side by side, study paths, learn by heart, connections (animated cross-reference map), dictionary, maps of every place, timeline and "How are you?" (verses for a typed or chosen feeling, nothing saved; urgent help with a call button)
- Library: story books, every book with a canon switch, a timeline, a bookshelf, compare two passages
- Mine: notes and highlights, reading lists, plans, offline downloads, home screen widgets, backup, the tour, About
- About page (maker, source link) and sources and credits

### Study
- Plain-English grammar for tagged words (lib/study/grammar.dart; unknown codes are left out, Aramaic verb stems not named)
- Word entries with every verse that uses the word
- Matthew Henry's Concise Commentary, shown in parts, and Jamieson, Fausset and Brown (66 books)
- Easton's and Smith's dictionaries
- Cross-references, and links from editors' footnotes; Bible verses show which writings point to them
- People and places for each verse, with every verse that mentions them
- Nine reading plans balanced by length, with minutes per day and progress, and plans of your own
- Reading lists and a bookshelf of what has been read
- Highlights, bookmarks and notes in folders, with backup and restore through a file or copied text
- Listen with a choice of voices, following letter by letter; copy or share a verse, system, light, sepia and dark themes, text size
- Optional daily reminder, home screen widgets and a tour of the app

### Study material for the Apocrypha, 1 Enoch and Jubilees
| Books | Notes | Headings | Links to other passages |
|---|---|---|---|
| Apocrypha (15) | 724 translators' footnotes in 14 books; 4 Maccabees has none | none added | 148, in 11 books |
| 1 Enoch | 5 editors' remarks and introduction statements | 113 from the edition | 4 |
| Jubilees | none | 212, from the chapter outlines | 238, from the chapter outlines |

All of them also have names matched by spelling and English dictionary lookup. None has commentary or original-language words.

## Phase status (see notes/PLAN.md)
| Phase | State | Left to do |
|---|---|---|
| 1 Foundation | Mostly done | Install check on a real phone; code license undecided |
| 2 App shell | Mostly done | Choose Greek font |
| 3 English database | Done | Footnotes and poetry layout are in layout.db.gz |
| 4 Hebrew/Aramaic | Mostly done | Check marks on a phone |
| 5 Greek | Mostly done | Bundle Greek font; 3 unplaced verses |
| 6 Navigation | Mostly done | Review verse alignment |
| 7 Word study | Mostly done | Full BDB |
| 8 Library and credits | Mostly done | Longer introductions; check canon lists |
| 9 Apocrypha | Mostly done | Greek subtext on hold (license) |
| 10 Pseudepigrapha | Started | Enoch, Jubilees, Testament of Abraham; others listed in notes/BOOKS.md |
| 11 Christian writings | Mostly done | Gaps in notes/BOOKS.md; proofread |
| 12 Cross-references | Done | |
| 13 Commentary | Mostly done | 66 books only |
| 14 Dictionary | Started | No topics |
| 15 Maps and timeline | Mostly done | Check on a phone; map artwork is plain coastlines, rivers and lakes |
| 16 Personal study | Mostly done | Full-text index |
| 17 Audio | Built | Make the voices (Voices workflow); try on a phone |
| 18-19 | Not started | |
| 20 Release | Started | App bundle, testers. Privacy page done; store listing in notes/STORE_LISTING.md, tester checklist in notes/TESTING.md |

## Layout
| Path | Contents |
|---|---|
| lib/main.dart, lib/app.dart | Startup and themes |
| lib/shell.dart | The five tabs, and running the tour |
| lib/tour/ | The first-launch tour |
| lib/today/ | Today screen |
| lib/search_screen.dart | The one search |
| lib/marks_screen.dart | Saved marks |
| lib/reader/ | Reader, verse, picker, display sheet |
| lib/voice/ | Listening: who reads, downloads, playback and the letter-by-letter screen |
| tool/voices/ | Makes the readings and letter timings (Voices workflow) |
| lib/study/ | Living panel, Study view, word, name and dictionary screens, commentary |
| lib/study/chapter_map.dart, bible_map.dart | Map over the text and full map |
| lib/study/paths_content.dart, paths_screen.dart | Study paths: their text and their screens |
| lib/stories/, tool/build_pictures.py | Story books: screens, downloads and the pack maker |
| lib/art/ | Doré engravings beside the scripture, and the zoomable page |
| lib/offline/ | The Offline downloads page and its queue |
| lib/mine/ | Mine tab |
| lib/memory/ | Learning verses by heart |
| lib/compare/, lib/connect/, lib/library/ | Compare and side by side, connection map, library and timeline |
| lib/guide/ | Guide screen; feelings and their verses in guide_content.dart |
| lib/lists/, lib/library/bookshelf_screen.dart, lib/plans/ | Reading lists, the bookshelf and the plan builder |
| lib/radio/ | Christian radio: station list, player, screen, bar and the K-LOVE window |
| lib/plans_screen.dart, lib/data/reading_plan.dart | Reading plans |
| lib/settings.dart | Saved preferences and reading-plan progress |
| lib/theme.dart, lib/ui/, shaders/ | Colors, shared panels, the gallery page and bar, the light shader (Listen and the tour only) |
| lib/ui/helplines.dart, urgent_help.dart | Crisis lines (sources in notes/HELPLINES.md) |
| lib/update/ | Update check, download, update message and changelog |
| lib/home_widgets/ | What the home screen widgets show, the daily verse list and the screen that picks a look |
| lib/device/, lib/data/backup.dart | Sharing, files and the reminder; what a backup holds |
| assets/widget_looks/ | Pictures of the widget looks |
| android_kotlin/ | Replaces the generated activity in builds: installer, home screen widgets, sharing, files, reminder and audio playback |
| android_res/ | App icon, opening screen and widget resources, copied into the build |
| tool/make_widgets.py, make_widget_art.py, render_widget_looks.py | Write the widget resources, pictures and previews |
| CHANGELOG.md | What changed in each version; bundled in the app and published with releases |
| tool/release_info.py | Builds update.json and release notes |
| lib/data/bible_repository.dart | All text database access and models |
| lib/data/study_repository.dart | Word, commentary and dictionary access |
| lib/data/tyndale.dart, lib/study/tyndale_text.dart, tyndale_views.dart, tool/build_tyndale.py | Tyndale study notes, book introductions and articles: data, the markup reader, the screens and the database maker |
| lib/data/prayerbook.dart, lib/prayer/, tool/build_prayerbook.py | Daily prayer and the Book of Common Prayer: data, the church-year calendar, citation reader, screens and the database maker |
| tool/build_apocrypha_greek.py, assets/greek_apocrypha.db.gz | The Greek of the Apocrypha, paired with the app's English |
| lib/data/user_data.dart | Highlights, bookmarks and notes (user.db, never replaced by updates) |
| lib/data/merge_writings.dart | Merges the bundled databases on first run |
| lib/about_screen.dart | License credits (keep up to date) |
| tool/build_db.py | Builds assets/bible.db.gz |
| tool/build_writings.py, writings.py, import_writings.py, book_info.py, book_dates.py, editor_refs.py, import_names.py | Build assets/writings.db.gz |
| tool/core_extras.py | Notes, headings and links for the Apocrypha, 1 Enoch and Jubilees |
| tool/import_study.py | Study data and the 1 Enoch and Jubilees text |
| tool/build_study.py, tool/build_map.py | Build assets/study.db.gz and assets/map.json.gz |
| docs/ | The website |
| notes/ | This handoff, plan, books, dates, crisis lines, signing and source versions |
| tool/make_site_data.py, tool/make_site_art.py | Write the website's data, fonts and icons and the README's pictures |
| test/ | tests, most against the real database |

## Commands
Flutter 3.50.1.

    flutter pub get
    flutter analyze --no-fatal-infos
    flutter test
    python3 tool/build_db.py <sources-dir>
    python3 tool/build_writings.py <writings-sources-dir> <sources-dir>
    python3 tool/build_study.py <sources-dir>
    python3 tool/build_map.py <natural-earth-dir>
    python3 tool/make_widgets.py
    python3 tool/make_widget_art.py
    python3 tool/render_widget_looks.py
    python3 tool/build_pictures.py --text <zip> --pictures <zip> --engravings <zip> --out build/pictures --assets

The second folder for build_writings.py holds `eng-web/`, `enoch/` and `jub/`. After rebuilding any bundled database, raise `BibleRepository.contentVersion`. Raise the version in `pubspec.yaml` and `appVersion` and `appBuild` in lib/app_info_screen.dart together, and add the version to CHANGELOG.md.

Android builds run in GitHub Actions as release APKs, signed with the key in the repository secrets (notes/SIGNING.md). The `android/` folder is generated there and not committed. Published versions are on the Releases page; other builds are the `gecko-bible-apk` artifact of a Build run.

## Where this differs from the plan
- Uses `sqlite3` directly, not Drift.
- Uses Flutter's own state and navigation, not Riverpod or go_router.
- Maps are drawn by the app, not with flutter_map.
- Commentary is Matthew Henry's Concise edition, plus Jamieson, Fausset and Brown.
- Verse mapping comes from OSHB `VerseMap.xml`, not STEPBible TVTMS.
- The built databases are committed, so builds need no source downloads.
- New books and their study data go in `writings.db.gz` (under 2 MB), so the 28 MB `bible.db.gz` does not need to change for them.

## Before sharing widely
- Install on a phone and try it (notes/TESTING.md). With an earlier published version installed, a new publish shows the update message.
- Choose a license (or decide to keep the code closed). The public repository has none.
- Published versions are signed with the current key (notes/SIGNING.md). Changing it later means everyone uninstalls once.
- Have someone knowledgeable read the book dates, introductions, section explanations and feeling verses.
- Test-call or re-check the crisis numbers.

## Known issues

### Not tried on a phone
- Story books, art and Offline downloads: downloading, read-aloud page turning and zooming have only been tested with stand-ins, and the new look has only been seen in screenshots made by the test tool, not on a phone. The widgets are drawn by tool/render_widget_looks.py, not seen on a phone either.
- Radio: not heard on a phone, and the live station list has not been seen (tests use a stand-in). Check playing with the screen off, calls interrupting, switching between Wi-Fi and mobile data, and which stations come up under each style.
- K-LOVE: their page has not been tried in the app's web view (tests use a stand-in). Check that it plays, keeps playing after Back, and how long it lasts with the screen off.
- Today screen, search, chapter map, call button, update check and download, map and GitHub link. Check shader, blur and motion for speed and battery.
- Home screen widgets in all three looks: checked by tests and by drawings made from the layout files, not on a phone. Check how they fit at different sizes, the midnight change, the share, another-verse and tick buttons, adding from inside the app and that taps land in the right place. Some phone makers' launchers limit widget refreshing.
- The tour, reminder, share sheet and backup files: the screens are tested, the Android side only by building it.
- Listening: playback with the screen off, lock screen and headphone buttons, calls interrupting, downloads over mobile data, and the speed of the letter lighting on a slower phone.
- The computer voices can mispronounce unusual names, and a few letter timings in hard passages may run early or late. Only John 3 and Psalm 23 were checked closely.

### Study data
- Names in the books outside the 66 are matched by spelling and can be wrong; the app says so. On the chapter map such places carry a "?".
- The chapter map shows only places with a known location.
- Footnotes were not proofread and some are only page references. Footnotes of the Apostolic Fathers and Pick's Acts of John are not included.
- 11 of the 15 Apocrypha sections, 1 Enoch, Jubilees and 43 of the 98 later writings have links; the others have none. Psalm numbering in links was not checked entry by entry.
- Jubilees: references come from the outlines in a typed copy. Obvious typing slips are corrected (tool/core_extras.py), including one chapter 6 reference; one unclear reference in chapter 41 is left out.
- Name matches that are known to be different people are excluded by hand (`NOT_THE_SAME` in tool/build_writings.py); others may remain.
- People and places in the 66 books follow STEPBible's ESV-based verse numbers; only spot-checked. The summaries are STEPBible's.
- English words cannot be tapped for the original word (no alignment data). A few Hebrew or Greek words have no number or dictionary entry.
- Grammar descriptions and commentary splitting are rule-based and only spot-checked.

### Texts
- 1 Enoch keeps Charles's own arrangement, so a few verse numbers repeat or come out of order (for example in chapters 5, 39 and 91). Not proofread against print.
- Jubilees: chapter 1 shows an opening paragraph plus 28 numbered verses, and chapters 1 and 11 have one verse fewer than their outlines count. Check against print.
- Greek verses with no English verse number are not shown: Romans 16:24, 3 John 1:15, Revelation 12:18.
- Some Apocrypha verse numbers have no text (for example Sirach 1:5).
- Where Hebrew counts a psalm title as a verse, the Hebrew title appears under English verse 1.
- Verse alignment has only been spot-checked.
- In the later writings, paragraph numbers stand in for verse numbers where the source has none. Many are one long chapter with long paragraphs.
- The later writings were checked at their first and last lines and by automated checks, not proofread throughout. Section headings are detected by rule and some may be misplaced.
- 2 Enoch has not been compared with Morfill's 1896 edition. The Platt text of Psalms of Solomon names no translator.
- The sources in notes/EXPANSION_SOURCES.md marked † are unverified and are not used in the app.

### Wording and facts that need the owner's review
- Book dates were compared with general reference pages, not reviewed by a scholar; 22 were not checked (notes/DATES.md). Genesis to Numbers now show later dates and Proverbs shows no year.
- Book introductions, canon lists, section explanations, the verses for each feeling and the study-path wording were written for this app. Canons differ within traditions (for example 2 Esdras and 4 Maccabees).
- The verses for the verse of the day were chosen for this app.
- The side-by-side list was chosen for the app; only the opening verses are checked to exist.

### Safety
- Crisis lines cover nine countries (notes/HELPLINES.md), picked from the phone's country setting. Others are pointed to findahelpline.com and local emergency services. None of the numbers has been test-called.
- Detection of danger words is simple and can miss things.

### App
- Highlights, notes and plan progress stay on the device and are lost if the app is uninstalled; save a backup first.
- Search shows the best 200 verse matches. Reading time assumes about 1,000 characters a minute.
- Reading plans were redivided in 0.9.0, so days ticked earlier may cover different chapters.
- Rebuilding the large database adds about 28 MB to Git history.
- Flutter reports that `package:flutter/material.dart` is being retired in favor of `material_ui`; migrate before upgrading Flutter.

## Repository rules
- Commits are authored as `GhostKrampus` only.
- Do not add non-commercial or GPL data without a decision from the owner.

## Open decisions
- Open or closed source, and which license.
- Signing key: keep, or replace before more people install.
- Nag Hammadi texts: link out or seek permission. 4 Baruch: accept a non-commercial license or leave out.
- Shortcuts, share-in and quick tile (1.1.0): android_res/xml/shortcuts.xml (static shortcuts, extra `gecko.open` = resume / today / search), android_kotlin/VerseTile.kt (`VerseTileService`, today's verse from what the app last handed the widgets, `Widgets.verse`), and an ACTION_SEND text/plain filter; `MainActivity.takeTarget` turns shared words into `{open: shared, text}`. The manifest lines are added in .github/workflows/build.yml. Dart: `WidgetOpen.search` and `WidgetOpen.shared` (lib/home_widgets/home_widgets.dart); the shell opens the first reference `findRefs` finds (lib/study/sermons_screen.dart), or `SearchScreen(initial:)` with the words. Labels in android_res/values*/brand_shortcuts.xml in all six languages. Tests in test/home_widgets_test.dart. Kotlin is only compiled by the build.
- Easy reading (1.1.0): `Settings.widerLetters` (letter and word spacing from `readingRoom()` in lib/reading_font.dart, used by VerseTile) and `Settings.readingRuler` (a `Listener` around the reader page moves `_rulerAt`; `_RulerPainter` dims above and below a band one line high). `Settings.maxTextSize` is 40. Same word lit: `LivingPanel.onLight` hands the reader the other verses of the chapter using the chosen word (`study.occurrences(strong)`); the reader keeps them in `_lit` with the verse they were found for, and `VerseTile.lit` outlines them. Tests in test/widget_test.dart.
- Lock my notes (1.1.0): `Settings.lockNotes`; lib/device/note_lock.dart (`NoteLock.open`, closed by the shell when the app is paused or hidden, but not while the phone itself is asking; `NoteGate` wraps MarksScreen, PrayerJournalScreen and the SermonsScreen list; Yours hides note text in Marked lately while locked). android_kotlin/NoteLock.kt asks through the framework BiometricPrompt (biometric or screen lock, Android 10+) or KeyguardManager's confirm screen (older), via `canLock` / `unlock` on the `gecko/device` channel; USE_BIOMETRIC is added in build.yml. With no Device (tests, no phone) nothing is locked. Tests in test/note_lock_test.dart.
- Follow a theme (1.1.0): `themeSteps()` and `stepVerses()` in lib/data/topics.dart (every passage of a topic once, in book order, neighbouring verses joined; same rules as web/src/lib/theme.ts). `ThemeFollowScreen` in lib/study/topics_screen.dart, opened from a card at the top of a topic; position in `Settings.themeStep(id)`. Tests in test/topics_test.dart.
- Study packs (1.1.0): lib/study/study_packs.dart (`studyPacks`, `startPack`, `StudyPacksScreen`, `StudyPackScreen`; band 'packs' in StudyHome and the Learn room). A pack's plan is an own plan `own.pack-<id>` (one chapter a day), its verses go into memory, its theme opens `ThemeFollowScreen`. `planScreen()` in lib/plans_screen.dart opens one plan from elsewhere. The packs must match web/src/lib/packs.ts; test/study_packs_test.dart checks ids, topics and verses against it.
- Sermon mode (1.1.0): lib/study/sermon_presenter.dart (`sermonParagraphs`, `sermonSlides` as web/src/lib/sermons.ts makes them, `SermonPresenterScreen`: black, immersive, tap sides or arrow keys, Notes shown / Verses only). Opened from the cast button in `SermonEditor`. Pray for this: `prayFor()` in lib/prayer/prayer_journal_screen.dart, a button under each paragraph in Read with verses. Your year lists `YearInBible.answeredPrayers`. Tests in test/sermon_mode_test.dart.
- Same word across the Bible (1.1.0): `LivingPanel` draws a `WordHeat` strip under the chosen word (counts in `spread`, tap a chapter to go there). `wordPlaces()` in lib/study/word_screen.dart (places on the map named in the verses using a word, 3,000 verses sampled evenly for common words); `WordScreen` shows them as chips opening `NameScreen`. Tests in test/word_spread_test.dart.
- Offline everything (1.1.0): the Everything at once card at the top of `OfflineScreen` (lib/offline/offline_screen.dart, `_all`, `_still`, `_everything`): both picture sets and the chosen voice's books (`Settings.voice`, job id `<voice>:everything`), sizes from assets/voice_sizes.json (people only; computer voices say a gigabyte or more). Tests in test/offline_everything_test.dart.
- Letters course (1.1.0): lib/study/letter_course.dart (`LetterCourseScreen`, from Learn Hebrew and Greek). The letter is drawn once with `toImageSync` to find points inside it (every 4 px); `letterCoverage()` counts those within 13 px of a stroke, and 60% is "well traced" (Next works either way). `letterChoices()` matches web/src/lib/letters.ts exactly (a fixed seed per letter, low 31 bits). Progress in `Settings.lettersMet(hebrew)`. Tests in test/letter_course_test.dart.

### Today and reader in five languages (1.1.0)
- Today, Daily Light, the reader, display sheet, book picker, verse bar (lib/study/mark_bar.dart) and study panel (lib/study/living_panel.dart) go through t().
- Texts with numbers use `fill(t('Day {n} of {all}'), {...})` (lib/i18n/i18n.dart). The same English used two ways takes a context before a bar, `t('chapter|Read')`; English shows the part after the bar.
- test/i18n_test.dart now also finds `t('…',)` with the trailing comma dart format adds to long texts, which uncovered a few sync and word texts that had been missed. Keep t() keys on one line and free of `\n` (put line breaks outside t()).
- Still English in the app: the deeper Explore pages (study, learn, prayer, maps and so on), Bible and study text.

### Listen in the car, Android Auto (1.1.0)
- android_kotlin/Car.kt: `CarService` (MediaBrowserService) hands Android Auto the playback MediaSession from Playback.kt and lists what the app last sent (kept in SharedPreferences `gecko_car`). build.yml adds the exported service and `com.google.android.gms.car.application` meta-data; android_res/xml/automotive_app_desc.xml says `media`.
- lib/voice/car.dart: `carItems` (Continue reading aloud, Today's reading, kept and last radio stations), `playFromCar`, `CarMenu` (sends only on change). The shell sends it after the first frame and on every settings or notes change; choosing an item comes back as audio channel method `car`.
- If the app is not running when something is chosen in the car, the session shows "Open Branded 4 Life on your phone first." (translated text sent with the list). Starting Flutter headless from the car was left out.
- Sideloaded apps only show in Android Auto with Unknown sources on (Android Auto settings, tap Version ten times, Developer settings).
- Tests: two in test/radio_test.dart. The Kotlin side is only checked by the Android build.
