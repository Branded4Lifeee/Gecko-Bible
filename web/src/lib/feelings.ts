// Feelings and the passages offered for them, and the words that suggest
// someone may be in danger. As lib/guide/guide_content.dart and lib/ui/helplines.dart.

export interface Feeling {
  name: string;
  /** Patterns for word beginnings that suggest this feeling. */
  words: string[];
  references: string[];
}

export const feelings: Feeling[] = [
  {
    name: "Anxious",
    words: ["anxi", "worr", "stress", "nervous", "overwhelm", "panic", "restless", "on edge"],
    references: ["Philippians 4:6", "Philippians 4:7", "1 Peter 5:7", "Matthew 6:34", "Psalm 94:19", "John 14:27"],
  },
  {
    name: "Afraid",
    words: ["afraid", "fear", "scared", "terrif", "frighten"],
    references: ["Psalm 56:3", "Isaiah 41:10", "Joshua 1:9", "Psalm 23:4", "Psalm 27:1", "2 Timothy 1:7"],
  },
  {
    name: "Sad",
    words: ["sad(ness)?\\b", "depress", "unhappy", "crying", "heartbr", "hurting", "miserable", "upset"],
    references: ["Psalm 34:18", "Psalm 42:11", "Matthew 11:28", "Psalm 30:5"],
  },
  {
    name: "Grieving",
    words: ["griev", "grief", "mourn", "died", "death", "funeral", "passed away", "lost my (mom|mum|dad|mother|father|son|daughter|wife|husband|brother|sister|friend|baby|grand)"],
    references: ["Matthew 5:4", "Psalm 147:3", "2 Corinthians 1:3", "2 Corinthians 1:4", "John 11:35", "Revelation 21:4"],
  },
  {
    name: "Lonely",
    words: ["lonely", "alone", "isolat", "abandon", "rejected"],
    references: ["Deuteronomy 31:8", "Hebrews 13:5", "Matthew 28:20", "Psalm 68:6", "Psalm 139:10"],
  },
  {
    name: "Angry",
    words: ["angry", "anger", "mad\\b", "furious", "frustrat", "resent"],
    references: ["James 1:19", "James 1:20", "Proverbs 15:1", "Ephesians 4:26", "Psalm 37:8"],
  },
  {
    name: "Guilty",
    words: ["guilt", "asham", "shame", "regret", "sorry", "sinned"],
    references: ["1 John 1:9", "Psalm 103:12", "Romans 8:1", "Psalm 51:10", "Isaiah 1:18"],
  },
  {
    name: "Tired",
    words: ["tired", "exhaust", "weary", "burn(ed|t)? ?out", "drained", "worn out", "overwork"],
    references: ["Matthew 11:28", "Isaiah 40:29", "Isaiah 40:31", "Exodus 33:14", "Galatians 6:9"],
  },
  {
    name: "Hopeless",
    words: ["hopeless", "despair", "give up", "giving up", "worthless", "empty"],
    references: ["Psalm 34:18", "Lamentations 3:22", "Lamentations 3:23", "Psalm 40:1", "Romans 15:13", "Jeremiah 29:11"],
  },
  {
    name: "Doubting",
    words: ["doubt", "confus", "lost\\b(?! my)", "unsure"],
    references: ["Mark 9:24", "James 1:5", "Proverbs 3:5", "John 20:27"],
  },
  {
    name: "Thankful",
    words: ["thank", "grateful", "happy", "joy", "blessed"],
    references: ["Psalm 100:4", "Psalm 107:1", "1 Thessalonians 5:18", "James 1:17"],
  },
];

/**
 * The feelings suggested by what was typed, strongest first. A word that is
 * denied ("not anxious") does not count; "not happy" counts as sad.
 */
export function matchFeelings(text: string): Feeling[] {
  const denial = /(\bnot|\bnever|\bno longer|n['’]t)\s+((so|very|really|that|too|feeling|feel|been|being)\s+){0,2}$/i;
  const scores = new Map<Feeling, number>();
  const count = (f: Feeling) => scores.set(f, (scores.get(f) ?? 0) + 1);
  const sad = feelings.find((f) => f.name === 'Sad')!;
  for (const feeling of feelings) {
    for (const word of feeling.words) {
      for (const m of text.matchAll(new RegExp(`\\b${word}`, 'gi'))) {
        if (!denial.test(text.slice(0, m.index))) count(feeling);
        else if (feeling.name === 'Thankful') count(sad);
      }
    }
  }
  // Ties keep the order of the list above.
  return [...scores.keys()].sort((a, b) => scores.get(b)! - scores.get(a)! || feelings.indexOf(a) - feelings.indexOf(b));
}

/** Whether the words suggest the reader may be in danger. It errs toward showing help. */
export function needsUrgentHelp(text: string): boolean {
  return /suicid|kill(ing)? (my ?self|me)|end(ing)? (my life|it all)|(want|wish|ready|going) (to )?(die|be dead)|better off (dead|without me)|(hurt|harm|cut)(ting)? my ?self|self[- ]?harm|no reason to live|(don['’]?t|do not) want to (live|be here|wake up)|can['’]?t go on/i.test(text);
}

export interface Helpline {
  region: string;
  country: string;
  service: string;
  number: string;
}

/** Each number was read from the service's own or a government page; notes/HELPLINES.md records where and when. */
export const helplines: Helpline[] = [
  { region: 'AU', country: 'Australia', service: 'Lifeline', number: '13 11 14' },
  { region: 'CA', country: 'Canada', service: 'Suicide Crisis Helpline', number: '988' },
  { region: 'IN', country: 'India', service: 'Tele-MANAS', number: '14416' },
  { region: 'IE', country: 'Ireland', service: 'Samaritans', number: '116 123' },
  { region: 'NZ', country: 'New Zealand', service: '1737, Need to talk?', number: '1737' },
  { region: 'SG', country: 'Singapore', service: 'Samaritans of Singapore', number: '1767' },
  { region: 'ZA', country: 'South Africa', service: 'SADAG Suicide Crisis Helpline', number: '0800 567 567' },
  { region: 'GB', country: 'United Kingdom', service: 'Samaritans', number: '116 123' },
  { region: 'US', country: 'United States', service: 'Suicide & Crisis Lifeline', number: '988' },
];

export const helplineDirectory = 'https://findahelpline.com/';

export const helplineFor = (region: string | null | undefined) => helplines.find((l) => l.region === region?.toUpperCase());
