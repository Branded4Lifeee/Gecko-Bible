// The study Bible lives at /StudyBible/ on the site; the landing page is at /.
// Every address the app makes goes through here, so the place can change in one spot
// (vite.config.ts `base`).
export const BASE: string = import.meta.env.BASE_URL;

/** An address inside the app, such as at('data/books.json'). */
export function at(path: string): string {
  return BASE + path.replace(/^\/+/, '');
}

/** The part of a pathname after the app's base, with a leading slash. */
export function local(pathname: string): string {
  return pathname.toLowerCase().startsWith(BASE.toLowerCase()) ? '/' + pathname.slice(BASE.length) : pathname;
}
