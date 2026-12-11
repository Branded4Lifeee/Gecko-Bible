import { mount } from 'svelte';
import './app.css';
import App from './App.svelte';
import { startPwa } from './lib/pwa.svelte';
import { ready } from './lib/i18n/index.svelte';

// The server puts the chapter's text in the page for search engines; the app replaces it.
const target = document.getElementById('app')!;
// Menus in another language: their list is fetched first (a few KB), so the page does not flash English.
void ready.then(() => {
  target.replaceChildren();
  mount(App, { target });
  startPwa();
});
