import * as tmdb from './tmdb.js';
import * as store from './store.js';
import { subtitleFile } from './sync.js';
import { isAndroid, setPlaying, toggleFullScreen, onFullScreenChange, playerFrame, testAPI } from './platform.js';
import { h, icon, iconButton, openLayer, wordmark, logoImage, button } from './ui.js';

const HOST = testAPI ? `${new URL(testAPI).origin}/player` : playerFrame;
// The app's own bar names the title, so VidFast hides its copy and moves its corner buttons below that bar,
// and on Android it drops its full-screen button: the player already fills the screen there.
const OPTIONS = `title=false&serverPickerOffsetY=48&chromecastOffsetY=48${isAndroid ? '&fullscreenButton=false' : ''}`;
const HIDE_AFTER = 3500;
const SILENT_AFTER = 20_000;

let current = null;

/// The first seconds and the credits both start over. The same rule as WatchProgress.resumePoint in the Apple apps.
function resumePoint(entry) {
  const { watchedSeconds, durationSeconds } = entry ?? {};
  if (!(watchedSeconds > 30) || watchedSeconds > durationSeconds * 0.95) return 0;
  return watchedSeconds;
}

export const isOpen = () => current !== null;
/// Called by the shells when the pointer moves or the screen is touched, because the video frame keeps those events.
window.watchlyActivity = () => current?.reveal();

/// `chosen` names an episode or a saved entry. Its position is read again here, because the button may have been drawn before the last watch.
export function play(item, chosen) {
  current?.layer.close();
  const saved = store.progressFor(item);
  const isSaved = saved && (!chosen || (chosen.season === saved.season && chosen.episode === saved.episode));
  const entry = isSaved ? { ...chosen, ...saved, total: chosen?.total } : chosen;
  let target = { item, season: entry?.season ?? 1, episode: entry?.episode ?? 1, episodeTitle: entry?.episodeTitle ?? null };
  let total = entry?.total ?? null;
  let resumeAt = resumePoint(entry);
  let startedAt = Date.now();
  let reported = null;
  let lastSaved = 0;
  let loads = 0;
  let hideTimer;
  let silentTimer;

  const frame = h('iframe', {
    title: `Video player, ${tmdb.titleOf(item)}`, allow: 'autoplay; fullscreen; encrypted-media; picture-in-picture', allowFullscreen: true,
  });
  const badge = h('span.secondary');
  const next = h('button.player-button', { type: 'button', onclick: () => goTo(target.season, target.episode + 1) }, h('span'), icon('next'));
  const cover = h('div.player-cover', {}, logoImage(52), wordmark(), h('span.spinner'), h('p.secondary', { role: 'status' }, `Preparing ${tmdb.titleOf(item)}...`));
  const silent = h('div.player-notice', { hidden: true, role: 'alert' },
    h('p', {}, 'The player has not answered. Check your connection, or reload the stream.'), button('Reload Stream', reload));
  const full = toggleFullScreen && iconButton('expand', 'Full screen (F11)', toggleFullScreen);
  const bar = h('div.player-bar', {},
    h('button.player-button', { type: 'button', 'aria-label': `Close player, playing ${tmdb.titleOf(item)}`, onclick: () => layer.close(), autofocus: true },
      icon('left'), h('span.player-title', {}, h('b', {}, tmdb.titleOf(item)), badge)),
    h('span.spacer'), next, full, iconButton('reload', 'Reload Stream', reload));
  const node = h('div.player', { tabIndex: -1, onpointermove: () => reveal(), onkeydown: () => reveal(), onfocusin: () => reveal() }, frame, cover, silent, bar);

  function reveal() {
    bar.classList.remove('is-hidden');
    clearTimeout(hideTimer);
    hideTimer = setTimeout(() => silent.hidden && bar.classList.add('is-hidden'), HIDE_AFTER);
  }

  function load() {
    silent.hidden = true;
    cover.hidden = false;
    reveal();
    const isTV = tmdb.isTV(item);
    const path = isTV ? `tv/${item.id}/${target.season}/${target.episode}` : `movie/${item.id}`;
    // subtitles.js reads the part after #. A change there alone would not load the page again, so every load is numbered.
    const subtitles = store.progressFor(item)?.subtitles;
    frame.src = `${HOST}/${path}?${OPTIONS}${resumeAt ? `&startAt=${Math.floor(resumeAt)}` : ''}&load=${loads += 1}${subtitles ? `#watchly=${encodeURIComponent(subtitles)}` : ''}`;
    badge.textContent = isTV ? (target.episodeTitle ? `S${target.season}:E${target.episode} · ${target.episodeTitle}` : `Season ${target.season} · Episode ${target.episode}`) : '';
    next.hidden = !(isTV && total && target.episode < total);
    next.firstChild.textContent = `Next Episode (E${target.episode + 1})`;
    clearTimeout(silentTimer);
    silentTimer = setTimeout(() => { silent.hidden = false; reveal(); }, SILENT_AFTER);
  }

  function reload() {
    resumeAt = reported?.watchedSeconds ?? resumeAt;
    load();
  }

  function answered() {
    clearTimeout(silentTimer);
    silent.hidden = true;
    cover.hidden = true;
  }

  function goTo(season, episode) {
    commit();
    target = { item, season, episode, episodeTitle: null };
    resumeAt = 0;
    reported = null;
    startedAt = Date.now();
    store.recordWatch(target, { progress: 0.12 });
    load();
  }

  function onMessage(event) {
    if (event.source !== frame.contentWindow) return;
    let payload = event.data;
    try {
      if (typeof payload === 'string') payload = JSON.parse(payload);
    } catch {
      return;
    }
    if (!payload || typeof payload !== 'object') return;
    if (payload.watchlySubtitles) return store.recordSubtitles(item, String(payload.watchlySubtitles));
    if (payload.watchlySubtitleFile) return store.recordSubtitleFile(tmdb.keyOf(item), String(payload.watchlySubtitleFile));
    if (payload.watchlySubtitleRequest) {
      subtitleFile(item).then((file) => frame.contentWindow?.postMessage({ watchlySubtitleFile: file }, new URL(HOST).origin));
      return;
    }
    answered();
    const data = payload.data ?? payload;
    const time = data.currentTime ?? data.progress?.watched;
    const duration = data.duration ?? data.progress?.duration;
    if (!(duration > 30) || !(time >= 0) || time < 1) return;
    if (Date.now() - lastSaved < 4000 && data.event !== 'pause' && data.event !== 'seeked') return;
    lastSaved = Date.now();
    const season = Number(data.season);
    const episode = Number(data.episode);
    // VidFast can move to the next episode by itself
    if (tmdb.isTV(item) && season && episode && (season !== target.season || episode !== target.episode)) {
      target = { item, season, episode, episodeTitle: null };
      badge.textContent = `Season ${season} · Episode ${episode}`;
      next.hidden = !(total && season === (entry?.season ?? 1) && episode < total);
      next.firstChild.textContent = `Next Episode (E${episode + 1})`;
    }
    reported = { progress: Math.min(0.96, Math.max(0.05, time / duration)), watchedSeconds: time, durationSeconds: duration };
    store.recordWatch(target, reported);
  }

  /// Without a report from the player, the time the player was open is the best estimate there is.
  function commit() {
    if (reported) return store.recordWatch(target, reported);
    const typical = tmdb.isTV(item) ? 2700 : 6300;
    const base = Math.max(0.12, entry?.progress ?? 0);
    store.recordWatch(target, { progress: Math.min(0.95, base + (Date.now() - startedAt) / 1000 / typical) });
  }

  // The frame's page is up even when it sends nothing, for example while it asks for a tap
  frame.addEventListener('load', () => { cover.hidden = true; });
  addEventListener('message', onMessage);
  const layer = openLayer(node, {
    onClose: () => {
      commit();
      removeEventListener('message', onMessage);
      clearTimeout(hideTimer);
      clearTimeout(silentTimer);
      frame.src = 'about:blank';
      setPlaying(false);
      current = null;
    },
  });
  current = { layer, reveal };
  setPlaying(true);
  store.recordWatch(target, { progress: Math.max(0.12, entry?.progress ?? 0) });
  load();

  if (tmdb.isTV(item) && !total) {
    tmdb.details(item).then((detail) => {
      total = detail.seasons?.find((season) => season.season_number === target.season)?.episode_count ?? null;
      next.hidden = !(total && target.episode < total);
    }).catch(() => {});
  }
}

onFullScreenChange((isFull) => document.body.classList.toggle('full-screen', isFull));
