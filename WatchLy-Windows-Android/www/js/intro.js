import { h, logoImage, wordmark } from './ui.js';

/// Plays once when the app starts: a short film of the logo, rendered with its sound.
export function playIntro() {
  const node = h('div.intro', { 'aria-hidden': 'true', onclick: () => node.remove() });
  document.body.append(node);
  const end = () => node.animate({ opacity: 0 }, { duration: 250, fill: 'forwards' }).finished.then(() => node.remove());
  // With reduced motion the finished logo stands still
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) {
    node.append(h('div.intro-still', {}, logoImage(64), wordmark()));
    return setTimeout(end, 900);
  }
  const film = h('video', { src: matchMedia('(orientation: portrait)').matches ? 'intro-tall.mp4' : 'intro-wide.mp4', playsInline: true, onended: end, onerror: end });
  node.append(film);
  // A device that refuses sound still gets the picture
  film.play().catch(() => { film.muted = true; film.play().catch(end); });
  // Never keep the app covered if the film stalls
  setTimeout(end, 5000);
}
