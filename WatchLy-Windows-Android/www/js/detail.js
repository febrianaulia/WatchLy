import * as tmdb from './tmdb.js';
import * as store from './store.js';
import { openExternal } from './platform.js';
import { h, icon, iconButton, dialog, menu, card, factList, savedButton, likedButton, artworkImage, actions, button, topTenBadge } from './ui.js';

const FIRST_EPISODES = 10;
const FIRST_RELATED = 9;

export function openTitle(item) {
  const body = h('div.title-body', {}, h('div.center', {}, h('span.spinner', { role: 'status', 'aria-label': 'Loading details' })));
  const hero = h('div.title-hero', {}, h('img', { src: tmdb.image(item.backdrop_path, 'w1280') ?? tmdb.image(item.poster_path, 'w780') ?? '', alt: '' }));
  const heading = h('h1.title-name', {}, tmdb.titleOf(item));
  const buttons = h('div.title-actions');
  hero.append(h('div.title-head', {}, heading, buttons));

  const layer = dialog(tmdb.titleOf(item), [
    h('div.title-close', {}, iconButton('close', 'Close', () => layer.close(), '.dark')),
    hero, body,
  ], { className: '.title-window' });

  const load = async () => {
    try {
      const detail = await tmdb.details(item);
      const logo = tmdb.bestLogo(detail.images);
      if (logo) heading.replaceChildren(h('img', { src: logo, alt: tmdb.titleOf(item) }));
      fill(item, detail, body, buttons);
    } catch (error) {
      body.replaceChildren(h('div.inline-error', { role: 'alert' }, h('p', {}, error.message), button('Try Again', load)));
    }
  };
  showActions(item, null, buttons);
  load();
}

function showActions(item, detail, holder) {
  const entry = store.progressFor(item);
  const trailer = detail && tmdb.trailers(detail)[0];
  const label = entry ? (tmdb.isTV(item) ? `Resume S${entry.season}:E${entry.episode}` : 'Resume') : 'Play';
  holder.replaceChildren(...[
    h('button.button.with-icon', { type: 'button', onclick: () => actions.play(item, entry) }, icon('play'), label),
    savedButton(item), likedButton(item),
    trailer && iconButton('film', 'Watch the trailer on YouTube', () => openTrailer(trailer), '.outlined'),
  ].filter(Boolean));
}

const openTrailer = (video) => openExternal(`https://www.youtube.com/watch?v=${encodeURIComponent(video.key)}`);

function fill(item, detail, body, buttons) {
  showActions(item, detail, buttons);
  const { cast, makers, writers } = tmdb.people(detail);
  const entry = store.progressFor(item);
  const related = tmdb.related(detail, tmdb.typeOf(item));
  const videos = tmdb.trailers(detail);
  const genres = detail.genres.map((genre) => genre.name).join(', ');
  const about = h('section', {}, h('h2', { tabIndex: -1 }, `About ${tmdb.titleOf(item)}`),
    fact(tmdb.isTV(item) && detail.created_by?.length ? 'Creator' : 'Director', makers.join(', ')),
    fact('Cast', cast.slice(0, 12).join(', ')), fact('Writer', writers.join(', ')), fact('Genres', genres),
    fact('Age rating', tmdb.certification(detail)),
    fact('TMDB rating', detail.vote_average > 0 ? `${detail.vote_average.toFixed(1)} out of 10` : null),
    fact('Tagline', detail.tagline));

  body.replaceChildren(...[
    h('div.columns', {},
      h('div', {}, h('p.facts', {}, factList(item, detail)),
        entry && h('p.secondary', {}, [store.episodeLabel(entry), store.timeLabel(entry)].filter(Boolean).join(', ')),
        h('p.overview', {}, detail.overview || 'TMDB has no description for this title yet.')),
      h('div', {}, fact('Cast', cast.slice(0, 3).join(', ')),
        cast.length > 3 && h('button.link', { type: 'button', onclick: () => about.scrollIntoView({ block: 'start' }) }, 'Full cast'),
        fact('Genres', genres))),
    tmdb.isTV(item) && episodes(item, detail),
    related.length > 0 && expandable('More Like This', related, FIRST_RELATED, (other) => relatedCard(other), 'related'),
    videos.length > 0 && h('section', {}, h('h2', {}, 'Trailers and Clips'), h('div.related', {}, videos.map((video) =>
      h('button.video', { type: 'button', onclick: () => openTrailer(video), 'aria-label': `${video.name}, opens YouTube` },
        h('span.video-name', {}, icon('film'), video.name), h('span.muted', {}, `${video.type} on YouTube`))))),
    about,
  ].filter(Boolean));
}

const fact = (label, value) => value && h('p.fact', {}, h('span.muted', {}, `${label}: `), value);

function relatedCard(item) {
  return h('div.related-card', {},
    h('button.related-open', { type: 'button', 'aria-label': `More info about ${tmdb.titleOf(item)}`, onclick: () => actions.open(item) }, artworkImage(item)),
    h('div.related-foot', {}, h('span', {}, `${tmdb.isTV(item) ? 'Series' : 'Movie'}  ${tmdb.yearOf(item)}`), savedButton(item)),
    h('p', {}, item.overview));
}

function expandable(title, items, limit, make, className) {
  const holder = h(`div.${className}`, {}, items.slice(0, limit).map(make));
  const section = h('section', {}, h('h2', {}, title), holder);
  if (items.length > limit) {
    const more = button(`Show ${items.length - limit} more`, () => {
      const added = items.slice(limit).map(make);
      holder.append(...added);
      more.remove();
      added[0].querySelector('button')?.focus();
    }, '.quiet.wide');
    section.append(more);
  }
  return section;
}

function episodes(item, detail) {
  const seasons = detail.seasons?.filter((season) => season.season_number > 0) ?? [];
  if (!seasons.length) return null;
  const entry = store.progressFor(item);
  const start = seasons.find((season) => season.season_number === entry?.season) ?? seasons[0];
  const holder = h('div');
  const picker = h('button.capsule', {
    type: 'button',
    onclick: () => menu(picker, seasons.map((season) => ({
      title: `${season.name} (${season.episode_count} episodes)`, action: () => show(season),
    })), 'Seasons'),
  });

  async function show(season) {
    picker.replaceChildren(season.name, icon('down'));
    picker.setAttribute('aria-label', `Season: ${season.name}`);
    holder.replaceChildren(h('div.center', {}, h('span.spinner', { role: 'status', 'aria-label': 'Loading episodes' })));
    try {
      const list = await tmdb.season(item.id, season.season_number);
      if (!list.length) return holder.replaceChildren(h('p.secondary', {}, 'TMDB lists no episodes for this season yet.'));
      const block = expandable('', list, FIRST_EPISODES, (episode) => episodeRow(item, episode, list.length), 'episodes');
      block.querySelector('h2').remove();
      holder.replaceChildren(block);
    } catch (error) {
      holder.replaceChildren(h('div.inline-error', { role: 'alert' }, h('p', {}, error.message), button('Try Again', () => show(season))));
    }
  }
  show(start);
  return h('section', {}, h('div.section-head', {}, h('h2', {}, 'Episodes'), picker), holder);
}

function episodeRow(item, episode, total) {
  const entry = store.progressFor(item);
  const isCurrent = entry?.season === episode.season_number && entry?.episode === episode.episode_number;
  const still = tmdb.image(episode.still_path, 'w300');
  return h(`div.episode-holder${isCurrent ? '.current' : ''}`, {}, h('button.episode', {
    type: 'button',
    'aria-label': `Play episode ${episode.episode_number}, ${episode.name}`,
    onclick: () => actions.play(item, {
      item, season: episode.season_number, episode: episode.episode_number, episodeTitle: episode.name, total,
      watchedSeconds: isCurrent ? entry.watchedSeconds : null, progress: isCurrent ? entry.progress : null,
    }),
  },
  h('span.still', {}, still && h('img', { src: still, alt: '', loading: 'lazy' }), icon('play')),
  h('span.episode-text', {},
    h('span.episode-name', {}, h('b', {}, `${episode.episode_number}. ${episode.name}`), episode.runtime > 0 && h('span.muted', {}, `${episode.runtime}m`)),
    h('span.secondary', {}, episode.overview || 'No description yet.'))));
}
