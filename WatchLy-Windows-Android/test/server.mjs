// Stands in for TMDB, Supabase, and VidFast during tests: node test/server.mjs [catalog.json] [port]
import { createServer } from 'node:http';
import { readFileSync } from 'node:fs';
import { extname, join, normalize } from 'node:path';

const catalog = JSON.parse(readFileSync(process.argv[2] ?? new URL('sample-catalog.json', import.meta.url)));
const port = Number(process.argv[3] ?? 8766);
const root = new URL('../www/', import.meta.url).pathname;
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png' };
const tables = { watchly_profiles: [], watchly_progress: [], watchly_library: [] };
const keys = { watchly_profiles: ['user_id'], watchly_progress: ['media_key'], watchly_library: ['media_key', 'list_type'] };
let mode = 'ok';

const player = `<!doctype html><body style="margin:0;height:100vh;background:linear-gradient(135deg,#234,#412);color:#fff;font:600 24px sans-serif;display:grid;place-items:center">Test player<script>
let t = Number(new URLSearchParams(location.search).get('startAt')) || 600;
parent.postMessage({ watchlySubtitles: '{"timing":2.5,"upload":{"id":"7"}}' }, '*');
if (!location.hash) parent.postMessage({ watchlySubtitleFile: '{"id":"7","data":"abc"}' }, '*');
setInterval(() => parent.postMessage({ type: 'PLAYER_EVENT', data: { event: 'timeupdate', currentTime: ++t, duration: 3600 } }, '*'), 1000)</script>`;

const byPath = new Map(Object.keys(catalog).map((key) => [key.split('?')[0], key]));

function tmdb(url) {
  const query = [...url.searchParams].sort(([a], [b]) => a.localeCompare(b)).map((pair) => pair.join('=')).join('&');
  const exact = catalog[`${url.pathname}?${query}`];
  if (exact) return exact;
  if (Number(url.searchParams.get('page') ?? 1) > 1) return { results: [] };
  if (url.pathname === '/3/search/multi') {
    const text = url.searchParams.get('query').toLowerCase();
    const all = Object.values(catalog).flatMap((entry) => entry.results ?? []).filter((item) => (item.title ?? item.name ?? '').toLowerCase().includes(text));
    return { results: [...new Map(all.map((item) => [item.id, item])).values()].map((item) => ({ ...item, media_type: item.title ? 'movie' : 'tv' })) };
  }
  if (url.pathname.startsWith('/3/discover/')) return { results: [] };
  const samePath = catalog[byPath.get(url.pathname)];
  return samePath ?? (url.pathname.endsWith('/images') ? { backdrops: [], logos: [], posters: [] } : undefined);
}

createServer(async (request, response) => {
  const url = new URL(request.url, `http://${request.headers.host}`);
  let body = '';
  for await (const chunk of request) body += chunk;
  const send = (status, data, type = 'application/json') => {
    response.writeHead(status, { 'Content-Type': type, 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*', 'Access-Control-Allow-Methods': '*' });
    response.end(type === 'application/json' ? JSON.stringify(data) : data);
  };
  if (request.method === 'OPTIONS') return send(204, {});
  if (url.pathname === '/__mode') return send(200, { mode: (mode = url.searchParams.get('set')) });
  if (url.pathname === '/__tables') return send(200, tables);
  if (url.pathname === '/__flow.js') return send(200, readFileSync(new URL('flow.js', import.meta.url)), 'text/javascript');
  if (url.pathname.startsWith('/player/')) return send(200, mode === 'silent' ? '<body>' : player, 'text/html');
  if (url.pathname.startsWith('/auth/')) {
    if (body.includes('wrong')) return send(400, { error_description: 'Invalid login credentials' });
    return send(200, { access_token: 'a', refresh_token: 'r', expires_in: 3600, user: { id: 'test-user', email: 'tester@example.com' } });
  }
  if (url.pathname.startsWith('/rest/v1/')) {
    const table = url.pathname.split('/').at(-1);
    if (request.method === 'GET') {
      const filter = url.searchParams.get('media_key') ?? '';
      const isFile = (row) => row.media_key.startsWith('subtitles:');
      return send(200, tables[table].filter((row) => (filter.startsWith('eq.') ? row.media_key === filter.slice(3) : !filter || !isFile(row))));
    }
    for (const row of JSON.parse(body)) {
      const same = (other) => keys[table].every((key) => other[key] === row[key]);
      tables[table] = [...tables[table].filter((other) => !same(other)), row];
    }
    return send(201, {});
  }
  if (url.pathname.startsWith('/3/')) {
    if (request.headers.authorization === 'Bearer bad') return send(401, {});
    if (mode === 'fail') return send(500, {});
    if (url.pathname === '/3/configuration') return send(200, {});
    const data = tmdb(url);
    return data ? send(200, data) : send(404, {});
  }
  try {
    const path = join(root, normalize(url.pathname === '/' ? '/index.html' : url.pathname));
    let file = readFileSync(path);
    // The browser has no shell to say where the test server is
    if (path.endsWith('index.html')) file = String(file).replace('<script type', '<script src="/__test.js"></script><script type');
    send(200, file, types[extname(path)] ?? 'application/octet-stream');
  } catch {
    if (url.pathname === '/__test.js') return send(200, `window.watchlyTestAPI = location.origin + '/3'`, 'text/javascript');
    send(404, {});
  }
}).listen(port, '127.0.0.1', () => console.log(`Test server on http://127.0.0.1:${port}`));
