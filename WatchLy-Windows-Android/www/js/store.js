import { isTV, keyOf } from './tmdb.js';

const DATA_KEY = 'watchly.library.v1';
const HISTORY_LIMIT = 20;

const FILE_KEY = 'watchly.subtitles.';

const empty = () => ({
  // Titles whose subtitle file changed here and has not reached the account yet
  pendingFiles: [],
  myList: [],
  continueWatching: [],
  likes: [],
  // Milliseconds per media key. Removals are kept so another device does not bring a deleted title back.
  meta: { progressRemoved: {}, listUpdated: {}, listRemoved: {}, likeUpdated: {}, likeRemoved: {} },
});

let data = load();
const listeners = new Set();

function load() {
  try {
    return { ...empty(), ...JSON.parse(localStorage.getItem(DATA_KEY)) };
  } catch {
    return empty();
  }
}

function save(isLocalChange = true) {
  localStorage.setItem(DATA_KEY, JSON.stringify(data));
  listeners.forEach((listener) => listener(isLocalChange));
}

export function onChange(listener) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}
export const myList = () => data.myList;
export const continueWatching = () => data.continueWatching;
export const likeCount = () => data.likes.length;
export const isSaved = (item) => data.myList.some((saved) => keyOf(saved) === keyOf(item));
export const isLiked = (item) => data.likes.includes(keyOf(item));
export const progressFor = (item) => data.continueWatching.find((entry) => keyOf(entry.item) === keyOf(item));

function mark(updated, removed, key, isActive) {
  delete data.meta[isActive ? removed : updated][key];
  data.meta[isActive ? updated : removed][key] = Date.now();
}

export function toggleSaved(item) {
  const key = keyOf(item);
  const wasSaved = isSaved(item);
  data.myList = data.myList.filter((saved) => keyOf(saved) !== key);
  if (!wasSaved) data.myList.unshift(item);
  mark('listUpdated', 'listRemoved', key, !wasSaved);
  save();
  return !wasSaved;
}

export function toggleLiked(item) {
  const key = keyOf(item);
  const wasLiked = isLiked(item);
  data.likes = wasLiked ? data.likes.filter((liked) => liked !== key) : [...data.likes, key];
  mark('likeUpdated', 'likeRemoved', key, !wasLiked);
  save();
  return !wasLiked;
}

const clamp = (value, low, high) => Math.min(high, Math.max(low, value));

export function recordWatch(target, { progress, watchedSeconds, durationSeconds } = {}) {
  const key = keyOf(target.item);
  const previous = progressFor(target.item);
  const same = previous && previous.season === target.season && previous.episode === target.episode ? previous : null;
  const fallback = same ? clamp(same.progress, 0.12, 0.95) : 0.14;
  const entry = {
    item: target.item,
    season: target.season,
    episode: target.episode,
    episodeTitle: target.episodeTitle ?? same?.episodeTitle ?? null,
    progress: progress > 0 ? clamp(progress, 0.06, 0.96) : fallback,
    watchedSeconds: watchedSeconds ?? same?.watchedSeconds ?? null,
    durationSeconds: durationSeconds ?? same?.durationSeconds ?? null,
    lastWatched: Date.now(),
    subtitles: previous?.subtitles ?? null,
  };
  data.continueWatching = [entry, ...data.continueWatching.filter((other) => keyOf(other.item) !== key)].slice(0, HISTORY_LIMIT);
  delete data.meta.progressRemoved[key];
  save();
}

/// What subtitles.js reported for this title, kept as text and passed back to it unchanged.
export function recordSubtitles(item, subtitles) {
  const entry = progressFor(item);
  if (!entry) return;
  Object.assign(entry, { subtitles, lastWatched: Date.now() });
  save();
}

// Subtitle files added by hand

export const fileFor = (key) => localStorage.getItem(FILE_KEY + key);
export const pendingFiles = () => data.pendingFiles;

export function setPending(key, isPending) {
  data.pendingFiles = [...data.pendingFiles.filter((other) => other !== key), ...(isPending ? [key] : [])];
  save(isPending);
}

/// Null removes the file, here and with the next sync from the account.
export function recordSubtitleFile(key, file, isFromAccount = false) {
  if (file === null) {
    localStorage.removeItem(FILE_KEY + key);
  } else {
    try {
      localStorage.setItem(FILE_KEY + key, file);
    } catch {
      // Storage is full. Files the account already has can be fetched again.
      for (const name of Object.keys(localStorage)) {
        if (name.startsWith(FILE_KEY) && !data.pendingFiles.includes(name.slice(FILE_KEY.length))) localStorage.removeItem(name);
      }
      localStorage.setItem(FILE_KEY + key, file);
    }
  }
  if (!isFromAccount) setPending(key, true);
}

function forgetFile(entry) {
  if (entry?.subtitles?.includes('"upload"')) recordSubtitleFile(keyOf(entry.item), null);
}

export function removeProgress(item) {
  const key = keyOf(item);
  forgetFile(progressFor(item));
  data.continueWatching = data.continueWatching.filter((entry) => keyOf(entry.item) !== key);
  data.meta.progressRemoved[key] = Date.now();
  save();
}

export function clearProgress() {
  for (const entry of data.continueWatching) {
    data.meta.progressRemoved[keyOf(entry.item)] = Date.now();
    forgetFile(entry);
  }
  data.continueWatching = [];
  save();
}

export function clearMyList() {
  for (const item of data.myList) mark('listUpdated', 'listRemoved', keyOf(item), false);
  data.myList = [];
  save();
}

export function episodeLabel(entry) {
  if (!isTV(entry.item)) return null;
  return `S${entry.season}:E${entry.episode}${entry.episodeTitle ? ` “${entry.episodeTitle}”` : ''}`;
}

export function timeLabel(entry) {
  if (entry.watchedSeconds == null || !(entry.durationSeconds >= 60)) return null;
  const total = Math.round(entry.durationSeconds / 60);
  return `${Math.min(Math.floor(entry.watchedSeconds / 60), total)} of ${total}m`;
}

// Cloud merge: the newer side wins, with half a second of slack because servers round timestamps.
// These rules match WatchLyStore in the Apple apps and must stay in step with them.

const SLACK = 500;
const time = (text) => Date.parse(text ?? '') || 0;
const stamp = (milliseconds) => new Date(milliseconds).toISOString();
const keysOf = (...groups) => new Set(groups.flatMap((group) => [...group]));

export function mergeProgress(rows, userId) {
  const remote = new Map(rows.map((row) => [row.media_key, row]));
  const local = new Map(data.continueWatching.map((entry) => [keyOf(entry.item), entry]));
  const removed = data.meta.progressRemoved;
  // Versions from before subtitle files took a file row for a removed title. Sent back, it would erase the file.
  for (const key of Object.keys(removed)) if (key.startsWith('subtitles:')) delete removed[key];
  const merged = [];
  const push = [];

  for (const key of keysOf(remote.keys(), local.keys(), Object.keys(removed))) {
    const row = remote.get(key);
    const entry = local.get(key);
    const removedAt = removed[key];
    const localTime = entry?.lastWatched ?? removedAt ?? 0;
    const remoteTime = time(row?.last_watched);

    if (row && remoteTime > localTime + SLACK) {
      if (row.is_deleted) {
        removed[key] = remoteTime;
      } else if (row.item_json) {
        delete removed[key];
        const { watchly_subtitles: subtitles = null, ...item } = row.item_json;
        merged.push({
          item,
          subtitles,
          season: row.season,
          episode: row.episode,
          episodeTitle: row.episode_title,
          progress: row.progress,
          watchedSeconds: row.watched_seconds,
          durationSeconds: row.duration_seconds,
          lastWatched: remoteTime,
        });
      }
    } else if (entry) {
      merged.push(entry);
      if (!row || localTime > remoteTime + SLACK) push.push(progressRow(userId, key, entry));
    } else if (removedAt && (!row || !row.is_deleted || removedAt > remoteTime + SLACK)) {
      push.push(progressRow(userId, key, null, removedAt));
    }
  }

  data.continueWatching = merged.sort((a, b) => b.lastWatched - a.lastWatched).slice(0, HISTORY_LIMIT);
  save(false);
  return push;
}

// The subtitle settings travel inside item_json, so databases set up before they existed need no new column
/// A subtitle file is a row of its own, so it is not sent again with every saved position. Marked as deleted and with the
/// file in a text column, it is ignored by WatchLy versions from before this existed and needs no new table.
export const fileRow = (userId, key) => ({ ...progressRow(userId, `subtitles:${key}`, null, Date.now()), episode_title: fileFor(key) });

const progressRow = (userId, key, entry, removedAt) => ({
  user_id: userId,
  media_key: key,
  item_json: entry ? { ...entry.item, ...(entry.subtitles && { watchly_subtitles: entry.subtitles }) } : null,
  season: entry?.season ?? 1,
  episode: entry?.episode ?? 1,
  episode_title: entry?.episodeTitle ?? null,
  progress: entry?.progress ?? 0,
  watched_seconds: entry?.watchedSeconds ?? null,
  duration_seconds: entry?.durationSeconds ?? null,
  last_watched: stamp(entry?.lastWatched ?? removedAt),
  is_deleted: !entry,
});

export function mergeLibrary(rows, userId) {
  const push = [];
  const items = new Map(data.myList.map((item) => [keyOf(item), item]));
  const list = mergeMarks(rows, 'my_list', items, 'listUpdated', 'listRemoved', userId, push);
  data.myList = list.sort((a, b) => b.updated - a.updated).map((entry) => entry.item);

  const likes = new Map(data.likes.map((key) => [key, null]));
  data.likes = mergeMarks(rows, 'liked', likes, 'likeUpdated', 'likeRemoved', userId, push).map((entry) => entry.key);
  save(false);
  return push;
}

function mergeMarks(rows, listType, local, updatedField, removedField, userId, push) {
  const updated = data.meta[updatedField];
  const removed = data.meta[removedField];
  const remote = new Map(rows.filter((row) => row.list_type === listType).map((row) => [row.media_key, row]));
  const merged = [];
  const row = (key, item, at, isDeleted) => ({
    user_id: userId, media_key: key, list_type: listType, item_json: item, updated_at: stamp(at), is_deleted: isDeleted,
  });

  for (const key of keysOf(remote.keys(), local.keys(), Object.keys(removed))) {
    const other = remote.get(key);
    const isLocal = local.has(key);
    const localTime = isLocal ? (updated[key] ?? 1000) : (removed[key] ?? 0);
    const remoteTime = time(other?.updated_at);

    if (other && remoteTime > localTime + SLACK) {
      if (other.is_deleted) {
        removed[key] = remoteTime;
        delete updated[key];
      } else if (listType === 'liked' || other.item_json) {
        updated[key] = remoteTime;
        delete removed[key];
        merged.push({ key, item: other.item_json, updated: remoteTime });
      }
    } else if (isLocal) {
      const at = updated[key] ?? Date.now();
      updated[key] = at;
      merged.push({ key, item: local.get(key), updated: at });
      if (!other || other.is_deleted || at > remoteTime + SLACK) push.push(row(key, local.get(key), at, false));
    } else if (removed[key] && (!other || !other.is_deleted || removed[key] > remoteTime + SLACK)) {
      push.push(row(key, null, removed[key], true));
    }
  }
  return merged;
}
