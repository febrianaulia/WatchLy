// Runs test/flow.js inside a running app over the Chrome DevTools protocol and saves screenshots to test/output
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';

export const pause = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));
const output = new URL('output/', import.meta.url);
const ANSWER_WITHIN = 90_000;

export function save(name, picture) {
  mkdirSync(output, { recursive: true });
  writeFileSync(new URL(`${name}.png`, output), picture);
}

export async function connect(port) {
  for (let attempt = 0; attempt < 60; attempt += 1) {
    await pause(1000);
    const pages = await fetch(`http://127.0.0.1:${port}/json`).then((reply) => reply.json()).catch(() => []);
    const page = pages.find((entry) => entry.type === 'page' && /^(watchly|https):/.test(entry.url));
    if (page) return open(page.webSocketDebuggerUrl);
  }
  throw new Error('The app did not open a page');
}

async function open(address) {
  const socket = new WebSocket(address);
  await new Promise((resolve, reject) => { socket.onopen = resolve; socket.onerror = reject; });
  const waiting = new Map();
  const errors = [];
  let id = 0;
  socket.onmessage = ({ data }) => {
    const message = JSON.parse(data);
    if (message.method === 'Runtime.exceptionThrown') errors.push(message.params.exceptionDetails.exception?.description ?? message.params.exceptionDetails.text);
    waiting.get(message.id)?.(message);
  };
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    id += 1;
    setTimeout(reject, ANSWER_WITHIN, new Error(`The app did not answer ${method} in time`));
    waiting.set(id, (message) => (message.error ? reject(new Error(message.error.message)) : resolve(message.result)));
    socket.send(JSON.stringify({ id, method, params }));
  });
  await send('Runtime.enable');

  const evaluate = async (expression) => {
    const { result, exceptionDetails } = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true, userGesture: true });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
    return result.value;
  };
  const screenshot = async (name) => {
    const { data } = await send('Page.captureScreenshot', { format: 'png' });
    save(name, Buffer.from(data, 'base64'));
  };
  return { evaluate, screenshot, errors, close: () => socket.close() };
}

/// Checks the main paths, then leaves the app on Home with nothing open.
export async function checkFlow(page, name) {
  const source = readFileSync(new URL('flow.js', import.meta.url), 'utf8').replace('export async function run', 'async function run');
  const seen = await page.evaluate(`(async () => { ${source}\nreturn run(); })()`).catch(async (error) => {
    await page.screenshot(`${name}-failed`);
    throw error;
  });
  console.log(JSON.stringify(seen, null, 1));
  const failed = Object.entries({
    'saving from the featured card adds a My List row': seen.saveFromHero,
    'a title opens as a dialog over an inert page': seen.title.label && seen.title.inert && seen.title.related > 0,
    'Escape closes it': seen.escapeCloses,
    'every tab opens': seen.tabs.length === 4,
    'search finds titles': seen.search > 0,
    'search says when nothing matches': seen.none.startsWith('Nothing found'),
    'a genre fills a grid': seen.genre > 0,
    'the player opens and closes': seen.player.includes('/player/movie/') && seen.closed,
    'a film continues where it stopped': Number(seen.resumed.match(/startAt=(\d+)/)?.[1]) > 600,
    'subtitle settings come back with the film': !seen.player.includes('#') && decodeURIComponent(seen.resumed).endsWith('#watchly={"timing":2.5,"upload":{"id":"7"}}'),
    'an added subtitle file reaches the account and another device': seen.subtitleFile,
    'watched time is saved': /^\d+ of 60m$/.test(seen.watched),
    'Continue Watching can be cleared': seen.cleared,
    'Settings signs in and out': seen.account,
    'the opening ends by itself': seen.introEnded,
    'Settings and About open and close': seen.dialogs === 2 && seen.allClosed,
    'no script errors': page.errors.length === 0,
  }).filter(([, passed]) => !passed).map(([check]) => check);
  if (failed.length) throw new Error(`Failed: ${failed.join('; ')} ${page.errors.join(' | ')}`);
  console.log('All checks passed');
}

/// Pictures for the README, with every image on screen loaded first.
export async function tour(page, name) {
  // Ready means no unfinished picture on screen and the same size twice in a row, because a phone is still turning after the player
  const loaded = `(async () => {
    let size;
    for (let calm = 0, tries = 0; calm < 4 && tries < 120; tries += 1) {
      await new Promise((resolve) => setTimeout(resolve, 300));
      const shown = [...document.querySelectorAll('img, .artwork-title.waiting')].filter((node) => {
        const { top, bottom, left, right } = node.getBoundingClientRect();
        return bottom > 0 && top < innerHeight && right > 0 && left < innerWidth && right > left;
      });
      const isReady = shown.every((node) => node.complete) && size === innerWidth;
      size = innerWidth;
      calm = isReady ? calm + 1 : 0;
    }
  })()`;
  const click = (selector) => `document.querySelector(${JSON.stringify(selector)}).click();`;
  const tab = (label) => `[...document.querySelectorAll('.tabs button, .tab-bar button')].find((b) => b.offsetParent && b.textContent.trim() === '${label}').click();`;
  const shots = {
    home: tab('Home'),
    rows: `scrollTo(0, [...document.querySelectorAll('.rail')].find((r) => r.textContent.startsWith('Top 10 Movies')).offsetTop - 110);`,
    popular: tab('New & Popular'),
    title: `${tab('Home')} ${click('.hero .button.grey')}`,
  };
  for (const [shot, script] of Object.entries(shots)) {
    await page.evaluate(`${script}; ${loaded}`);
    await page.screenshot(`${name}-${shot}`);
  }
  await page.evaluate(`window.watchlyBack()`);
}
