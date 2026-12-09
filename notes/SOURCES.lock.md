# Exact inputs for assets/bible.db.gz (content version 1)

Downloaded 2026-12-04. eBible and OpenBible files change over time; the checksums show which copy was used.

| Folder | From | Version |
|---|---|---|
| engbsb/ | https://ebible.org/Scriptures/engbsb_usfm.zip | sha256 75ca91d5a5c69ca4cbdeabdb03ea1a458db20cf3966abe15d86df086acf7fbc4 |
| eng-web/ | https://ebible.org/Scriptures/eng-web_usfm.zip | sha256 9d0fc1372e34140da9fad77175fd3da69adee997f5f6c21b5db3e74811625966 |
| xref/ | https://a.openbible.info/data/cross-references.zip | sha256 bae14b4b409c00551173115e44c0376611739849a74f3837517a7792ec7141d9 |
| morphhb/ | https://github.com/openscriptures/morphhb | commit db6c5c9b46b8f39346f10915ddb1a70dcd429901 |
| SBLGNT/ | https://github.com/LogosBible/SBLGNT | commit d7f35adca9ec410e1d1499c63b4dd989d76c8d4d |

## Added for content version 2

| Input | From | Version |
|---|---|---|
| STEPBible-Data/ | https://github.com/STEPBible/STEPBible-Data | commit 5de0a47f35f0fc13dfe1430d104e5db8a4285f9c |
| enoch/pg77935.txt | https://www.gutenberg.org/ebooks/77935 | sha256 10d325355a810badf67bbbd1fe6bda77dc6e294eae78c2f6c69290188af45b14 |
| jub/1.htm to 50.htm | https://www.ccel.org/c/charles/otpseudepig/jubilee/ | sha256 of all, in order: 75575b60b784a177c7adef5aa1b2732673a6ea32a53764b09b986806014cef0b |
| mhcc/ | https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/MHCC.zip | sha256 40b34614679d03251b333ef875cd716882b63cea3a6519f9e3cfa09c6a020c5b |
| easton/ | https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/Easton.zip | sha256 f6dd054554764e2e97d5d189a697eb26039054578a9ccf98ce668ab810341c6e |

## writings.db.gz (content version 3)

Downloaded 2026-12-04. Folder names are those `tool/build_writings.py` reads. The parsers use line numbers in the CCEL and Gutenberg files, so use these exact copies.

| File | From | sha256 |
|---|---|---|
| anf/anf08.txt | https://www.ccel.org/ccel/s/schaff/anf08/cache/anf08.txt | fc3df54906137039ef2371aa9cf0fb774712d8ad0fd8f08b494cf5bf90817584 |
| anf/anf09.txt | https://www.ccel.org/ccel/s/schaff/anf09/cache/anf09.txt | 3861096b158e12bc13f4516baac913cbd3d921c607862a7eace4f0257b3aefa5 |
| anf/lightfoot.txt | https://www.ccel.org/ccel/l/lightfoot/fathers/cache/fathers.txt | 8f0743c5ce6d0b51c1c50d85ac4aa603d5adffd3a918eae4bf23b27878acda51 |
| gnet/egerton.html | https://www.gospels.net/egerton | 28d9e2798af1eb60d1c61d495c8b9ea5e1cc159cd74e140fa76fd8d6ad173f47 |
| gnet/james.html | https://www.gospels.net/james | f47d9ef9005143b0a273c35cd9ff0ccb38dfedff8d932e2dcce4298587fe8bd0 |
| gnet/judas.html | https://www.gospels.net/judas | 8ad5f3619236d250e6dd850d6a49bce22c41b14649aea60d24f137c6468be929 |
| gnet/mary.html | https://www.gospels.net/mary | 253a797e02f6c4908d83a648848caa9e2c3897219ea558c1c5e87f6c400b1d80 |
| gnet/peter.html | https://www.gospels.net/peter | fff936b3a9c16ab6098457b1b69c007717e87b987a50599d14ca2651a7583015 |
| gnet/philip.html | https://www.gospels.net/philip | 104eb5ba4fe6ff0ba969c6e8499a5ecbe4b85aceaa027837cebfc05eae3745ad |
| gnet/sayings-of-jesus-poxy-5575.html | https://www.gospels.net/sayings-of-jesus-poxy-5575 | 2fe67ed842c3e1682767b1a476ea2367f9ea8bf5ac0dc35c88df989e1044e4c6 |
| gnet/secret-gospel-of-mark.html | https://www.gospels.net/secret-gospel-of-mark | 97d60b2550ddab068b03d819cab2d7e880bb18dfb69ccbf8d3a43ae61ed60003 |
| gnet/stranger.html | https://www.gospels.net/stranger | e62fd55a33e887f7b597a124fa2ccea244c7644545ba14217c8b68be71ef1bbf |
| gnet/thomas.html | https://www.gospels.net/thomas | c8a630d78fac1710d99c7023f3b6355986f6e3d9ed17c906b46477670ad5881e |
| gnet/truth.html | https://www.gospels.net/truth | 7b32b17a2d79e54cef61cf557d10a66384757cba9cbf2acf4e6dd9f2f6391a76 |
| hone/pg6516.txt | https://www.gutenberg.org/cache/epub/6516/pg6516.txt | 7cc1c7cdde2998af6f966c80b4690a569414bdf5b038bb18ce770657dec64202 |

## Added for content version 4

Downloaded 2026-12-04. `ws/` files are saved Wikisource API responses (revision id inside each).

| File | From | sha256 |
|---|---|---|
| ws/3cor.json | https://en.wikisource.org/?oldid=12556373 | 6fc31d1ce5570a170e65028922108a231f874ecf1c5c9a64a8fa083d9bc6a97c |
| ws/enoch2b.json | https://en.wikisource.org/?oldid=15868530 | 4946e9282303422f54d31710e07abf540f5f2456d8728557b42ada5af0b04eb6 |
| ws/epistle.json | https://en.wikisource.org/?oldid=12255335 | 70457a20590cc2e13d3d4e4a459bbc43141794a973d0708d42fd25d723bc5668 |
| ws/fragments.json | https://en.wikisource.org/?oldid=14875557 | 0640d7ad39e96b6a8059e64d2966b0ea71a550b9db72070ad06fde307264cb0b |
| ws/john.json | https://en.wikisource.org/?oldid=9931905 | 4156b2871e31f33ba19fc4a557aeae517245fb3f901c520556a0e68844664a5c |
| ws/odes-zinner.json | https://othergospels.com/odes/zinner.json | 67ffa99a4641dd9cc49845b99f5bf018be2f23fe3dd42bc1cc4dd66c74844283 |
| ws/psalms.json | https://en.wikisource.org/?oldid=11365313 | 818bd383de3846792bce92fa503bba71e80cb3069f2a3910ec65f83cd1397012 |
| ws/sib01.json | https://en.wikisource.org/?oldid=15645267 | 8f5b220e1c75a33f735a1c35759d7a33aff533f5e2f31a083e84785ac0cfe409 |
| ws/sib02.json | https://en.wikisource.org/?oldid=15645739 | a1faf5c7efbaba92212ca7895d061629fcc81725a0b32c0aed365aac4633ae8f |
| ws/sib03.json | https://en.wikisource.org/?oldid=15646645 | 5ad5f7a9be6b9222a3a80b97a8f437f8d60edac0ad927a64ea6a76d3d0813a68 |
| ws/sib04.json | https://en.wikisource.org/?oldid=15646740 | e24bef3db04bfbd50b6460f92b196650fcfb03d76a7bef8070483a29e9b6ef3d |
| ws/sib05.json | https://en.wikisource.org/?oldid=15646998 | a879b1954a08bcabd14086d0f852229089802a8164ff47016a6cd8b4c3263e28 |
| ws/sib06.json | https://en.wikisource.org/?oldid=15645284 | 3fb7b29d176f6659d36db58cb68f6c912735651d9944ab240d645bfb03fcd1fb |
| ws/sib07.json | https://en.wikisource.org/?oldid=15647272 | 5c259d17d7c775603980e3da573fac0205841f1063fa65e22fc277eaaa1efb3e |
| ws/sib08.json | https://en.wikisource.org/?oldid=15648390 | 4d11ba2c8b4aa49579f6acd439014305cafd9594925150141b69cc8e3656630d |
| ws/sib11.json | https://en.wikisource.org/?oldid=15648519 | e67b8c7e89f9be36e358d7bcee3107195fa20f1b8117247919aef2dd115871a9 |
| ws/sib12.json | https://en.wikisource.org/?oldid=15648748 | ef8ba4ea8fa592ddc594f14ba0c414bf072b939ce3b8ccbfe6869418f9e0554a |
| ws/sib13.json | https://en.wikisource.org/?oldid=15648844 | e6409dd2fa44063168283210eecb8484a7d6a4f1360a7145ad12674558610f2f |
| ws/sib14.json | https://en.wikisource.org/?oldid=15649014 | 8c672f972644b26137691a3b645d4d6c198dab7bfd7e642c48e0097ecb478555 |

## Added for content version 5

STEPBible-Data commit `5de0a47f35f0fc13dfe1430d104e5db8a4285f9c`, copied to `tipnr/` in the sources folder: `Proper Nouns/TIPNR - Translators Individualised Proper Names with all References - STEPBible.org CC BY.txt`, sha256 `d595b9163d32a400bb0ef96b27a6de58335a63da840b82531fe9f5e1d16a318c`.

## translations.db.gz

Downloaded 2026-12-05 with the owner's go-ahead. Folder names are those `tool/build_translations.py` reads. eBible lists both as public domain; in the United Kingdom the right to print the King James belongs to the Crown's patentees.

| Folder | From | sha256 of the zip |
|---|---|---|
| eng-kjv2006/ | https://ebible.org/Scriptures/eng-kjv2006_usfm.zip | b6faa67117ccaba49df9e7df224a553f11758ae7c5d58f0f7979e2b73ac4480b |
| eng-asv/ | https://ebible.org/Scriptures/eng-asv_usfm.zip | 00b7b6c76cb1eb67b22ca51bd5ac13c2df526c13e1c38e78b862a7a2367f7071 |

### Added for translations version 2 (content in 0.33.0)

Downloaded 2026-12-08 from eBible, each listed there as public domain (translators: Reina and Valera; Luther; Louis Segond; the Bible Society in Italy's revision of Diodati, published 1927; William Cadman). The five are held to the main text's verse numbers by `aligned` in `tool/build_translations.py`: a Psalm numbered with its title as verse 1 (or 1 and 2) is moved back to English numbering, and a chapter that still does not match is left out (Spanish 12 chapters, French 44, the others none). The English two are unchanged: eBible regenerates its zips, so the two English checksums above differ from a fresh download, but the rows built from them are identical.

| Folder | From | sha256 of the zip |
|---|---|---|
| spaRV1909/ | https://ebible.org/Scriptures/spaRV1909_usfm.zip | 25da82e20aafba5a1c4e7bc3ab4805e098a72fcbe2ded4c05dc17539c9e7dfc1 |
| deu1912/ | https://ebible.org/Scriptures/deu1912_usfm.zip | 997fd53b2730a873d13f441730784bbac8d70d49ef4acf75d4c1cbefa613668b |
| fraLSG/ | https://ebible.org/Scriptures/fraLSG_usfm.zip | 8099c448e9595dca7271ac6ec808bd19156b5a31e252bf753293a0e5d4ac1f3e |
| ita1927/ | https://ebible.org/Scriptures/ita1927_usfm.zip | 88d745322dee1a05796749f4da3821fed9ec8aa739d2b657569fd62d5e2075aa |
| vie1934/ | https://ebible.org/Scriptures/vie1934_usfm.zip | 54cb1cb46ec9bce7b86506ac151014da488303e1d5ee0bf84b4482a2b58e7fc2 |

Looked at and not added: Russian Synodal and the Latin Vulgate (their Psalms are numbered as the Septuagint's, so most Psalms would sit under the wrong verses), Arabic, Chinese and Korean (right-to-left and wide-script layout needs checking on a phone first), and a Portuguese draft that eBible still marks as under review. The app's own screens stay in English.

## Held back in the United Kingdom

Only the King James, "for now while permission is sought" (owner's decision, 2026-12-05). Its rights there are vested in the Crown, and Cambridge University Press administers them as patentee ([Cambridge notice](https://assets.cambridge.org/97805211/63347/copyright/9780521163347_copyright_info.pdf)); ask its Permissions Manager. The list is `ukHeldTranslations` in `lib/data/region.dart`. The lock hides it in the app; the text is still inside the app file and in this repository.

Not held, also by the owner's decision, though worth knowing:

- TAB1, TAB2, AXANT and ZOSIM were translated by W. A. Craigie, who died 2 September 1957 ([Britannica](https://www.britannica.com/biography/William-Alexander-Craigie)), so they are in United Kingdom copyright until 31 December 2027 ([GOV.UK](https://www.gov.uk/government/publications/copyright-notice-duration-of-copyright-term/copyright-notice-duration-of-copyright-term)).
- APPET, VPAUL, APVIR and APSED were translated by Andrew Rutherfurd, whose date of death has not been found.

## Story books and art (the "pictures-1" release)

Downloaded 2026-12-05 with the owner's go-ahead. `tool/build_pictures.py` reads them.

| File | From | sha256 |
|---|---|---|
| en_obs.zip | https://git.door43.org/unfoldingWord/en_obs/archive/6775f1f203c3ff0e27569ecca69540ab92b4496f.zip | the 50 story files in order: 196765c9ed7ad6963fe2dfe4b1bf4519d3797ba40c687e923dc204feb856ebd5 |
| obs-images-2160px.zip | https://cdn.door43.org/obs/jpg/obs-images-2160px.zip | 5fcc601917d2ca2a2c3065dad49d50171be073178afc9352fdb0c368c24771b4 |
| pg8710-h.zip | https://www.gutenberg.org/cache/epub/8710/pg8710-h.zip | 8579a8bffbdfde36e662cacbad86e5cbb5eae0eb3d73b1acb1425e31c4b9d444 |

Open Bible Stories: the words are CC BY-SA 4.0 and the pictures, © Sweet Publishing, CC BY-SA 3.0. "unfoldingWord® Open Bible Stories" is a trademark, so anything that carries the name must keep the words unchanged; ours are copied exactly and the pictures are only made smaller. The Doré engravings are public domain; their contrast is stretched.

The story words are checked file by file, because the zip around them is made afresh on each download. The release is made once, by the publish run, and is not remade: delete it to make it again.

## Topics and reading guides (content added in 0.19.2)

Downloaded in `dl/` on 2026-12-05. Read by tool/build_topics.py, tool/build_mccheyne.py and tool/build_daily.py.

| Folder | From | Version |
|---|---|---|
| nave/ | CrossWire, the Nave module (zLD, TEI), public domain: https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/Nave.zip | sha256 52d9b7cde04c2abb5187ae804bcb97d93c7344a1358539f50ebc178ac0c945f0 |
| mccheyne/ | David F. Haslam's table of M'Cheyne's calendar, January 2000 (mccheyne.pdf); read with pdftotext | sha256 d4b13dfc46c5fc6f76a6fc598cd294ca61030951ef88e6ee36fc04b1cca7335b |
| daily-light/ | Christian Classics Ethereal Library's copy of Daily Light on the Daily Path (dlvol1.htm and dlvol2.htm, in the Windows-1252 character set) | dlvol1.htm sha256 a6ff35d590d316c8e879e6b5a196b4d9a704c5db94c186b4a5bca43b95a23ef3; dlvol2.htm sha256 d3fc95a4e572a9d50d88eef590bf2bc957466c836d914071841330bd249d0977 |

Slips in the sources, and what the tools do about them:
- Nave: 49 references where the link finder took a digit of the next book ("Micah 2" then "Ch 34:20" for 2 Chronicles 34:20) are put back together; "2Co" read as Colossians is turned back to 2 Corinthians; five passages that name verses the text does not have (Exodus 3:29, Mark 18:42-43, 1 Chronicles 22:27 and 30) are left out. 708 of the 4,368 "See" links name topics Nave does not have; they are shown as plain words.
- M'Cheyne: the table has "2 Corinthians 1" on 6 March where 5 belongs, and spells Philippians "Phillipians". Both are mended. Where it gives part of a chapter, the whole chapter is kept.
- Daily Light: the header of 9 September (morning) says evening; the readings are taken in order, so it is put right. Words the book broke across a line with a hyphen are joined where the King James Version has the joined word (194 of them). "Co1." is read as "Col.", and "l:13" as "1:13".

## Greek of the Apocrypha, study notes and the prayer book (content added in 0.23.0)

Downloaded in `dl/` on 2026-12-05 to 2026-12-07. Read by tool/build_apocrypha_greek.py, tool/build_tyndale.py and tool/build_prayerbook.py.

| Folder | From | Version |
|---|---|---|
| grcbrent/ | https://ebible.org/Scriptures/grcbrent_usfm.zip, the Greek Septuagint compiled by Sir Lancelot C. L. Brenton, public domain | sha256 9de434f4922f85a475276e4754f6d114dee0f3bf5323d90dcd559a1f8286e9a4 |
| eng-Brenton/ | https://ebible.org/Scriptures/eng-Brenton_usfm.zip, Brenton's English, public domain | sha256 19ea0ae9e48118d60b9d4e352df737d33de7694c069111eda18906a11895ed1c |
| tyndale/ | Tyndale Open Study Notes, tyndale_open-studynotes.zip, from tyndaleopenresources.com (Copyright 2022 Tyndale House Publishers, CC BY-SA 4.0) | sha256 7b4d5ae088449d5a6925170c4b89b978acee2f78f73dc6b8a278fa948a7e8498 |
| bcp-source/ | https://github.com/bcponline/BCP-Source, the print-layout pages of the Book of Common Prayer (1979) behind bcponline.org; the repository states no licence, the text is the 1979 book (public domain, as the prayer book credit says); only the words are used, none of its markup, styles or images | git commit 915677b32f528025e4aca54647f6870f77741ad2 |
| vittv-bcp/ | https://github.com/Vittv/bcp (MIT), the structured Book of Common Prayer (1979) and the Daily Office lectionary tables of Reuben L. Lillie's https://github.com/reubenlillie/daily-office (MIT) | git commit 19448d416167e97b90c83b4366d6cddf5da1eae0 |

Notes:
- Tyndale is adapted (formatting only) and its credit must stay wherever the notes, introductions or articles show: "Adapted from Tyndale Open Study Notes. The original work by Tyndale House Publishers is available for free at tyndaleopenresources.com. © 2022 Tyndale House Publishers, CC BY-SA 4.0." The adapted notes are shared under the same licence.
- The prayer book credit is `prayerBookCredit` in lib/data/prayerbook.dart. The MIT licence texts are in the clone (LICENSE and public/licenses/THIRD-PARTY-NOTICES.txt) and should be kept with any copy of the data.
- The clone `bcp-source/` is read by tool/bcp_print.py and tool/bcp_services.py (0.27.0) for the prayers, catechism, pastoral offices, baptism, eucharist, special days and episcopal services. Its pages have slips that the reader repairs (see HANDOFF.md, "New in 0.27.0").
- Brenton's Greek and English are numbered his own way; build_apocrypha_greek.py pairs them with the app's WEB English by number or by meaning and writes what it left out to its report.
- Checked: every date from December 2024 to 2032 resolves to readings and a collect, and every reading appointed from 2026 to 2028 was found in the app's Bible text.

## Five more books (content added in 0.25.0)

Downloaded in `dl/src/scans/` on 2026-12-07. Read by tool/build_writings.py through the parsers in tool/import_scans.py (fixes in tool/scan_fixes.py; tool/check_scans.py lists words to check). All are US public domain (translators and print years below); none is bundled as a file in the repository, only the book text built from it.

| File | From | Used for | sha256 |
|---|---|---|---|
| scans/maqom_box.pdf | https://www.marquette.edu/maqom/box.pdf, G. H. Box with J. I. Landsman, The Apocalypse of Abraham (SPCK, 1918) | APABR (text layer of pages 21-54, footnotes separated by type size) | c0fe804dc0cc660df920383a10a9c4354f395b1543ea4f90671b0f8568df67a6 |
| scans/baruch_djvu.txt | https://archive.org/details/apocalypseofbaru00char, R. H. Charles, The Apocalypse of Baruch (SPCK, 1918), the page's plain-text (OCR) file | 2BAR (OCR, cleaned and corrected by hand) | 6d737bf36cee50419174d5f0ff53066ee7c95086c34c8ca47e77335764d484e8 |
| scans/ecw_ascension.html | https://www.earlychristianwritings.com/text/ascension.html, R. H. Charles, The Ascension of Isaiah (1900), typed | ASCIS | 9cc07d5732bc0b31371d37440761eacb85ee41369744a334da13937426bd6435 |
| scans/actspeter_lines.txt | https://www.earlychristianwritings.com/text/actspeter.html, M. R. James, The Apocryphal New Testament (Oxford, 1924), typed; saved as plain lines | APETE | ad42cd7c920ea7c4595de826eb5f2160b20e367670d15176ccb9fe95fb23a6ec |
| scans/pistis_pg76266.txt | https://www.gutenberg.org/ebooks/76266, G. Horner's literal translation with an introduction by F. Legge (SPCK, 1924) | PISTI | 9c0b7cda25cce5f1cdd6c35147809440308a2faa2523471b4198879411f334e9 |

Notes:
- All five were first printed in 1924 or earlier, so they are public domain in the United States. For the United Kingdom, the translators' death years (Charles, James, Box and Horner all in the early 1930s, as far as I know; not looked up one by one) are well inside the life-plus-70 limit, but J. I. Landsman, who assisted Box, has no date found. The owner has chosen to hold back only the King James in the UK, so this is recorded rather than acted on.
- Early Christian Writings' typed copies are mechanical transcriptions of public-domain translations, and the site's own page for the Ascension is Charles 1900, not his 1917 wording; the introduction says so.
- Tried and not used: Wesley Center's Baruch (an edited adaptation), pseudepigrapha.com's Abraham (translator not stated), Early Journal of Wesleyan pages for 2 Baruch and the Ascension (no text).
- Slips fixed by hand are listed in tool/scan_fixes.py. Words the app's own text never uses were read one by one; what is left is names, archaic endings and incantations. The Pistis Sophia keeps the Coptic names and magic words as Horner prints them.

## Fourteen more books (content added in 0.28.0)

Supplied by the project owner as uploaded files on 2026-12-08 and kept in `dl/src/scans/`; nothing for these books was fetched from other websites. Read by tool/build_writings.py through the parsers in tool/import_scans.py (fixes in tool/scan_fixes.py and tool/andrew_fixes.py; tool/check_scans.py lists words to check).

| File | What it is | Used for | sha256 |
|---|---|---|---|
| scans/testaments_charles1917.pdf | The Testaments of the Twelve Patriarchs, translated by R. H. Charles (1908), as reprinted in Oesterley and Box's Translations of Early Documents (SPCK, 1917); a scan of the printed book | the twelve Testaments (source of the next file) | e21e9fb09968eb6c7229959a411ecf3829e21c17043ad6455aa9710ad0f1de52 |
| scans/testaments_raw.txt | The scan's own text layer, saved as plain lines | TREU to TBEN | 7fa660ed866e2c42453021a003b1126089e80ece4e847b21fbf3ac62cd942603 |
| scans/enoch3_odeberg.pdf | 3 Enoch or the Hebrew Book of Enoch, translated by Hugo Odeberg (Cambridge University Press, 1928) | source of the next file | 64bd7c23bb39d2a58d0196a65cd80fdaacb724d788136d5b2a20b4aad55b740d |
| scans/enoch3_raw.txt | A typed copy of Odeberg's translation, saved as plain lines | ENOC3 | 66b15cdc4ea8b86204f5080a1d2eb76be89de2d61ca9c0033d62e718b15fd522 |
| scans/andrew_james.pdf | The Acts of Andrew (Gregory's summary, the quoted pieces, the Greek fragment and the Martyrdom) from M. R. James, The Apocryphal New Testament (Oxford, 1924); a scan of the printed pages | AANDJ (read by word position, with `pdftotext -bbox-layout`) | 8db9deb74faea60cdf3dc384259e68bdd6fa6028e3806d9dbfd353f472a34ab6 |
| scans/andrew_raw.txt | The scan's own text, for reference only (the parser reads the PDF) | not used by the build | 595d84d08a2c68ce09366c253f889b8ae320f94356b0f3381e813240621c4dcb |

Notes:
- Charles died in 1931 and James in 1936, so their translations are public domain in the United States and the United Kingdom. Odeberg's translation was published in 1928 (public domain in the United States since 2024), but he died in 1973, so it stays in copyright in the United Kingdom until the end of 2043. The app does not hide books by region; see HANDOFF.md.
- The Testaments follow Charles's manuscript a, or c where a is missing (the editors' preface says so); the parallel columns, notes and introduction are left out.
- A second typed copy of Odeberg's text was glimpsed on other websites while checking three words; it was not used and nothing from it was kept, because the owner asked for no outside links. The three words (hot flames, finger, juniper) also follow from the page itself.
- The Acts of Andrew was also cross-checked against two independent Tesseract readings of the page images, rendered locally from the supplied PDF; 350 phrase fixes were accepted only where both readings agreed and the replacement is a word the app's text already uses. Names and daggers were checked by eye against cropped page images.
- Meqabyan 1 to 3: a 2015 blog translation was offered, but it has no licence and a translator known only by initials; it is not in the app. Vermes and Martínez (Dead Sea Scrolls translations) and high-resolution scroll images are also not in the app until the owner documents permission.
- Slips fixed by hand are in tool/scan_fixes.py. Words the app's own text never uses were read one by one; what is left is names, Hebrew and Aramaic words, and archaic spellings kept as printed.

## Search by meaning (content added in 0.33.0)

Downloaded 2026-12-08 from Hugging Face into `dl/src/potion/` (the folder `tool/build_meaning.py` reads as `potion/`). Files are kept as downloaded.

| File | From | sha256 |
|---|---|---|
| potion/config.json | https://huggingface.co/minishlab/potion-base-8M/resolve/main/config.json | 2a6ac0e9aaa356a68a5688070db78fc3a464fefe85d2f06a1905ce3718687553 |
| potion/model.safetensors | https://huggingface.co/minishlab/potion-base-8M/resolve/main/model.safetensors | f65d0f325faadc1e121c319e2faa41170d3fa07d8c89abd48ca5358d9a223de2 |
| potion/tokenizer.json | https://huggingface.co/minishlab/potion-base-8M/resolve/main/tokenizer.json | e67e803f624fb4d67dea1c730d06e1067e1b14d830e2c2202569e3ef0f70bb50 |
| potion/README.md | https://huggingface.co/minishlab/potion-base-8M/resolve/main/README.md | de8ec91bf63c5f4c0e20751c227b2d049953e1cab5f8d5d44211c59a44795bdd |

Notes:
- minishlab/potion-base-8M is MIT licensed (the model card says `license: mit`). It is a distilled copy of BAAI/bge-base-en-v1.5 (MIT), trained with Tokenlearn on the C4 sample the card names. The model is a table of 29,528 word pieces by 256 numbers; a phrase is the average of its pieces.
- assets/meaning.bin is made from it by `python3 tool/build_meaning.py <sources>` (needs numpy, safetensors and tokenizers): every verse of every book in the merged library, 52,628 in all, is averaged, cut to 128 numbers and stored as bytes (10.7 MB). The word table is cut the same way. Verses are the app's English text; psalm titles and unnumbered headings are left out.
- `python3 tool/make_meaning_fixture.py <sources>` writes test/fixtures/meaning.json, which test/meaning_test.dart holds the Dart word splitter and search to. Rebuild meaning.bin whenever books are added or their text changes, then the fixture.

## Josephus (content added in 0.32.0)

Downloaded 2026-12-08 in `dl/src/josephus/` (the folder `tool/build_writings.py` reads as `josephus/`). Read by tool/import_josephus.py. The files are kept exactly as downloaded.

| File | From | What it is | Used for | sha256 |
|---|---|---|---|---|
| josephus/antiquities.txt | https://www.gutenberg.org/cache/epub/2848/pg2848.txt | Antiquities of the Jews, translated by William Whiston (1737); Project Gutenberg eBook 2848, produced by David Reed and David Widger | AJ00 to AJ20 | bb2e32da8ba3adc109b7694e6a8f2f11570462af2bedd55798da70b754c6e440 |
| josephus/wars.txt | https://www.gutenberg.org/cache/epub/2850/pg2850.txt | The Wars of the Jews, translated by William Whiston; Project Gutenberg eBook 2850 | BJ00 to BJ07 | 9a72663aefa6b22bb4398d5f878bb027c6b6de839e7cbe744a34240505fd8d20 |
| josephus/apion.txt | https://www.gutenberg.org/cache/epub/2849/pg2849.txt | Against Apion, translated by William Whiston; Project Gutenberg eBook 2849 | AP01, AP02 | b6791c018b1033eaf74e49303b071c53f674f392c51b97bc60ec9f7ab68f91d8 |
| josephus/life.txt | https://www.gutenberg.org/cache/epub/2846/pg2846.txt | The Life of Flavius Josephus, translated by William Whiston; Project Gutenberg eBook 2846 | VITA | 7c4408526f781f67bf2c6a0af43e0b207d6aaeddb1051636b3cb4186d02c2894 |

Notes:
- Whiston's translation was published in 1737 and he died in 1752, so it is public domain everywhere. The Project Gutenberg texts are credited by their ebook numbers on the Credits page. The Gutenberg header and licence are not part of the app text.
- The Gutenberg texts print the translator's notes as footnotes, with a bare number in the text. The parser takes a number as a marker only when it follows on from the last marker in that book, so real numbers in the text stay. Notes whose marker is missing in the source: Jewish War 2 note 24 and Life note 27 are left out; Against Apion 2 note 11 is placed with the marker before it. Against Apion 1 note 1 (on the title) is placed on section 1.
- Printed oddities kept as the source has them: "4.24" in Jewish War 2.16.3, "A.D. 03" in Antiquities 20.11.3 (probably a misprint for 93), and Antiquities 2.6 jumps from section 8 to 10 because the source has no section 9.

## The Syriac New Testament (content added in 0.26.0)

Downloaded in `dl/peshitta/` on 2026-12-07. Read by tool/build_peshitta.py (needs `pip install pysword`), which writes assets/peshitta.db.gz.

| File | From | Used for | sha256 |
|---|---|---|---|
| Peshitta.zip | https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/Peshitta.zip, the CrossWire module "Syriac Peshitta": the British and Foreign Bible Society's 1905 text, "Public Domain, courtesy John Richards" (module's own words); text source named there: tertullian.org's Syriac Library and madenkha.net | the Syriac | badce0aa0a9b70a9c81891ed48d5a9e86de1e24d12ad4ad378e060e03cabc7b9 |
| Murdock.zip | https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/Murdock.zip, the CrossWire module "James Murdock's Translation of the Syriac Peshitta" (1852), DistributionLicense Public Domain | the English | 4f0adeba385acbfa37921f66677d4aaf99e23b4e65ca162f122832689036641f |
| assets/fonts/NotoSansSyriac.ttf | https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssyriac/NotoSansSyriac%5Bwght%5D.ttf (Noto Sans Syriac, variable weight), SIL Open Font License 1.1; licence text in assets/fonts/NotoSansSyriac-OFL.txt | Syriac letters on screen | 775585cc3c12877115d588f70af3aa140c78cb440f9d42c98273bf05bed3f6b1 |

Notes:
- The Peshitta module's Old Testament is empty (every verse has no text), so only the 27 New Testament books are in the app. The module's own description says Old and New Testament; it did not hold the Old.
- Slips mended in tool/build_peshitta.py: a Latin "V" for a Syriac mem in 30 verses of Hebrews 6:20 to 10:37; Mark 9:50 run into 9:49 after the printed number "50"; Murdock's dash stored as a control character (restored as an em dash); a stray dagger in Matthew 27:42; spacing inside brackets.
- Murdock has no verse of his own at ten places (Matthew 26:30 and 26:45, Mark 4:10, 8:19, 9:31 and 11:19, Luke 18:35, Acts 19:41 and 20:17, 2 Corinthians 13:14): he reads them with the verse before. The app says so under the Syriac. Where his text carries a bracketed "(Romans 7:26)" and similar, that is how the module marks a verse the Syriac numbers differently; it is kept.
- Not used: the Oxford Text Archive's Syriac New Testament (CC BY-NC-SA, non-commercial), the ETCBC Peshitta (Old Testament only, transliterated, CC BY-NC), Etheridge's English of 1846 (public domain, also at CrossWire, left as a possible second English), Sacred Texts' "Aramaic Bible (NT)" (its page says the date and copyright status of the text are unknown).

## Reading font and calendar (content added in 0.34.0)

Atkinson Hyperlegible, Braille Institute of America, SIL Open Font License 1.1. Downloaded 2026-12-09 from https://github.com/googlefonts/atkinson-hyperlegible (the `fonts/ttf` folder and `OFL.txt`); files are kept as downloaded and are in assets/fonts.

| File | sha256 |
|---|---|
| AtkinsonHyperlegible-Regular.ttf | 7fb917c89019896d0b52ee84b7cbb3304c18cb90b19a62f5e32712bd23e97669 |
| AtkinsonHyperlegible-Italic.ttf | 021beda4d3c6edfc78872e436d74009f9a1bcb294331908fe5747c61d3dcc514 |
| AtkinsonHyperlegible-Bold.ttf | 5a3b0c8cc8ca545155150b4512a1fa248298df121c50d6557e651e61fbdab92f |
| AtkinsonHyperlegible-BoldItalic.ttf | 7a46f1b0ef2f64b61065c1a6b5a11fcb9b019b44062d88ba121a083cc39e86bf |
| AtkinsonHyperlegible-OFL.txt | f32d22b3908fcad2c86a74000614ec22e6a7f66ea7e867e616026a27aebdc143 |

## Woodsy headings and the brand mark (0.36.0)

Zilla Slab, Mozilla Foundation, SIL Open Font License 1.1. Downloaded 2026-12-09 from https://github.com/google/fonts (`ofl/zillaslab`: ZillaSlab-Regular.ttf, ZillaSlab-SemiBold.ttf and OFL.txt), then cut down to Latin, Latin Extended, combining marks and punctuation with `pyftsubset` (no hinting, kerning and ligature features kept) so each file is about 58 KB. The files in assets/fonts are the cut-down ones.

| File | sha256 |
|---|---|
| ZillaSlab-Regular.ttf | b399715586d2f909895c7fd16d93abeb134b1d335e44f86eafe71322071414a1 |
| ZillaSlab-SemiBold.ttf | fcdf23498f5730039053fdf237feeee00bdfdd8252330fc7ab172f531a3e1d99 |
| ZillaSlab-OFL.txt | 240b385d3ec8c8d5c1d4af2bbba6ac72bac0309a80c1a8ff112c168643cc6811 |

The tree of life icon is drawn by tool/brand.py (no outside artwork). tool/icon/source.png, the burning Bible with the gold cross, is still used for the widgets' Icon artwork look and the website cover.

The feast dates are computed, not downloaded: Easter by the Gregorian reckoning, and the Jewish feasts by the fixed rules of the Hebrew calendar as set out in Calendrical Calculations (Nachum Dershowitz and Edward Reingold). test/calendar_kinds_test.dart checks them against known dates for 2024 to 2027. The passages in Told again, Browse by kind and the ready-made studies are references into the app's own books.
