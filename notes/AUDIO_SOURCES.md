# Audio of the original languages

What the app does today, what could be added, and the licence questions that decide it. Written for 0.24.0.

## What the app does today (no downloads, no licences to carry)
- Hebrew and Greek words and verses are said by the phone's own text-to-speech voice, through `flutter_tts`, in the `he-IL` and `el-GR` voices. This is how Hebrew and Greek are spoken today, not how they were spoken in the time of the Bible. The phone drops Hebrew vowel points and cantillation, and reduces Greek to the modern single accent.
- Each Hebrew and Greek word in Study has a speaker button (`WordSpeaker`, lib/study/word_speaker.dart). If the phone has no voice for the language, the app says the English sound guide instead and tells the person so.
- The player has a switch, "Read the Hebrew and Greek" (voice sheet), which reads the original of each verse in the phone's voice, with the English shown below it. Books with no original text (2 Esdras) are read in English.
- Aramaic has no phone voice. It is read by the Hebrew voice, which is close for some words and not for others. The Aramaic screen says so.

## Aramaic screen (0.24.0)
lib/study/aramaic_screen.dart. The words in `jesusWords` were each checked against the Greek of the verse they are named in (test/aramaic_test.dart). The sound guides are approximations, based on the Greek spellings of the Gospels and on the written Aramaic of the period, and are labeled so. No recording of Jesus-era Aramaic exists and the screen says that plainly.

Aramaic in the Old Testament, as tagged in the app's own text: Daniel 2:4b to 7:28, Ezra 4:8 to 6:18 and 7:12 to 26, Jeremiah 10:11. Genesis 31:47 has the two names (Aramaic and Hebrew) in one verse, which the database keeps as Hebrew, so the app does not mark it as Aramaic.

## Living Aramaic, to read and hear (linked, not bundled)
These open in the phone's browser. None of their content is copied into the app or the releases.

| Source | What it is | Link |
|---|---|---|
| Pro Terra Sancta, Maaloula | The Lord's Prayer spoken in Western Neo-Aramaic in Maaloula, Syria | https://www.proterrasancta.org/en/?p=114320 |
| Maaloula Aramaic Speech Corpus | Recordings of Maaloula speakers with transcripts, from Heinrich Heine University, on Zenodo | https://zenodo.org/record/6496714 |
| eBible, Assyrian Neo-Aramaic | New Testament and Psalms in a living Eastern Aramaic language (code `aii`) | https://ebible.org/details.php?id=aii |
| Global Recordings Network | Bible stories and teaching in Assyrian Neo-Aramaic | https://www.globalrecordings.net/en/language/aii |
| Sacred Texts, Aramaic New Testament | The Peshitta (Syriac) New Testament | https://sacred-texts.com/bib/wb/ara/index.htm |
| peshitta.org | The Peshitta, text and tools | https://peshitta.org/ |
| LMU Munich, Holger Gzella | An interview about Aramaic and what the last words of Jesus probably sounded like | https://lmu.de/en/newsroom/news-overview/news/the-first-universal-language.html |

Honest limits to keep in the wording: Western Neo-Aramaic (Maaloula) is of the western branch, as Jesus' Galilean Aramaic was, but twenty centuries separate them. The Peshitta and Neo-Aramaic of the Assyrian church are of the eastern branch and differ. Nothing here is a recording of how Jesus sounded.

## Recorded Hebrew and Greek, not in the app yet
Not decided. Each needs the owner's choice, because of what the licences allow. The licence of each must be read again at the source before anything is bundled; the notes below are from a first look and are not a clearance.

1. **Stream from the source, host only timings.** The same pattern the app already uses for recordings by people: the audio plays from the source's own server, and the app's release carries only the word or verse timings. Works for recordings whose licence does not allow redistribution (non-commercial or no-derivatives), as long as the app does not copy the audio. Candidate for Hebrew: the readings of Mechon Mamre. A source for recorded Greek has not been settled. Risk: the source can move or go offline, and some sources dislike direct linking.
2. **Computer-voiced complete sets, CC BY.** Eliran Wong's sets of the Hebrew Bible and Greek New Testament, voiced by a speech engine, are licensed CC BY, which allows our releases to carry them if credited. They are very large (the size has not been measured here) and sound like a speech engine, not a reader. Would be an optional download on the Offline downloads page, like the voices.
3. **Hebrew word-by-word recordings.** A set of single-word Hebrew recordings exists under a CC BY-NC licence and is very large (size not measured here). It may be used while the app is free and not sold, but it limits what the app could ever become, so it is not recommended without a decision.
4. **Do nothing more.** The phone's voice stays, as it is today.

Whatever is chosen: add the credit to the About page, the README and the website, add its licence file to the pinned list in notes/SOURCES.lock.md, and add the audio to the Offline downloads page rather than to the app itself.

## Where things are in the code
- `lib/voice/original_speech.dart`: `speakableHebrew`, `speakableOriginal`, `speechLanguage`, `WordVoice` (the one object that says a word or a guide, and falls back to the guide).
- `lib/voice/speech.dart`: the `Speech` interface with `canSpeak(language)`; `PhoneSpeech` implements it.
- `lib/voice/player.dart`: reads the original when `Settings.listenOriginal` is on.
- `lib/study/word_speaker.dart`, `lib/study/greek_sound.dart`, `lib/study/pronounce.dart`, `lib/study/aramaic_screen.dart`.
- A recorded source would be a new `Speech`-like implementation beside `PhoneSpeech`, chosen when its pack is installed. `Voice` and `VoiceStore` in lib/voice already handle packs, downloads and timings for recordings by people.
