// Countries where some translations are held back, kept in one place.
// Mirrors ukHeldTranslations in lib/data/region.dart.
export const UK_COUNTRIES = new Set(['GB', 'UK', 'GG', 'JE', 'IM']);

// Path prefixes served only outside those countries. The King James for now;
// add others here if permission for them is not granted.
export const HELD_PATHS = ['/StudyBible/data/kjv/', '/StudyBible/data/held/'];

export function isHeld(pathname: string, country: string | undefined | null): boolean {
  if (!country || !UK_COUNTRIES.has(country.toUpperCase())) return false;
  return HELD_PATHS.some((p) => pathname.startsWith(p));
}
