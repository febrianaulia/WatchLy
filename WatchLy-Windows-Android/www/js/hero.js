import * as tmdb from './tmdb.js';
import * as store from './store.js';
import { h, icon, iconButton, savedButton, factList, ribbonFor, reducedMotion, actions } from './ui.js';

const SLIDES = 5;
const INTERVAL = 9000;

let timer;
export const stopHero = () => clearInterval(timer);

export function hero(items, rankLabel) {
  const slides = items.filter((item) => item.backdrop_path).slice(0, SLIDES);
  if (!slides.length) return null;
  let index = 0;
  let isPaused = reducedMotion();
  const stage = h('div.hero-stage');
  const dots = h('div.dots', { 'aria-hidden': 'true' }, slides.map(() => h('span')));
  const pause = iconButton('pause', '', () => { isPaused = !isPaused; updatePause(); }, '.small');
  const move = (step) => { show((index + step + slides.length) % slides.length); restart(); };

  function updatePause() {
    const label = isPaused ? 'Play slideshow' : 'Pause slideshow';
    pause.replaceChildren(icon(isPaused ? 'play' : 'pause'));
    pause.title = label;
    pause.setAttribute('aria-label', label);
    restart();
  }

  function restart() {
    clearInterval(timer);
    if (!isPaused) timer = setInterval(() => !document.hidden && !document.body.classList.contains('covered') && show((index + 1) % slides.length), INTERVAL);
  }

  async function show(next) {
    index = next;
    [...dots.children].forEach((dot, position) => dot.classList.toggle('is-current', position === next));
    const item = slides[next];
    const entry = store.progressFor(item);
    const ribbon = ribbonFor(item);
    const heading = h('h2.title-name', {}, tmdb.titleOf(item));
    const facts = h('p.facts', {}, h('span', {}, tmdb.yearOf(item)));
    const wide = h('img.hero-wide', { src: tmdb.image(item.backdrop_path, 'w1280'), alt: '' });
    const slide = h('div.slide', {}, wide, h('div.hero-shade'),
      h('div.hero-text', {}, heading, facts, h('p.overview', {}, item.overview),
        h('div.hero-actions', {},
          h('button.button.round.with-icon', { type: 'button', 'aria-label': `${entry ? 'Resume' : 'Play'} ${tmdb.titleOf(item)}`, onclick: () => actions.play(item, entry) }, icon('play'), entry ? 'Resume' : 'Play'),
          h('button.button.round.grey', { type: 'button', 'aria-label': `More info about ${tmdb.titleOf(item)}`, onclick: () => actions.open(item) }, 'More Info'),
          savedButton(item))),
      h('div.chips', {}, h('span', {}, rankLabel(items.indexOf(item))), ribbon && h('span.ribbon-chip', {}, ribbon)));
    stage.append(slide);
    const old = [...stage.children].slice(0, -1);
    setTimeout(() => old.forEach((node) => node.remove()), reducedMotion() ? 0 : 500);
    old.forEach((node) => { node.inert = true; });
    tint(item);

    const detail = await tmdb.details(item).catch(() => null);
    if (!detail || !slide.isConnected) return;
    const logo = tmdb.bestLogo(detail.images);
    if (logo) heading.replaceChildren(h('img', { src: logo, alt: tmdb.titleOf(item) }));
    facts.replaceChildren(...[detail.genres[0] && h('span', {}, detail.genres[0].name), ...factList(item, detail)].filter(Boolean));
    // The portrait card needs artwork without a printed title, because the logo is added here
    const poster = tmdb.textlessPoster(detail.images);
    if (poster) wide.after(h('img.hero-tall', { src: poster, alt: '', onload: () => slide.classList.add('has-tall') }));
  }

  const node = h('section.hero', { 'aria-roledescription': 'carousel', 'aria-label': 'Featured titles' }, stage,
    h('div.hero-controls', {}, dots, iconButton('left', 'Previous featured title', () => move(-1), '.small.step'), pause, iconButton('right', 'Next featured title', () => move(1), '.small.step')));
  let startX = null;
  node.addEventListener('touchstart', (event) => { startX = event.touches[0].clientX; }, { passive: true });
  node.addEventListener('touchend', (event) => {
    const distance = event.changedTouches[0].clientX - startX;
    if (Math.abs(distance) > 50) move(distance < 0 ? 1 : -1);
  }, { passive: true });
  show(0);
  updatePause();
  return node;
}

/// The page behind the card takes the artwork's hue, with saturation and brightness held low so text stays readable.
async function tint(item) {
  try {
    const response = await fetch(tmdb.image(item.backdrop_path, 'w300'));
    const bitmap = await createImageBitmap(await response.blob(), { resizeWidth: 1, resizeHeight: 1, resizeQuality: 'high' });
    const context = new OffscreenCanvas(1, 1).getContext('2d');
    context.drawImage(bitmap, 0, 0);
    const [red, green, blue] = context.getImageData(0, 0, 1, 1).data.map(Number);
    const high = Math.max(red, green, blue);
    const low = Math.min(red, green, blue);
    if (high === 0) return;
    const saturation = Math.min(0.36, (high - low) / high);
    const channel = (value) => Math.round(64 * (high === low ? 1 : 1 - saturation * (high - value) / (high - low)));
    document.body.style.setProperty('--tint', `rgb(${channel(red)} ${channel(green)} ${channel(blue)})`);
  } catch { /* the page keeps its plain background */ }
}
