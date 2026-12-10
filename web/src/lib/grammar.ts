// Grammar codes in plain words. A port of lib/study/grammar.dart.

type Table = Record<string, string | null>;

const greekParts: Table = {
  N: 'noun', V: 'verb', A: 'adjective', T: 'article', P: 'personal pronoun', R: 'relative pronoun',
  D: 'demonstrative', ADV: 'adverb', CONJ: 'conjunction', COND: 'conditional', PREP: 'preposition',
  PRT: 'particle', INJ: 'interjection',
};
const cases: Table = { N: 'nominative (subject)', G: 'genitive (of)', D: 'dative (to or for)', A: 'accusative (object)', V: 'vocative (address)' };
const numbers: Table = { S: 'singular', P: 'plural', D: 'dual' };
const genders: Table = { M: 'masculine', F: 'feminine', N: 'neuter' };
const tenses: Table = { P: 'present', I: 'imperfect', F: 'future', A: 'aorist', R: 'perfect', L: 'pluperfect' };
const voices: Table = { A: 'active', M: 'middle', P: 'passive', E: 'middle or passive', D: 'middle form', O: 'passive form', N: 'middle or passive form' };
const moods: Table = { I: 'indicative (statement)', S: 'subjunctive (possibility)', O: 'optative (wish)', M: 'imperative (command)', N: 'infinitive', P: 'participle' };

const join = (parts: (string | null | undefined)[]) => parts.filter((p): p is string => !!p).join(', ');
const person = (d: string) => ({ '1': 'first person', '2': 'second person', '3': 'third person' })[d] ?? null;

export function describeGrammar(code: string, greek: boolean): string {
  return greek ? greekGrammar(code) : hebrewGrammar(code);
}

function greekGrammar(code: string): string {
  const parts = code.split('-');
  const kind = greekParts[parts[0]];
  if (!kind) return '';
  if (parts.length < 2) return kind;
  const form = parts[1];
  const nominal = (text: string) => {
    const p = /^[123]/.exec(text)?.[0] ?? null;
    const rest = p === null ? text : text.slice(1);
    return [p !== null ? person(p) : null, rest[0] ? cases[rest[0]] : null, rest[1] ? numbers[rest[1]] : null, rest[2] ? genders[rest[2]] : null];
  };
  if (parts[0] !== 'V') {
    if (!['N', 'A', 'T', 'P', 'R', 'D'].includes(parts[0])) return kind;
    return join([kind, ...nominal(form)]);
  }
  const verb = form.startsWith('2') ? form.slice(1) : form;
  if (verb.length < 3) return kind;
  const ending = parts.length > 2 ? parts[2] : '';
  return join([
    kind,
    tenses[verb[0]],
    voices[verb[1]],
    moods[verb[2]],
    ...(/^[123][SP]$/.test(ending) ? [person(ending[0]), numbers[ending[1]]] : ending ? nominal(ending) : []),
  ]);
}

const hGender: Table = { m: 'masculine', f: 'feminine', b: 'either gender', c: 'common' };
const hNumber: Table = { s: 'singular', p: 'plural', d: 'dual' };
const state: Table = { a: null, c: 'construct (… of)', d: 'definite' };
const stems: Table = { q: 'simple (qal)', N: 'niphal', p: 'piel', P: 'pual', h: 'hiphil', H: 'hophal', t: 'hithpael' };
const aspects: Table = {
  p: 'perfect', q: 'perfect after "and"', i: 'imperfect', w: 'narrative past', h: 'cohortative', j: 'jussive',
  v: 'imperative', r: 'participle', s: 'passive participle', a: 'infinitive absolute', c: 'infinitive construct',
};

function hebrewGrammar(code: string): string {
  if (code.length < 2) return '';
  const aramaic = code[0] === 'A';
  const described = code
    .slice(1)
    .split('/')
    .filter(Boolean)
    .map((p) => piece(p, aramaic))
    .filter(Boolean)
    .join(' + ');
  return aramaic && described ? `Aramaic: ${described}` : described;
}

function piece(p: string, aramaic: boolean): string {
  const at = (t: Table, i: number) => (i < p.length ? (t[p[i]] ?? null) : null);
  switch (p[0]) {
    case 'N':
      if (p[1] === 'p') return 'proper name';
      return join(['noun', at(hGender, 2), at(hNumber, 3), at(state, 4)]);
    case 'A':
      return join(['adjective', at(hGender, 2), at(hNumber, 3), at(state, 4)]);
    case 'V': {
      const participle = p.length > 2 && (p[2] === 'r' || p[2] === 's');
      return join([
        'verb',
        aramaic ? null : at(stems, 1),
        at(aspects, 2),
        ...(participle ? [at(hGender, 3), at(hNumber, 4)] : [p.length > 3 ? person(p[3]) : null, at(hGender, 4), at(hNumber, 5)]),
      ]);
    }
    case 'C':
    case 'c':
      return '"and"';
    case 'R':
      return 'preposition';
    case 'D':
      return 'adverb';
    case 'P':
      return 'pronoun';
    case 'S':
      if (p[1] === 'p') return join(['pronoun ending', p.length > 2 ? person(p[2]) : null, at(hGender, 3), at(hNumber, 4)]);
      return 'ending';
    case 'T':
      return ({ d: '"the"', o: 'object marker', n: 'negative', r: 'relative', i: 'question word' } as Record<string, string>)[p[1] ?? ''] ?? 'particle';
    default:
      return '';
  }
}
