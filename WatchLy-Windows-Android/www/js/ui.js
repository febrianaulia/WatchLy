import * as tmdb from './tmdb.js';
import * as store from './store.js';

/// h('button.primary', { onclick }, 'Play') builds an element; null and false children are skipped.
export function h(selector, props = {}, ...children) {
  const [tag, ...classes] = selector.split('.');
  const element = document.createElement(tag || 'div');
  if (classes.length) element.className = classes.join(' ');
  for (const [name, value] of Object.entries(props)) {
    if (value == null) continue;
    if (name.startsWith('aria')) { element.setAttribute(name, value); continue; }
    if (value === false && !(name in element)) continue;
    if (name.startsWith('on')) element.addEventListener(name.slice(2), value);
    else if (name === 'style') Object.assign(element.style, value);
    else if (name in element) element[name] = value;
    else element.setAttribute(name, value === true ? '' : value);
  }
  element.append(...children.flat().filter((child) => child != null && child !== false));
  return element;
}

const ICONS = {
  play: '<path d="M7 4.5v15l12.5-7.5z" fill="currentColor" stroke="none"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
  like: '<path d="M7 11v9H4v-9zM7 11l4-8c1.7 0 2.7 1.2 2.4 2.9L12.8 9H18a2 2 0 0 1 2 2.4l-1.3 7a2 2 0 0 1-2 1.6H7"/>',
  film: '<rect x="3.5" y="5" width="17" height="14" rx="1.5"/><path d="M7.5 5v14M16.5 5v14M3.5 9.7h4M3.5 14.3h4M16.5 9.7h4M16.5 14.3h4M7.5 12h9"/>',
  search: '<circle cx="10.5" cy="10.5" r="6.5"/><path d="m15.5 15.5 5 5"/>',
  settings: '<circle cx="12" cy="12" r="3"/><path d="M10.1 5.2L10.4 2.7L13.6 2.7L13.9 5.2L15.5 5.8L17.4 4.3L19.7 6.6L18.2 8.5L18.8 10.1L21.3 10.4L21.3 13.6L18.8 13.9L18.2 15.5L19.7 17.4L17.4 19.7L15.5 18.2L13.9 18.8L13.6 21.3L10.4 21.3L10.1 18.8L8.5 18.2L6.6 19.7L4.3 17.4L5.8 15.5L5.2 13.9L2.7 13.6L2.7 10.4L5.2 10.1L5.8 8.5L4.3 6.6L6.6 4.3L8.5 5.8z"/>',
  close: '<path d="m6 6 12 12M18 6 6 18"/>',
  left: '<path d="m15 5-7 7 7 7"/>',
  right: '<path d="m9 5 7 7-7 7"/>',
  down: '<path d="m5 9 7 7 7-7"/>',
  pause: '<path d="M8.5 6v12M15.5 6v12" stroke-width="3"/>',
  next: '<path d="M5 5v14l10-7z" fill="currentColor" stroke="none"/><path d="M18 5v14" stroke-width="2.6"/>',
  reload: '<path d="M19.5 12a7.5 7.5 0 1 1-2.3-5.4M19.5 3.5v4h-4"/>',
  expand: '<path d="M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7"/>',
  more: '<path d="M5.5 12h.01M12 12h.01M18.5 12h.01" stroke-width="3.2"/>',
  genres: '<path d="M4 7h16M7 12h10M10 17h4"/>',
  out: '<path d="M7 17 17 7M9 7h8v8"/>',
  home: '<path d="m3.5 11 8.5-7 8.5 7v9h-6v-6h-5v6h-6z" fill="currentColor"/>',
  series: '<rect x="3" y="4.5" width="18" height="12.5" rx="2" fill="currentColor"/><path d="M9 20.5h6"/>',
  movies: '<path d="M4 5h16v14H4zM8 5v14M16 5v14M4 9.7h4M4 14.3h4M16 9.7h4M16 14.3h4"/>',
  popular: '<path d="M10 6h10M10 12h10M10 18h10M4.5 6h.01M4.5 12h.01M4.5 18h.01" stroke-width="2.4"/>',
  list: '<path d="M6.5 3.5h11V21L12 16.5 6.5 21z" fill="currentColor"/>',
};

export function icon(name) {
  const holder = document.createElement('span');
  holder.className = 'icon';
  holder.setAttribute('aria-hidden', 'true');
  holder.innerHTML = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${ICONS[name]}</svg>`;
  return holder;
}

export const iconButton = (name, label, onclick, extra = '') =>
  h(`button.icon-button${extra}`, { type: 'button', title: label, 'aria-label': label, onclick }, icon(name));

export const wordmark = () => h('img.wordmark', { src: 'wordmark.svg', alt: '', width: 451, height: 140 });
export const logoImage = (size) => h('img.app-logo', { src: 'logo.png', alt: '', width: size, height: size });
export const reducedMotion = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
export const announce = (text) => { document.getElementById('live').textContent = text; };

// Layers: anything that covers the page. Back, Escape, and the Android back button close the top one.

const layers = [];

export function openLayer(node, { onClose, modal = true } = {}) {
  const returnFocus = document.activeElement;
  const layer = {
    node,
    close() {
      const index = layers.indexOf(layer);
      if (index < 0) return;
      layers.splice(index, 1);
      node.remove();
      updateInert();
      onClose?.();
      if (returnFocus?.isConnected) returnFocus.focus({ preventScroll: true });
    },
  };
  layer.modal = modal;
  layers.push(layer);
  document.getElementById('layers').append(node);
  updateInert();
  if (modal) (node.querySelector('[autofocus]') ?? node).focus({ preventScroll: true });
  return layer;
}

// Everything under the top modal layer leaves the tab order and the accessibility tree
function updateInert() {
  const top = layers.findLastIndex((layer) => layer.modal);
  document.getElementById('app').inert = top >= 0;
  layers.forEach((layer, index) => { layer.node.inert = index < top; });
  document.body.classList.toggle('covered', top >= 0);
}

export function closeTopLayer() {
  const top = layers.at(-1);
  top?.close();
  return Boolean(top);
}

export function dialog(label, content, { className = '', onClose } = {}) {
  const panel = h(`div.dialog${className}`, { role: 'dialog', 'aria-modal': 'true', 'aria-label': label, tabIndex: -1 }, content);
  const scrim = h('div.scrim', { onclick: (event) => event.target === scrim && layer.close() }, panel);
  const layer = openLayer(scrim, { onClose });
  panel.focus({ preventScroll: true });
  return layer;
}

export function confirmDialog({ title, message, action }) {
  return new Promise((resolve) => {
    let answer = false;
    const finish = (value) => () => { answer = value; layer.close(); };
    const layer = dialog(title, [
      h('h2', {}, title),
      h('p.secondary', {}, message),
      h('div.actions', {},
        h('button.button', { type: 'button', onclick: finish(true) }, action),
        h('button.button.quiet', { type: 'button', onclick: finish(false) }, 'Cancel')),
    ], { className: '.small', onClose: () => resolve(answer) });
  });
}

export function menu(anchor, entries, label) {
  const node = h('div.menu', { role: 'menu', 'aria-label': label, tabIndex: -1 }, entries.map((entry) => (entry.heading
    ? h('p.menu-heading', {}, entry.heading)
    : h('button', { type: 'button', role: 'menuitem', onclick: () => { layer.close(); entry.action(); } }, entry.title))));
  const cover = h('div.menu-cover', {
    onclick: (event) => event.target === cover && layer.close(),
    oncontextmenu: (event) => { event.preventDefault(); layer.close(); },
    onkeydown: (event) => {
      const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
      if (!step) return;
      event.preventDefault();
      const buttons = [...node.querySelectorAll('button')];
      buttons.at((buttons.indexOf(document.activeElement) + step) % buttons.length).focus();
    },
  }, node);
  const layer = openLayer(cover);
  const at = anchor instanceof Element ? anchor.getBoundingClientRect() : { left: anchor.x, right: anchor.x, bottom: anchor.y };
  const size = node.getBoundingClientRect();
  node.style.left = `${Math.max(8, Math.min(at.left, innerWidth - size.width - 8))}px`;
  node.style.top = `${Math.max(40, Math.min(at.bottom + 6, innerHeight - size.height - 8))}px`;
  node.querySelector('button')?.focus();
}

// Badges

const DAY = 86_400_000;
export const flags = { topTen: new Set(), airing: new Set() };

export function ribbonFor(item, showsAiring = true) {
  const premiere = Date.parse(tmdb.dateOf(item));
  if (premiere > Date.now()) {
    return `Coming ${new Date(premiere).toLocaleDateString('en-US', { month: 'short', day: 'numeric', timeZone: 'UTC' })}`;
  }
  if (Date.now() - premiere < 45 * DAY) return tmdb.isTV(item) ? 'New Series' : 'New Movie';
  return showsAiring && flags.airing.has(tmdb.keyOf(item)) ? 'Airing This Week' : null;
}

export const topTenBadge = () => h('span.top-ten', { 'aria-hidden': 'true' }, h('small', {}, 'TOP'), '10');

// Cards. `actions` is filled in by app.js so cards can open titles without importing the views.

export const actions = { open: null, play: null };

const whenVisible = new IntersectionObserver((entries) => {
  for (const entry of entries) {
    if (!entry.isIntersecting) continue;
    whenVisible.unobserve(entry.target);
    entry.target.onVisible();
  }
}, { rootMargin: '300px' });

export function onceVisible(node, action) {
  node.onVisible = action;
  whenVisible.observe(node);
}

/// 16:9 artwork that always names the title: in the image itself, as a logo, or as text.
export function artworkImage(item, { eager = false } = {}) {
  const node = h('span.artwork', {}, h('span.artwork-title.waiting', {}, tmdb.titleOf(item)));
  const load = async () => {
    const art = await tmdb.artwork(item);
    if (!art.url) return;
    const picture = h('img', { src: art.url, alt: '', decoding: 'async' });
    try {
      await picture.decode();
    } catch {
      return; // the title text stays in place of an image that did not load
    }
    const title = art.hasTitle ? null
      : art.logo ? h('img.artwork-logo', { src: art.logo, alt: '' }) : h('span.artwork-title', {}, tmdb.titleOf(item));
    node.replaceChildren(picture, ...(title ? [h('span.artwork-shade'), title] : []));
  };
  if (eager) load(); else onceVisible(node, load);
  return node;
}

function describe(item, ribbon) {
  return [tmdb.titleOf(item), tmdb.isTV(item) ? 'series' : 'movie', tmdb.yearOf(item),
    flags.topTen.has(tmdb.keyOf(item)) && 'Top 10', ribbon].filter(Boolean).join(', ');
}

export function itemMenu(item, anchor, entry) {
  const entries = [
    { title: entry ? 'Resume' : 'Play', action: () => actions.play(item, entry) },
    { title: 'More Info', action: () => actions.open(item) },
    { title: store.isSaved(item) ? 'Remove from My List' : 'Add to My List', action: () => store.toggleSaved(item) },
    { title: store.isLiked(item) ? 'Remove Like' : 'Like', action: () => store.toggleLiked(item) },
  ];
  if (entry) entries.push({ title: store.isFinished(entry) ? 'Remove from Watch History' : 'Remove from Continue Watching', action: () => store.removeProgress(item) });
  menu(anchor, entries, `Options for ${tmdb.titleOf(item)}`);
}

export function card(item, { entry, showsAiring = true } = {}) {
  const ribbon = entry ? null : ribbonFor(item, showsAiring);
  const button = h('button.card', {
    type: 'button',
    'aria-label': entry ? `Resume ${tmdb.titleOf(item)}` : describe(item, ribbon),
    onclick: () => (entry ? actions.play(item, entry) : actions.open(item)),
    oncontextmenu: (event) => {
      event.preventDefault();
      closePreview();
      itemMenu(item, { x: event.clientX, y: event.clientY }, entry);
    },
    onpointerenter: (event) => event.pointerType === 'mouse' && schedulePreview(item, button, entry),
    onpointerleave: cancelPreview,
  }, artworkImage(item), flags.topTen.has(tmdb.keyOf(item)) && topTenBadge(), ribbon && h('span.ribbon', { 'aria-hidden': 'true' }, ribbon));
  if (!entry) return button;

  return h('div.watching', {}, button,
    h('span.watched', { role: 'progressbar', 'aria-label': 'Watched', 'aria-valuenow': Math.round(entry.progress * 100) },
      h('span', { style: { width: `${entry.progress * 100}%` } })),
    h('div.watching-foot', {},
      h('span', {}, store.episodeLabel(entry) ?? store.timeLabel(entry) ?? tmdb.titleOf(item)),
      iconButton('more', `Options for ${tmdb.titleOf(item)}`, (event) => itemMenu(item, event.currentTarget, entry))));
}

const pen = document.createElement('canvas').getContext('2d');

/// The digits cropped to their own outline, because every system font leaves different space around them.
/// A narrow 1 then starts at the page margin, and all of them are exactly as tall as the poster.
function numeral(rank) {
  const text = String(rank);
  pen.font = `700 100px ${getComputedStyle(document.documentElement).getPropertyValue('--numeral-font')}`;
  const { actualBoundingBoxLeft: left, actualBoundingBoxRight: right, actualBoundingBoxAscent: top, actualBoundingBoxDescent: bottom } = pen.measureText(text);
  const holder = h('span.numeral', { 'aria-hidden': 'true', style: { aspectRatio: `${(left + right) * (rank > 9 ? 0.72 : 1)} / ${top + bottom}` } });
  holder.innerHTML = `<svg viewBox="${-left} ${-top} ${left + right} ${top + bottom}" preserveAspectRatio="none"><text>${text}</text></svg>`;
  return holder;
}

export function topTenCard(item, rank) {
  const ribbon = ribbonFor(item);
  const poster = tmdb.image(item.poster_path, 'w342');
  return h('button.ranked', {
    type: 'button',
    'aria-label': `Number ${rank}, ${tmdb.titleOf(item)}${ribbon ? `, ${ribbon}` : ''}`,
    onclick: () => actions.open(item),
    oncontextmenu: (event) => { event.preventDefault(); itemMenu(item, { x: event.clientX, y: event.clientY }); },
  },
  numeral(rank),
  h('span.poster', {}, poster ? h('img', { src: poster, alt: '', loading: 'lazy' }) : h('span.artwork-title', {}, tmdb.titleOf(item)),
    ribbon && h('span.ribbon', { 'aria-hidden': 'true' }, ribbon)));
}

// Hover preview, for a mouse only. Everything on it is also in the menu and the title window.

let previewTimer;
let preview;

function schedulePreview(item, source, entry) {
  clearTimeout(previewTimer);
  previewTimer = setTimeout(() => showPreview(item, source, entry), 450);
}

function cancelPreview() {
  clearTimeout(previewTimer);
}

export function closePreview() {
  clearTimeout(previewTimer);
  preview?.remove();
  preview = null;
}

async function showPreview(item, source, entry) {
  closePreview();
  if (!source.isConnected || document.body.classList.contains('covered')) return;
  const rect = source.getBoundingClientRect();
  const width = Math.max(300, rect.width * 1.4);
  const facts = h('p.facts');
  const node = h('div.preview', { onpointerleave: closePreview, style: { width: `${width}px` } },
    h('button.preview-art', { type: 'button', tabIndex: -1, 'aria-hidden': 'true', onclick: () => { closePreview(); actions.open(item); } }, artworkImage(item, { eager: true })),
    h('div.preview-body', {},
      h('div.preview-actions', {},
        iconButton('play', entry ? 'Resume' : 'Play', () => { closePreview(); actions.play(item, entry); }, '.solid'),
        savedButton(item), likedButton(item), h('span.spacer'),
        iconButton('down', 'More Info', () => { closePreview(); actions.open(item); })),
      facts));
  preview = node;
  document.body.append(node);
  const height = node.offsetHeight;
  node.style.left = `${Math.max(12, Math.min(rect.left + rect.width / 2 - width / 2, innerWidth - width - 12))}px`;
  node.style.top = `${Math.max(44, Math.min(rect.top + rect.height / 2 - height / 2, innerHeight - height - 12))}px`;

  const label = entry && (store.episodeLabel(entry) ?? store.timeLabel(entry));
  if (label) return facts.append(label);
  facts.append(tmdb.yearOf(item));
  const detail = await tmdb.details(item).catch(() => null);
  if (detail) facts.replaceChildren(...factList(item, detail), h('span.genres', {}, detail.genres.slice(0, 3).map((genre) => genre.name).join(' • ')));
}

export const factList = (item, detail) => [
  tmdb.yearOf(item), tmdb.lengthLabel(detail),
  tmdb.certification(detail) && h('span.rating', { 'aria-label': `Rated ${tmdb.certification(detail)}` }, tmdb.certification(detail)),
].filter(Boolean).map((fact) => h('span', {}, fact));

function toggleButton(isOn, toggle, on, off, extra) {
  const button = iconButton('plus', '', () => update(toggle()), extra);
  const update = (state) => {
    const { name, label } = state ? on : off;
    button.replaceChildren(icon(name));
    button.title = label;
    button.setAttribute('aria-label', label);
    button.setAttribute('aria-pressed', state);
    button.classList.toggle('is-on', state);
  };
  update(isOn);
  return button;
}

/// Play, or Resume with the episode, kept up to date while it is on screen.
export function playButton(item, { extra = '', showsEpisode = false } = {}) {
  const node = h(`button.button.with-icon${extra}`, { type: 'button', onclick: () => actions.play(item) });
  const update = () => {
    const entry = store.progressFor(item);
    const label = entry ? 'Resume' : 'Play';
    node.replaceChildren(icon('play'), showsEpisode && entry && tmdb.isTV(item) ? `${label} S${entry.season}:E${entry.episode}` : label);
    node.setAttribute('aria-label', `${label} ${tmdb.titleOf(item)}`);
  };
  update();
  const stop = store.onChange(() => (node.isConnected ? update() : stop()));
  return node;
}

export const savedButton = (item) => toggleButton(store.isSaved(item), () => store.toggleSaved(item),
  { name: 'check', label: 'Remove from My List' }, { name: 'plus', label: 'Add to My List' }, '.outlined');
export const likedButton = (item) => toggleButton(store.isLiked(item), () => store.toggleLiked(item),
  { name: 'like', label: 'Remove Like' }, { name: 'like', label: 'Like' }, '.outlined.like');

// Rows and grids

/// `loadMore` returns the next page, or an empty list at the end.
export function rail(title, items, { make = card, loadMore, className = '' } = {}) {
  const track = h(`div.track${className}`, {}, items.map((item, index) => make(item, index)));
  const page = (direction) => track.scrollBy({ left: direction * track.clientWidth * 0.85, behavior: reducedMotion() ? 'auto' : 'smooth' });
  const back = iconButton('left', `Scroll ${title} back`, () => page(-1), '.arrow.back');
  const forward = iconButton('right', `Scroll ${title} forward`, () => page(1), '.arrow.forward');
  const update = () => {
    back.hidden = track.scrollLeft < 8;
    forward.hidden = track.scrollLeft + track.clientWidth > track.scrollWidth - 8;
  };
  track.addEventListener('scroll', () => { closePreview(); update(); }, { passive: true });
  new ResizeObserver(update).observe(track);
  if (loadMore) pager(track, items, loadMore, make, 800);
  return h('section.rail', {}, h('h2', {}, title), h('div.rail-body', {}, track, back, forward));
}

export function grid(items, { loadMore, make = card } = {}) {
  const node = h('div.grid', {}, items.map((item, index) => make(item, index)));
  if (loadMore) pager(node, items, loadMore, make, 600);
  return node;
}

/// Loads the next page when the end comes near. A button appears only if that fails.
function pager(container, items, loadMore, make, margin) {
  const seen = new Set(items.map(tmdb.keyOf));
  const sentinel = h('div.sentinel', {}, h('span.spinner', { role: 'status', 'aria-label': 'Loading more titles' }));
  let isLoading = false;
  const observer = new IntersectionObserver((entries) => entries[0].isIntersecting && load(), { rootMargin: `${margin}px` });

  async function load() {
    if (isLoading) return;
    isLoading = true;
    observer.unobserve(sentinel);
    try {
      const next = await loadMore();
      const fresh = next.filter((item) => !seen.has(tmdb.keyOf(item)) && seen.add(tmdb.keyOf(item)));
      sentinel.before(...fresh.map((item, index) => make(item, index)));
      if (next.length < 20) return sentinel.remove();
      sentinel.replaceChildren(h('span.spinner', { role: 'status', 'aria-label': 'Loading more titles' }));
      observer.observe(sentinel);
    } catch {
      sentinel.replaceChildren(h('button.button.quiet', { type: 'button', onclick: load }, 'Could not load more. Try again'));
    } finally {
      isLoading = false;
    }
  }
  container.append(sentinel);
  observer.observe(sentinel);
}

export function notice(title, message, ...buttons) {
  return h('div.notice', {}, h('h2', {}, title), h('p.secondary', {}, message), h('div.actions', {}, buttons));
}

export const button = (title, onclick, extra = '') => h(`button.button${extra}`, { type: 'button', onclick }, title);
