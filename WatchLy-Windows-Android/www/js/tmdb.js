import { testAPI } from './platform.js';

const API = testAPI ?? 'https://api.themoviedb.org/3';
const IMAGES = 'https://image.tmdb.org/t/p';
const FIELDS = ['id', 'title', 'name', 'overview', 'poster_path', 'backdrop_path', 'vote_average', 'release_date',
  'first_air_date', 'media_type', 'genre_ids', 'original_language', 'popularity'];

export const image = (path, size) => (path ? `${IMAGES}/${size}${path}` : null);
export const isTV = (item) => item.media_type === 'tv' || (!item.title && Boolean(item.name));
export const typeOf = (item) => (isTV(item) ? 'tv' : 'movie');
/// Movie and series ids overlap on TMDB, so the type is part of the key. The Apple apps use the same key for sync.
export const keyOf = (item) => `${typeOf(item)}-${item.id}`;
export const titleOf = (item) => item.title ?? item.name ?? 'Untitled';
export const dateOf = (item) => item.release_date || item.first_air_date || '';
export const yearOf = (item) => dateOf(item).slice(0, 4);

export class APIError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

let token = '';
export const setToken = (value) => { token = (value ?? '').trim(); };
export const hasToken = () => token !== '';
export const currentToken = () => token;

async function get(path, params = {}, bearer = token) {
  const query = new URLSearchParams(params);
  let response;
  try {
    response = await fetch(`${API}/${path}?${query}`, {
      headers: { Authorization: `Bearer ${bearer}`, accept: 'application/json' },
    });
  } catch {
    throw new APIError(0, 'TMDB could not be reached. Check your connection and try again.');
  }
  if (response.ok) return response.json();
  throw new APIError(response.status, response.status === 401
    ? 'Your TMDB token is invalid or expired. Update it in Settings.'
    : `TMDB request failed (HTTP ${response.status}). Try again.`);
}

export async function validateToken(candidate) {
  const clean = candidate.trim();
  if (!clean) throw new APIError(401, 'Enter your TMDB Read Access Token to continue.');
  try {
    await get('configuration', {}, clean);
  } catch (error) {
    if (error.status === 401) throw new APIError(401, 'Invalid TMDB token. Use the long API Read Access Token.');
    throw error;
  }
}

/// Keeps the fields the Apple apps store, so a synced item reads the same everywhere.
export function trimItem(item, type) {
  const kept = Object.fromEntries(FIELDS.filter((field) => item[field] != null).map((field) => [field, item[field]]));
  if (!kept.media_type && type) kept.media_type = type;
  return kept;
}

async function items(path, params, type) {
  const data = await get(path, params);
  return data.results.filter((item) => item.media_type !== 'person').map((item) => trimItem(item, type));
}

const typeFrom = (path) => (path.startsWith('movie') ? 'movie' : path.startsWith('tv') ? 'tv' : undefined);
export const list = (path, page = 1) => items(path, { page }, typeFrom(path));
export const discover = (type, filters, page = 1) =>
  items(`discover/${type}`, { ...filters, sort_by: 'popularity.desc', include_adult: 'false', page }, type);
export const search = (query) => items('search/multi', { query, include_adult: 'false' });
export const genres = async (type) => (await get(`genre/${type}/list`)).genres;
export const season = async (id, number) => (await get(`tv/${id}/season/${number}`)).episodes;

/// At most `size` requests at once: a page of cards would otherwise ask for a hundred image lists together.
function limiter(size) {
  let active = 0;
  const waiting = [];
  return async (task) => {
    if (active >= size) await new Promise((resolve) => waiting.push(resolve));
    active += 1;
    try {
      return await task();
    } finally {
      active -= 1;
      waiting.shift()?.();
    }
  };
}

const detailCache = new Map();
export function details(item) {
  const key = keyOf(item);
  if (!detailCache.has(key)) {
    const rating = isTV(item) ? 'content_ratings' : 'release_dates';
    const request = get(`${typeOf(item)}/${item.id}`, {
      append_to_response: `images,credits,videos,recommendations,similar,${rating}`,
      include_image_language: 'en,null',
    });
    detailCache.set(key, request);
    request.catch(() => detailCache.delete(key));
    if (detailCache.size > 60) detailCache.delete(detailCache.keys().next().value);
  }
  return detailCache.get(key);
}

function logoScore(logo) {
  const language = { en: 12, id: 4 }[logo.iso_639_1] ?? (logo.iso_639_1 == null ? 8 : 0);
  const fits = logo.aspect_ratio >= 1.35 && logo.aspect_ratio <= 5.5;
  return (logo.vote_average ?? 0) + language + (fits ? 4 : 0);
}

export function bestLogo(images) {
  const usable = (images?.logos ?? []).filter((logo) => logo.file_path.toLowerCase().endsWith('.png'));
  const best = usable.sort((a, b) => logoScore(b) - logoScore(a))[0];
  return best ? image(best.file_path, 'w500') : null;
}

export function textlessPoster(images) {
  return image(images?.posters?.find((poster) => poster.iso_639_1 == null)?.file_path, 'w780');
}

const artworkCache = new Map();
const artworkSlot = limiter(6);

/// TMDB tags a backdrop with a language only when the image has text on it, which is how titled artwork is found.
export function artwork(item) {
  const key = keyOf(item);
  if (!artworkCache.has(key)) {
    const request = artworkSlot(async () => {
      const images = await get(`${typeOf(item)}/${item.id}/images`, { include_image_language: 'en,id,null' });
      const languages = item.original_language === 'id' ? ['id', 'en'] : ['en'];
      for (const language of languages) {
        const titled = images.backdrops?.find((backdrop) =>
          backdrop.iso_639_1 === language && backdrop.aspect_ratio >= 1.7 && backdrop.aspect_ratio <= 1.85);
        if (titled) return { url: image(titled.file_path, 'w780'), logo: null, hasTitle: true };
      }
      return { url: plainArtwork(item), logo: bestLogo(images), hasTitle: false };
    });
    artworkCache.set(key, request);
    request.catch(() => artworkCache.delete(key));
  }
  return artworkCache.get(key).catch(() => ({ url: plainArtwork(item), logo: null, hasTitle: false }));
}

const plainArtwork = (item) => image(item.backdrop_path, 'w780') ?? image(item.poster_path, 'w500');

// Facts from a details response

export function certification(detail) {
  const regions = detail.release_dates?.results ?? detail.content_ratings?.results ?? [];
  const label = (region) => (region?.rating ?? region?.release_dates?.find((entry) => entry.certification.trim())?.certification ?? '').trim();
  for (const code of ['US', 'ID', 'GB']) {
    const found = label(regions.find((region) => region.iso_3166_1 === code));
    if (found) return found;
  }
  return regions.map(label).find(Boolean) ?? null;
}

const counted = (number, word) => `${number} ${word}${number === 1 ? '' : 's'}`;

export function lengthLabel(detail) {
  if (detail.number_of_seasons > 1) return counted(detail.number_of_seasons, 'Season');
  if (detail.number_of_episodes > 0) return counted(detail.number_of_episodes, 'Episode');
  if (!(detail.runtime > 0)) return null;
  const hours = Math.floor(detail.runtime / 60);
  return hours ? `${hours}h ${detail.runtime % 60}m` : `${detail.runtime}m`;
}

export function trailers(detail) {
  const rank = (video) => (video.official ? 10 : 0) + ({ Trailer: 6, Teaser: 4, Clip: 2 }[video.type] ?? 1);
  return (detail.videos?.results ?? [])
    .filter((video) => video.site.toLowerCase() === 'youtube')
    .sort((a, b) => rank(b) - rank(a))
    .slice(0, 3);
}

export function related(detail, type) {
  const seen = new Set([detail.id]);
  return [...(detail.recommendations?.results ?? []), ...(detail.similar?.results ?? [])]
    .filter((item) => item.media_type !== 'person' && (item.backdrop_path || item.poster_path))
    .filter((item) => !seen.has(item.id) && seen.add(item.id))
    .map((item) => trimItem(item, type));
}

export function people(detail) {
  const names = (list) => [...new Set(list.map((person) => person.name))];
  const crew = detail.credits?.crew ?? [];
  const makers = detail.created_by?.length ? detail.created_by : crew.filter((person) => person.job === 'Director');
  return {
    cast: names(detail.credits?.cast ?? []),
    makers: names(makers).slice(0, 2),
    writers: names(crew.filter((person) => ['Writer', 'Screenplay', 'Story'].includes(person.job))).slice(0, 3),
  };
}
