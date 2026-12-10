import { describe, expect, it } from 'vitest';
import { describeGrammar } from '../src/lib/grammar';

// The same cases as test/tools_test.dart in the app.
describe('grammar codes', () => {
  it('read as English', () => {
    expect(describeGrammar('V-AAI-3S', true)).toBe('verb, aorist, active, indicative (statement), third person, singular');
    expect(describeGrammar('HVqp3ms', false)).toBe('verb, simple (qal), perfect, third person, masculine, singular');
    expect(describeGrammar('HTd/Ncmpa', false)).toBe('"the" + noun, masculine, plural');
    expect(describeGrammar('???', true)).toBe('');
  });
});
