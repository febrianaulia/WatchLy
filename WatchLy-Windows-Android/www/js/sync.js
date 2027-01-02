import * as store from './store.js';
import * as tmdb from './tmdb.js';
import { secrets, testAPI } from './platform.js';

// A publishable key is meant to be public. Row-level security in supabase/schema.sql protects the data.
const DEFAULT_URL = 'https://jhpkyebrktpokbzcziuz.supabase.co';
const DEFAULT_KEY = 'sb_publishable_Xxly8LIw87JfJZhJRw5I6w_bQoPRW4s';
const TOKEN_TIME = 'watchly.tokenUpdatedAt';

export const server = { url: DEFAULT_URL, key: DEFAULT_KEY };
let session = null;
let isSyncing = false;
let lastSynced = null;
let lastError = null;
let timer;
const listeners = new Set();
const announce = () => listeners.forEach((listener) => listener());

export function onChange(listener) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}
export const isSignedIn = () => session !== null;
export const status = () => ({ email: session?.email, isSyncing, lastSynced, lastError });

export async function restore() {
  server.url = (await secrets.get('supabaseURL')) || DEFAULT_URL;
  server.key = (await secrets.get('supabaseKey')) || DEFAULT_KEY;
  if (testAPI) server.url = new URL(testAPI).origin;
  tmdb.setToken(await secrets.get('tmdbToken'));
  try {
    session = JSON.parse(await secrets.get('session'));
  } catch {
    session = null;
  }
}

export async function saveServer(url, key) {
  const clean = url.trim().replace(/\/+$/, '');
  if (!/^https:\/\//.test(clean) || !key.trim()) throw new Error('Enter a project URL that starts with https:// and its publishable key.');
  Object.assign(server, { url: clean, key: key.trim() });
  await secrets.set('supabaseURL', server.url);
  await secrets.set('supabaseKey', server.key);
}

export async function saveToken(value, updatedAt = Date.now()) {
  tmdb.setToken(value);
  await secrets.set('tmdbToken', tmdb.currentToken());
  localStorage.setItem(TOKEN_TIME, updatedAt);
  if (session) schedule();
}

async function call(path, { method = 'POST', body, bearer, prefer } = {}, fallback) {
  const headers = { apikey: server.key, 'Content-Type': 'application/json' };
  if (bearer) headers.Authorization = `Bearer ${bearer}`;
  if (prefer) headers.Prefer = prefer;
  let response;
  try {
    response = await fetch(`${server.url}/${path}`, { method, headers, body: body && JSON.stringify(body) });
  } catch {
    throw new Error('The sync server could not be reached. Check your connection and try again.');
  }
  const text = await response.text();
  let data = null;
  try {
    data = JSON.parse(text);
  } catch { /* an empty reply is normal for writes */ }
  if (!response.ok) throw new Error(data?.error_description ?? data?.msg ?? data?.message ?? fallback);
  return data;
}

async function keepSession(reply, email) {
  session = {
    accessToken: reply.access_token,
    refreshToken: reply.refresh_token,
    userId: reply.user?.id ?? session?.userId,
    email: reply.user?.email ?? email ?? session?.email,
    expiresAt: Date.now() + (reply.expires_in ?? 3600) * 1000,
  };
  await secrets.set('session', JSON.stringify(session));
  announce();
}

export async function signIn(email, password) {
  const address = email.trim().toLowerCase();
  if (!address || !password) throw new Error('Enter your email and password.');
  const reply = await call('auth/v1/token?grant_type=password', { body: { email: address, password } },
    'Sign in failed. Check your email and password.');
  await keepSession(reply, address);
  await sync();
}

/// Returns false when the server wants the address confirmed first.
export async function signUp(email, password) {
  const address = email.trim().toLowerCase();
  if (!address || password.length < 6) throw new Error('Enter a valid email and a password with at least 6 characters.');
  const reply = await call('auth/v1/signup', { body: { email: address, password } }, 'Could not create the account. Try again.');
  if (!reply?.access_token) return false;
  await keepSession(reply, address);
  await sync();
  return true;
}

export async function signOut() {
  clearTimeout(timer);
  const bearer = session?.accessToken;
  session = null;
  lastSynced = lastError = null;
  await secrets.remove('session');
  announce();
  if (bearer) await call('auth/v1/logout', { bearer }).catch(() => {});
}

async function freshSession() {
  if (session.expiresAt - Date.now() > 90_000) return session;
  const reply = await call('auth/v1/token?grant_type=refresh_token', { body: { refresh_token: session.refreshToken } },
    'Session expired. Sign in again to sync.');
  await keepSession(reply);
  return session;
}

export function schedule() {
  if (!session) return;
  clearTimeout(timer);
  timer = setTimeout(sync, 1200);
}

export async function sync() {
  if (!session || isSyncing) return;
  isSyncing = true;
  lastError = null;
  announce();
  try {
    const { userId, email, accessToken: bearer } = await freshSession();
    const read = (table, filter = '') => call(`rest/v1/${table}?user_id=eq.${userId}&select=*${filter}`, { method: 'GET', bearer }, `Could not read ${table}.`);
    const write = (table, rows, conflict) => rows.length && call(`rest/v1/${table}?on_conflict=${conflict}`,
      { body: rows, bearer, prefer: 'resolution=merge-duplicates,return=minimal' }, `Could not save ${table}.`);

    await syncToken((await read('watchly_profiles'))[0], userId, email, write);
    await write('watchly_progress', store.mergeProgress(await read('watchly_progress', '&media_key=not.like.subtitles:*'), userId), 'user_id,media_key');
    for (const key of store.pendingFiles()) {
      const row = store.fileRow(userId, key);
      await write('watchly_progress', [row], 'user_id,media_key');
      if (store.fileFor(key) === row.episode_title) store.setPending(key, false);
    }
    await write('watchly_library', store.mergeLibrary(await read('watchly_library'), userId), 'user_id,media_key,list_type');
    lastSynced = Date.now();
  } catch (error) {
    lastError = error.message;
  } finally {
    isSyncing = false;
    announce();
  }
}

/// The file added by hand for this title: from this device, or from the account if the settings name a newer one.
export async function subtitleFile(item) {
  const key = tmdb.keyOf(item);
  const wanted = JSON.parse(store.progressFor(item)?.subtitles ?? '{}').upload?.id;
  const local = store.fileFor(key);
  if (local && JSON.parse(local).id === wanted) return local;
  if (!session) return null;
  try {
    const { userId, accessToken: bearer } = await freshSession();
    const [row] = await call(`rest/v1/watchly_progress?user_id=eq.${userId}&media_key=eq.subtitles:${key}&select=*`, { method: 'GET', bearer }, 'Could not read the subtitle file.');
    if (!row?.episode_title) return null;
    store.recordSubtitleFile(key, row.episode_title, true);
    return row.episode_title;
  } catch {
    return null;
  }
}

async function syncToken(profile, userId, email, write) {
  const local = tmdb.currentToken();
  const localTime = Number(localStorage.getItem(TOKEN_TIME)) || 0;
  const remote = profile?.tmdb_token?.trim() ?? '';
  const remoteTime = Date.parse(profile?.updated_at ?? '') || 0;
  if (remote && (!local || remoteTime > localTime + 500)) {
    tmdb.setToken(remote);
    await secrets.set('tmdbToken', remote);
    localStorage.setItem(TOKEN_TIME, remoteTime);
  } else if (local && local !== remote) {
    const updated_at = new Date(localTime || Date.now()).toISOString();
    await write('watchly_profiles', [{ user_id: userId, email, tmdb_token: local, updated_at }], 'user_id');
  }
}
