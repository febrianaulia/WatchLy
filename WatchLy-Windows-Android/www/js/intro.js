import { h, wordmark } from './ui.js';

/// Plays once when the app starts. The times in style.css follow the sound, whose hit is at 0.86 s.
export function playIntro() {
  const sound = new Audio('intro.mp3');
  const end = () => { sound.pause(); node.remove(); };
  const node = h('div.intro', { 'aria-hidden': 'true', onclick: end, onanimationend: (event) => event.target === node && end() },
    h('div.intro-lockup', {}, h('span.intro-mark', {}, h('i.intro-screen'), h('i.intro-ribbon')), wordmark()));
  document.body.append(node);
  // A device that refuses sound still gets the picture
  if (!matchMedia('(prefers-reduced-motion: reduce)').matches) sound.play().catch(() => {});
}
