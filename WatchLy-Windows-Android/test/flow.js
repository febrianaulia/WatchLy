// Drives the main paths of the app against test/server.mjs and returns what it saw
export async function run() {
  const pause = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));
  const one = (selector) => document.querySelector(selector);
  const all = (selector) => [...document.querySelectorAll(selector)];
  const named = (text) => all('button').find((button) => button.textContent.trim() === text);
  const key = (name, options = {}) => dispatchEvent(new KeyboardEvent('keydown', { key: name, cancelable: true, ...options }));
  const until = async (what, test) => {
    for (let tries = 0; tries < 200; tries += 1) {
      const value = test();
      if (value) return value;
      await pause(100);
    }
    throw new Error(`Waited too long for ${what}. The page says: ${document.body.innerText.slice(0, 300)}`);
  };
  const type = (input, text) => { input.value = text; input.dispatchEvent(new Event('input')); };
  const seen = {};

  await until('the first page', () => named('TMDB Token Only') ?? one('.hero'));
  if (!one('.hero')) {
    named('TMDB Token Only').click();
    one('input').value = 'test-token';
    named('Connect TMDB').click();
  }
  await until('Home', () => one('.hero') && all('.rail').length > 5);

  one('.hero .icon-button.outlined').click();
  seen.saveFromHero = Boolean(await until('the My List row', () => all('.rail h2').some((heading) => heading.textContent === 'My List')));

  all('.rail .card')[1].click();
  await until('related titles', () => all('.related-card').length);
  seen.title = { label: one('.dialog').getAttribute('aria-label'), inert: one('#app').inert, related: all('.related-card').length };
  key('Escape');
  seen.escapeCloses = !one('.dialog') && !one('#app').inert;

  seen.tabs = [];
  for (const [number, tab] of [['2', 'Series'], ['3', 'Movies'], ['4', 'New & Popular'], ['5', 'My List']]) {
    key(number, { ctrlKey: true });
    await until(tab, () => one('main h1')?.textContent === tab);
    seen.tabs.push(tab);
  }

  key('f', { ctrlKey: true });
  const search = await until('the search field', () => one('.search-field input'));
  type(search, 'dune');
  await until('search results', () => one('.search-results .grid .card') && !one('.search-results h2'));
  seen.search = all('.grid .card').length;
  type(search, 'zzzz');
  seen.none = await until('the empty search', () => one('.notice h2')?.textContent);
  key('Escape');

  named('Home').click();
  await until('Home', () => one('.hero'));
  named('Categories').click();
  named('Action').click();
  await until('the Action grid', () => one('.grid .card'));
  seen.genre = all('.grid .card').length;
  key('Escape');

  named('Home').click();
  (await until('Home', () => one('.hero .button.round'))).click();
  seen.player = (await until('the player', () => one('iframe'))).src;
  await until('a report from the player', () => JSON.parse(localStorage.getItem('watchly.library.v1')).continueWatching[0]?.durationSeconds);
  window.watchlyBack();
  seen.closed = !one('.player');
  (await until('Resume', () => one('.hero .button.round')?.textContent === 'Resume' && one('.watching .card'))).click();
  seen.resumed = (await until('the player again', () => one('iframe'))).src;
  window.watchlyBack();
  seen.watched = await until('the time label', () => one('.watching-foot span')?.textContent);

  one('.watching .icon-button').click();
  named('Remove from Continue Watching').click();
  seen.cleared = !one('.watching');

  one('.nav .icon-button:last-child').click();
  const sheet = (text) => one('.settings-head').textContent.includes(text);
  one('.sheet input[type=email]').value = 'tester@example.com';
  one('.sheet input[type=password]').value = 'right';
  const canSignIn = Boolean(one('.sheet input[type=email]').offsetParent);
  named('Sign In & Sync').click();
  await until('the account in Settings', () => sheet('tester@example.com'));
  const store = await import('./js/store.js');
  for (const id of [11, 12, 13, 14, 15]) store.recordWatch({ item: { id, title: `Strip ${id}`, media_type: 'movie' }, season: 1, episode: 1 }, { progress: 0.3 });
  const pictures = () => one('.settings-library .strip').children.length;
  const closed = pictures();
  one('.settings-library .strip button').click();
  const opened = pictures();
  named('Show less').click();
  seen.strip = closed === 3 && opened === 5 && pictures() === 3;
  store.clearProgress();
  store.recordWatch({ item: { id: 21, title: 'Finished film', media_type: 'movie' }, season: 1, episode: 1 }, { progress: 0.96, watchedSeconds: 3500, durationSeconds: 3600 });
  const rows = () => [...document.querySelectorAll('h2')].map((h) => h.textContent);
  seen.history = store.continueWatching().length === 0 && store.watchHistory().length === 1 && rows().includes('Watch History');
  store.clearProgress(true);
  const sync = await import('./js/sync.js');
  await sync.sync();
  let redraws = 0;
  const stop = store.onChange(() => { redraws += 1; });
  await sync.sync();
  stop();
  seen.quietSync = redraws === 0;
  const formIsGone = !one('.sheet input[type=email]');
  named('Sign Out').click();
  one('.dialog.small .button').click();
  await until('the sign-in form again', () => one('.sheet input[type=email]')?.offsetParent);
  seen.account = canSignIn && formIsGone && !sheet('tester@example.com');
  one('.row-button').click();
  seen.dialogs = all('.dialog').length;
  key('Escape');
  key('Escape');
  seen.allClosed = !one('.dialog');
  await until('the opening to end', () => !one('.intro'));
  seen.introEnded = true;
  return seen;
}
