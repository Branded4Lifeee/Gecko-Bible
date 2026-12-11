import { mount } from 'svelte';
import './app.css';
import App from './App.svelte';
import { startPwa } from './lib/pwa.svelte';

// The server puts the chapter's text in the page for search engines; the app replaces it.
const target = document.getElementById('app')!;
target.replaceChildren();
mount(App, { target });
startPwa();
