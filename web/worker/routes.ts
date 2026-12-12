// The app's own addresses. Each opens the app's page, which shows the right view.
const PAGES = ['mine', 'search', 'plans', 'guide', 'prayer', 'feasts', 'light', 'paths', 'memory', 'connections', 'glance', 'maps', 'timeline', 'charts', 'about', 'privacy', 'study', 'kinds', 'compare', 'retold', 'variants', 'quotes', 'guides', 'topics', 'dictionary', 'articles', 'connect', 'learn', 'aramaic', 'library', 'shelf', 'stories', 'prayerbook', 'group', 'sermons', 'journal', 'recap', 'notebook', 'radio', 'studies'];
const NESTED = ['read', 'mine', 'plans', 'paths', 'maps', 'charts', 'kinds', 'compare', 'retold', 'guides', 'topics', 'articles', 'learn', 'aramaic', 'stories', 'prayerbook', 'group', 'sermons', 'journal', 'recap', 'notebook', 'radio', 'shared', 'studies'];
export function isAppPage(path: string): boolean {
  const APP = '/StudyBible/';
  if (!path.startsWith(APP)) return false;
  const rest = path.slice(APP.length);
  return PAGES.includes(rest) || NESTED.some((p) => rest.startsWith(`${p}/`));
}

