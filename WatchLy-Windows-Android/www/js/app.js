import * as tmdb from './tmdb.js';
import * as store from './store.js';
import * as sync from './sync.js';
import { shelves, indonesian, anime } from './shelves.js';
import { hero, stopHero } from './hero.js';
import { play, isOpen as isPlayerOpen } from './player.js';
import { isAndroid } from './platform.js';
import { playIntro } from './intro.js';
import { openTitle } from './detail.js';
import { onboarding, openSettings } from './forms.js';
import {
  h, icon, iconButton, wordmark, logoImage, rail, grid, card, topTenCard, notice, button, menu, onceVisible,
  actions, flags, closeTopLayer, closePreview, announce,
} from './ui.js';

const TABS = [
  { name: 'Home', icon: 'home' }, { name: 'Series', icon: 'series' }, { name: 'Movies', icon: 'movies' },
  { name: 'New & Popular', icon: 'popular' }, { name: 'My List', icon: 'list' },
];

const app = document.getElementById('app');
const page = h('main', { tabIndex: -1 });
const nav = h('header.nav');
const tabBar = h('nav.tab-bar', { 'aria-label': 'Main' });
let state = { tab: 'Home', category: null, isSearching: false };
let catalog = null;
let visit = 0;

actions.open = (item) => { closePreview(); openTitle(item); };
actions.play = (item, entry) => { closePreview(); play(item, entry); };

// Catalog

async function loadCatalog() {
  const optional = (request) => request.catch(() => []);
  const [trending, movies, series, playing, topMovies, upcoming, topSeries, airing, idMovies, idSeries, animeMovies, animeSeries, movieGenres, tvGenres] = await Promise.all([
    tmdb.list('trending/all/week'), tmdb.list('movie/popular'), tmdb.list('tv/popular'),
    ...['movie/now_playing', 'movie/top_rated', 'movie/upcoming', 'tv/top_rated', 'tv/on_the_air'].map((path) => optional(tmdb.list(path))),
    optional(tmdb.discover('movie', indonesian.movie)), optional(tmdb.discover('tv', indonesian.tv)),
    optional(tmdb.discover('movie', anime)), optional(tmdb.discover('tv', anime)),
    optional(tmdb.genres('movie')), optional(tmdb.genres('tv')),
  ]);
  flags.topTen = new Set([...movies.slice(0, 10), ...series.slice(0, 10)].map(tmdb.keyOf));
  flags.airing = new Set(airing.map(tmdb.keyOf));
  // TMDB's upcoming list also returns movies already out in some regions
  const comingSoon = upcoming.filter((item) => Date.parse(tmdb.dateOf(item)) > Date.now())
    .sort((a, b) => Date.parse(tmdb.dateOf(a)) - Date.parse(tmdb.dateOf(b)));
  return { trending, movies, series, playing, topMovies, comingSoon, topSeries, airing, idMovies, idSeries, animeMovies, animeSeries, movieGenres, tvGenres };
}

export async function reload() {
  catalog = null;
  render();
  try {
    catalog = await loadCatalog();
    render();
  } catch (error) {
    page.replaceChildren(notice('The catalog did not load', error.message, button('Try Again', reload), button('Open Settings', settings, '.quiet')));
  }
}

// Navigation

function go(change) {
  if (isPlayerOpen()) return;
  state = { ...state, category: null, isSearching: false, ...change };
  render();
  scrollTo(0, 0);
  announce(state.isSearching ? 'Search' : state.category?.title ?? state.tab);
}

const settings = () => openSettings({ onTokenChanged: reload, onSignedIn: () => catalog || reload() });
const openSearch = () => go({ tab: state.tab, isSearching: true });

function categoryEntries(types) {
  return types.flatMap((type) => {
    const [tab, genres] = type === 'movie' ? ['Movies', catalog?.movieGenres ?? []] : ['Series', catalog?.tvGenres ?? []];
    const pick = (title, filters) => ({ title, action: () => go({ tab, category: { title, type, filters } }) });
    return [types.length > 1 && { heading: tab }, pick('Indonesian', indonesian[type]), pick('Anime', anime),
      ...genres.map((genre) => pick(genre.name, { with_genres: genre.id }))].filter(Boolean);
  });
}

function renderNav() {
  const tab = (item, content) => h('button', {
    type: 'button', 'aria-current': !state.isSearching && state.tab === item.name ? 'page' : null, onclick: () => go({ tab: item.name }),
  }, content);
  const categories = (event) => menu(event.currentTarget, categoryEntries(['movie', 'tv']), 'Categories');
  nav.replaceChildren(
    h('button.brand', { type: 'button', 'aria-label': 'WatchLy Home', onclick: () => go({ tab: 'Home' }) }, logoImage(26), wordmark()),
    h('nav.tabs', { 'aria-label': 'Main' }, TABS.map((item) => tab(item, item.name)),
      h('button', { type: 'button', 'aria-haspopup': 'menu', onclick: categories }, 'Categories', h('span.caret'))),
    h('span.spacer'),
    state.isSearching ? searchField : iconButton('genres', 'Categories', categories, '.compact-only'),
    !state.isSearching && iconButton('search', 'Search', openSearch),
    iconButton('settings', 'Settings', settings));
  tabBar.replaceChildren(...TABS.map((item) => tab(item, [icon(item.icon), h('span', {}, item.name)])));
}

// Pages

function render() {
  visit += 1;
  stopHero();
  closePreview();
  renderNav();
  document.body.style.removeProperty('--tint');
  if (state.isSearching) return renderSearch();
  if (!catalog) return page.replaceChildren(skeleton());
  const content = state.category ? categoryPage() : { Home: home, Series: () => library('tv'), Movies: () => library('movie'), 'New & Popular': newAndPopular, 'My List': myList }[state.tab]();
  page.replaceChildren(...[content].flat().filter(Boolean));
}

const skeleton = () => h('div.skeleton', { role: 'status', 'aria-label': 'Loading the catalog' }, h('div.hero-space'),
  ...[1, 2].map(() => h('div.track', {}, ...Array.from({ length: 6 }, () => h('span.card')))));

const row = (title, items, options) => items.length > 0 && rail(title, items, options);
const topTen = (title, items, isFilled) => items.length > 0 && rail(title, items.slice(0, 10), {
  make: (item, index) => topTenCard(item, index + 1), className: isFilled ? '.top.filled' : '.top',
});

function paged(fetchPage) {
  let number = 1;
  return async () => {
    const items = await fetchPage(number + 1);
    number += 1;
    return items;
  };
}

function watchingRow(type) {
  const holder = h('div.contents');
  const row = (title, all) => {
    const entries = all.filter((entry) => !type || tmdb.typeOf(entry.item) === type);
    return entries.length ? rail(title, entries, { make: (entry) => card(entry.item, { entry }) }) : null;
  };
  const update = () => {
    holder.replaceChildren(...[row('Continue Watching', store.continueWatching()), row('Watch History', store.watchHistory())].filter(Boolean));
  };
  live(holder, update);
  return holder;
}

/// Redraws a part of the page when the library changes, for as long as that part is on screen.
function live(node, update) {
  const current = visit;
  update();
  const stop = store.onChange(() => (current === visit ? update() : stop()));
}

function home() {
  const listRow = h('div.contents');
  live(listRow, () => listRow.replaceChildren(...(store.myList().length ? [rail('My List', store.myList())] : [])));
  return [
    hero(catalog.trending, (index) => `No. ${index + 1} Trending This Week`),
    watchingRow(),
    row('Trending Now', catalog.trending, { loadMore: paged((number) => tmdb.list('trending/all/week', number)) }),
    topTen('Top 10 Movies Today', catalog.movies),
    listRow,
    row('Indonesian Movies', catalog.idMovies),
    row('Top Rated Series', catalog.topSeries),
    topTen('Top 10 Series Today', catalog.series),
    row('Anime', catalog.animeSeries),
    row('Now Playing in Theaters', catalog.playing),
    row('Top Rated Movies', catalog.topMovies),
    airingRow(),
    row('Indonesian Series', catalog.idSeries),
    row('Anime Movies', catalog.animeMovies),
    row('Coming Soon', catalog.comingSoon),
    ...shelves.map(shelfRow),
  ];
}

const airingRow = () => row('Airing This Week', catalog.airing, { make: (item) => card(item, { showsAiring: false }) });

/// Loads only when it scrolls into view, so a long page stays quick to open.
function shelfRow(shelf) {
  const holder = h('section.rail', {}, h('h2', {}, shelf.title), h('div.track', { 'aria-hidden': 'true' }, Array.from({ length: 6 }, () => h('span.card'))));
  const fetchPage = (number) => tmdb.discover(shelf.type, shelf.filters, number);
  const load = async () => {
    try {
      const items = await fetchPage(1);
      if (items.length) holder.replaceWith(rail(shelf.title, items, { loadMore: paged(fetchPage) }));
      else holder.remove();
    } catch {
      holder.lastChild.replaceWith(h('div.track', {}, h('button.card.retry', { type: 'button', onclick: load }, icon('reload'), 'Could not load. Try again')));
    }
  };
  onceVisible(holder, load);
  return holder;
}

function pageHead(title, ...extra) {
  return h('div.page-head', {}, h('h1', {}, title), extra);
}

function library(type) {
  const isSeries = type === 'tv';
  const picker = h('button.capsule', { type: 'button', 'aria-haspopup': 'menu', onclick: () => menu(picker, categoryEntries([type]), 'Genre') }, 'Genre', h('span.caret'));
  const popular = isSeries ? catalog.series : catalog.movies;
  return [
    pageHead(isSeries ? 'Series' : 'Movies', picker),
    hero(popular, (index) => `${isSeries ? 'Series' : 'Movies'} No. ${index + 1}`),
    watchingRow(type),
    ...(isSeries ? [
      airingRow(), topTen('Top 10 Series Today', popular), row('Indonesian Series', catalog.idSeries), row('Anime Series', catalog.animeSeries),
      row('Top Rated Series', catalog.topSeries), row('Popular Series', popular.slice(10)),
    ] : [
      row('Now Playing in Theaters', catalog.playing), topTen('Top 10 Movies Today', popular), row('Indonesian Movies', catalog.idMovies),
      row('Anime Movies', catalog.animeMovies), row('Top Rated Movies', catalog.topMovies), row('Popular Movies', popular.slice(10)),
    ]),
  ];
}

function newAndPopular() {
  return [
    h('h1.hidden-text', {}, 'New & Popular'),
    topTen('Top 10 Movies Today', catalog.movies, true), topTen('Top 10 Series Today', catalog.series, true),
    row('Now Playing in Theaters', catalog.playing), airingRow(), row('Coming Soon', catalog.comingSoon),
  ];
}

function categoryPage() {
  const { title, type, filters } = state.category;
  const current = visit;
  const kind = type === 'tv' ? 'series' : 'movies';
  const holder = h('div', {}, h('div.center', {}, h('span.spinner', { role: 'status', 'aria-label': `Loading ${title} ${kind}` })));
  const picker = h('button.capsule', { type: 'button', 'aria-haspopup': 'menu', onclick: () => menu(picker, categoryEntries([type]), 'Genre') }, title, h('span.caret'));
  const fetchPage = (number) => tmdb.discover(type, filters, number);
  const load = async () => {
    try {
      const items = await fetchPage(1);
      if (current !== visit) return;
      holder.replaceChildren(items.length ? grid(items, { loadMore: paged(fetchPage) })
        : notice(`No ${title} titles`, 'TMDB returned nothing for this genre. Pick another one to keep browsing.', button(`Show all ${kind}`, () => go({}))));
    } catch (error) {
      if (current === visit) holder.replaceChildren(notice('The titles did not load', error.message, button('Try Again', load)));
    }
  };
  load();
  return [pageHead(state.tab, picker, iconButton('close', 'Clear genre', () => go({}), '.outlined')), holder];
}

const KINDS = { All: () => true, Movies: (item) => !tmdb.isTV(item), Series: tmdb.isTV };

function filtered(items, empty) {
  let kind = 'All';
  const tabs = h('div.capsules');
  const holder = h('div');
  const show = () => {
    tabs.replaceChildren(...Object.keys(KINDS).map((name) =>
      h('button.capsule', { type: 'button', 'aria-pressed': name === kind, onclick: () => { kind = name; show(); } }, name)));
    const shown = items.filter(KINDS[kind]);
    holder.replaceChildren(shown.length ? grid(shown) : empty(kind, () => { kind = 'All'; show(); }));
  };
  show();
  return [tabs, holder];
}

function myList() {
  const holder = h('div');
  live(holder, () => {
    const items = store.myList();
    holder.replaceChildren(...(items.length
      ? filtered(items, (kind, showAll) => notice(`No ${kind.toLowerCase()} on your list`, 'Everything you saved is the other kind.', button('Show all', showAll)))
      : [notice('Your list is empty', 'Press + on any movie or series and it will be saved here.', button('Browse Home', () => go({ tab: 'Home' })))]));
  });
  return [pageHead('My List'), holder];
}

// Search

let searchTimer;
let searchText = '';
const searchInput = h('input', { type: 'search', placeholder: 'Movie or series title', 'aria-label': 'Search movies and series', spellcheck: false, enterKeyHint: 'search',
  oninput: () => { searchText = searchInput.value; clearTimeout(searchTimer); searchTimer = setTimeout(showResults, 300); } });
const searchField = h('div.search-field', { role: 'search' }, icon('search'), searchInput, iconButton('close', 'Close search', () => closeSearch()));

function closeSearch() {
  searchInput.value = searchText = '';
  go({ tab: state.tab });
}

function renderSearch() {
  page.replaceChildren(h('h1.hidden-text', {}, 'Search'), h('div.search-results'));
  searchInput.focus();
  showResults();
}

async function showResults() {
  const holder = page.querySelector('.search-results');
  if (!holder) return;
  const query = searchText.trim();
  if (!query) {
    const names = new Map();
    for (const entry of categoryEntries(['movie', 'tv'])) if (entry.action && !names.has(entry.title)) names.set(entry.title, entry);
    return holder.replaceChildren(h('div.capsules', {}, h('span.muted', {}, 'Browse by genre'),
      [...names.values()].map((entry) => h('button.capsule', { type: 'button', onclick: entry.action }, entry.title))),
    ...(catalog ? [h('h2', {}, 'Trending This Week'), grid(catalog.trending)] : []));
  }
  holder.replaceChildren(h('div.center', {}, h('span.spinner', { role: 'status', 'aria-label': `Searching for ${query}` })));
  const isStale = () => query !== searchText.trim() || !holder.isConnected;
  try {
    const items = await tmdb.search(query);
    if (isStale()) return;
    announce(`${items.length} results`);
    const none = (message) => notice(`Nothing found for “${query}”`, message, button('Clear search', () => { searchInput.value = searchText = ''; searchInput.focus(); showResults(); }));
    holder.replaceChildren(...(items.length
      ? filtered(items, (kind, showAll) => notice(`No ${kind.toLowerCase()} for “${query}”`, 'The matches are the other kind.', button('Show all', showAll)))
      : [none('Check the spelling or try the original title.')]));
  } catch (error) {
    if (!isStale()) holder.replaceChildren(notice('Search did not work', error.message, button('Try Again', showResults)));
  }
}

// Start

/// Closes the top layer, then search, a genre, and the current tab. False means there is nothing left to go back to.
window.watchlyBack = () => {
  if (closeTopLayer()) return true;
  if (state.isSearching) { closeSearch(); return true; }
  if (state.category) { go({}); return true; }
  if (state.tab !== 'Home') { go({ tab: 'Home' }); return true; }
  return false;
};

addEventListener('keydown', (event) => {
  if (event.key === 'Escape' && (document.getElementById('layers').childElementCount || state.isSearching)) {
    event.preventDefault();
    return window.watchlyBack();
  }
  if (!event.ctrlKey || !catalog || document.body.classList.contains('covered')) return;
  const shortcut = { f: openSearch, r: reload, ',': settings }[event.key] ?? (TABS[event.key - 1] && (() => go({ tab: TABS[event.key - 1].name })));
  if (!shortcut) return;
  event.preventDefault();
  shortcut();
});
addEventListener('scroll', () => { nav.classList.toggle('is-scrolled', scrollY > 12); closePreview(); }, { passive: true });
addEventListener('focus', () => sync.schedule());

function start() {
  if (!tmdb.hasToken()) return app.replaceChildren(onboarding(start));
  app.replaceChildren(nav, page, tabBar);
  reload();
}

window.watchlyDesktop?.onBack(() => window.watchlyBack());
window.watchlyDesktop?.onActivity(() => window.watchlyActivity());
document.documentElement.classList.add(window.watchlyDesktop ? 'is-desktop' : isAndroid ? 'is-android' : 'is-browser');
store.onChange((isLocalChange) => isLocalChange && sync.schedule());
playIntro();
await sync.restore();
start();
sync.sync();
// Picks up what other devices did: every minute while the app is on screen, and when it comes back to the front
setInterval(() => document.visibilityState === 'visible' && sync.sync(), 60_000);
document.addEventListener('visibilitychange', () => document.visibilityState === 'visible' && sync.refresh());
window.addEventListener('focus', sync.refresh);
