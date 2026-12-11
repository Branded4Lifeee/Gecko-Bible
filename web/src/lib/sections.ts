// Words about the collections and the dates (lib/data/sections.dart, and
// acceptance() in lib/reader/book_picker.dart).
import type { Book } from './data';
import { msg } from './i18n/msg';

export const SECTION_NOTES: Record<string, string> = {
  "Old Testament": "The Hebrew Scriptures: law, history, poetry and prophets. Jews and all Christian churches share these books, though they order them differently.",
  "Apocrypha": "Jewish books mostly from the last centuries BC. Catholic, Orthodox or Ethiopian Bibles include many of them; most Protestant and Jewish Bibles do not.",
  "New Testament": "The accounts of Jesus, the early church and its letters. These 27 books are shared by the major Christian traditions.",
  "Other writings": "Jewish writings in the names of ancient figures such as Enoch. The Ethiopian church counts 1 Enoch and Jubilees as Scripture.",
  "Apostolic Fathers": "Letters and teaching by Christian leaders in the generations just after the apostles. Respected as early witnesses; a few were once read in churches.",
  "Sayings & Gnostic": "Other gospels and collections of sayings. Many come from Gnostic groups, who taught that salvation comes through hidden knowledge. Churches did not accept them.",
  "Infancy & Mary": "Later stories filling gaps: the childhood of Mary and Jesus, Joseph, and the end of Mary’s life. Not Scripture, but they shaped art and tradition.",
  "Passion & Pilate": "Later stories and letters about the trial of Jesus, Pontius Pilate and what followed. They are legends, not records from the time.",
  "Acts": "Adventure-style accounts of individual apostles and their followers, written well after their lifetimes.",
  "Letters": "Letters written in the names of apostles or Jesus that did not enter the New Testament. Most are not by the people named.",
  "Apocalypses": "Visions of heaven, hell, judgment and the end, told in the names of biblical figures.",
  "Fragment Gospels": "Gospels now lost. Only quotations by other ancient writers survive.",
  "Psalms & Odes": "Songs and prayers outside the book of Psalms, from Jewish and early Christian communities.",
  "Sibylline Oracles": "Poems presented as prophecies of the Sibyl, a prophetess of Greek and Roman legend, written by Jewish and Christian authors.",
  "Twelve Patriarchs": "The last words of Jacob’s twelve sons to their children: warnings, family memories and hopes for a coming savior. Jewish in origin, with later Christian additions.",
  "Josephus": "The histories of Flavius Josephus, a Jewish priest and general who wrote in Rome in the first century AD: the Jewish War, the Antiquities of the Jews, Against Apion and his Life. They are the main source for Jewish history between the Old and New Testaments and the fall of Jerusalem. Not Scripture. Numbered as he numbered them, so 18.3.3 means book 18, chapter 3, section 3.",
};

/** The collections' names, for t() in other languages. */
export const SECTION_NAMES = [msg('Old Testament'), msg('Apocrypha'), msg('New Testament'), msg('Other writings'), msg('Apostolic Fathers'), msg('Sayings & Gnostic'), msg('Infancy & Mary'), msg('Passion & Pilate'), msg('Acts'), msg('Letters'), msg('Apocalypses'), msg('Fragment Gospels'), msg('Psalms & Odes'), msg('Sibylline Oracles'), msg('Twelve Patriarchs'), msg('Josephus')];

export const DATE_NOTE = msg(
  'Dates are estimates of when a book was written, not of the events in it. Scholars disagree about many, and religious traditions often date them earlier.',
);

/** Where the links in the ancient writings come from. */
export const EDITOR_LINK_NOTE =
  'These links follow references printed by translators and editors. They show what they compared, not proof that one text quotes another.';

const CANONS: [string, string][] = [['J', msg('Jewish')], ['P', msg('Protestant')], ['C', msg('Catholic')], ['O', msg('Orthodox')], ['E', msg('Ethiopian')]];

/** Which of the five canons include a book, as a sentence. */
export function acceptance(book: Book, t: (text: string, vars?: Record<string, string>) => string = (x, v) => (v ? x.replace('{list}', v.list) : x)): string {
  const included = CANONS.filter(([letter]) => book.canons?.includes(letter)).map(([, title]) => t(title));
  return included.length
    ? t(msg('In the canon: {list}.'), { list: included.join(', ') })
    : t(msg('Not in the Jewish, Protestant, Catholic, Orthodox or Ethiopian canon.'));
}
