# Books: what is in and what is missing

232 books: 39 Old Testament, 27 New Testament, 15 Apocrypha, 1 Enoch, Jubilees and the 149 below.

## New Testament-era writings in the app

### Apostolic Fathers (15)
- 1 Clement
- 2 Clement
- Ignatius to the Ephesians
- Ignatius to the Magnesians
- Ignatius to the Trallians
- Ignatius to the Romans
- Ignatius to the Philadelphians
- Ignatius to the Smyrnaeans
- Ignatius to Polycarp
- Polycarp to the Philippians
- Martyrdom of Polycarp
- Didache
- Epistle of Barnabas
- Shepherd of Hermas
- Epistle to Diognetus

### Sayings & Gnostic (12)
- Gospel of Thomas
- Gospel of Mary
- Gospel of Philip
- Gospel of Truth
- Gospel of Judas
- Secret Book of James
- The Stranger's Book
- Gospel of Peter
- Egerton Gospel
- Sayings of Jesus (P.Oxy. 5575)
- Secret Gospel of Mark
- Pistis Sophia

### Infancy & Mary (10)
- Protevangelium of James
- Gospel of Pseudo-Matthew
- Nativity of Mary
- History of Joseph the Carpenter
- Infancy Gospel of Thomas (Greek A)
- Infancy Gospel of Thomas (Greek B)
- Infancy Gospel of Thomas (Latin)
- Arabic Infancy Gospel
- John on the Falling Asleep of Mary
- The Passing of Mary

### Passion & Pilate (12)
- Acts of Pilate (Greek A)
- Acts of Pilate (Greek B)
- Descent into Hell (Greek)
- Gospel of Nicodemus (Latin)
- Descent into Hell (Latin)
- Letter of Pilate to Claudius
- Report of Pilate (first form)
- Report of Pilate (second form)
- Giving Up of Pontius Pilate
- Death of Pilate
- Narrative of Joseph of Arimathea
- Avenging of the Saviour

### Acts (17)
- Acts of Peter and Paul
- Acts of Paul and Thecla
- Acts of Barnabas
- Acts of Philip
- Acts and Martyrdom of Andrew
- Acts of Andrew and Matthias
- Acts of Peter and Andrew
- Acts and Martyrdom of Matthew
- Acts of Thomas
- Consummation of Thomas
- Martyrdom of Bartholomew
- Acts of Thaddaeus
- Acts of John (later form)
- Acts of Xanthippe and Polyxena
- Teaching of Addai
- Teaching of the Apostles (Syriac)
- Acts of Peter

### Letters (3)
- Laodiceans
- Paul and Seneca
- Christ and Abgar

### Apocalypses (14)
- Apocalypse of Peter
- Revelation of Paul
- Vision of Paul (Latin)
- Testament of Abraham (longer)
- Testament of Abraham (shorter)
- Narrative of Zosimus
- Revelation of Moses
- Revelation of Esdras
- Revelation of John the Theologian
- Apocalypse of the Virgin
- Apocalypse of Sedrach
- Apocalypse of Abraham
- 2 Baruch (Syriac Apocalypse)
- Ascension of Isaiah

Some of these are late antique or medieval, and Testament of Abraham is Jewish in origin. Several are
included in more than one form.

### Added in 0.25.0 from scans and typed pages (5 entries)
- Apocalypse of Abraham (Box 1918, from the Marquette PDF), 2 Baruch (Charles 1918, read from a scan and corrected by hand),
  Ascension of Isaiah (Charles 1900, typed), Acts of Peter (James 1924, typed), Pistis Sophia (Horner 1924, Project Gutenberg)
- The parsers are in tool/import_scans.py, the fix tables in tool/scan_fixes.py, and tool/check_scans.py lists the words
  the app's own text never uses so a misreading shows up. Sources and checksums are in SOURCES.lock.md.

### Added in 0.28.0 from the owner's files (14 entries)
- The twelve Testaments of the Twelve Patriarchs (Charles 1908, as reprinted 1917), 3 Enoch (Odeberg 1928) and the
  Acts of Andrew, Gregory of Tours's summary with the quoted pieces and the Martyrdom (James 1924). Read from
  the scans and the typed copy the owner supplied; checksums and licence reasoning are in SOURCES.lock.md.

### Added in 0.32.0 (32 entries)
- Josephus in William Whiston's English (1737), from Project Gutenberg: Antiquities of the Jews (preface and 20 books),
  Jewish War (preface and 7 books), Against Apion (2 books) and the Life. Each book of Josephus is one book of the
  library, numbered as he numbered it (book, chapter, section). Whiston's notes are kept. Sources and checksums
  are in SOURCES.lock.md.

### Added from the source report (20 entries)
- Epistle of the Apostles, 3 Corinthians, Acts of John
- Gospel of the Hebrews, Gospel of the Ebionites (fragments only; the Nazarene quotations are within Hebrews)
- 2 Enoch, Psalms of Solomon, Odes of Solomon
- Sibylline Oracles, Books 1-8 and 11-14

## Not in the app

### Waiting
- 4 Baruch: the translation found is limited to non-commercial use
- Meqabyan 1-3: the only English text found is a 2015 blog translation with no licence. Waits for a file, the
  translator's name and written permission from the owner.
- Dead Sea Scrolls translations (Vermes, Martínez) and the Swete Septuagint: waiting for documented permission
  (Swete is public domain but needs Greek text work and a versification map).
- The full second-century Acts of Andrew is lost; the app has Gregory's summary and the quoted pieces (James 1924).

### Probably only in copyrighted translations (not verified one by one)
- Other Nag Hammadi works, for example the Apocryphon of John, Coptic Gospel of the Egyptians,
  Coptic Apocalypse of Peter, Apocalypse of Adam

### Lost, surviving only as quotations or names
- Gospels of the Hebrews, Ebionites and Nazarenes; Greek Gospel of the Egyptians; Gospel of Matthias

### Left out on purpose
- Tatian's Diatessaron (a harmony of the four gospels, not a separate book)
- The "Q" gospel (a modern reconstruction)

No list of this literature can be complete: scholars do not agree on where it ends.
