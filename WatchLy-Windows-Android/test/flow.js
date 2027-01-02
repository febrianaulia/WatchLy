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
  // The film was removed above, which also removes its file. Added again, the file travels: here, to the account, and back.
  const [store, sync] = await Promise.all([import('./js/store.js'), import('./js/sync.js')]);
  const film = { id: 7, title: 'File test', media_type: 'movie' };
  const file = '{"id":"9","data":"xyz"}';
  store.recordWatch({ item: film, season: 1, episode: 1 }, { progress: 0.3 });
  store.recordSubtitles(film, '{"upload":{"id":"9"}}');
  store.recordSubtitleFile('movie-7', file);
  await until('the file to reach the account', () => store.pendingFiles().length === 0);
  store.recordSubtitleFile('movie-7', null, true);
  const fetched = await sync.subtitleFile(film);
  store.removeProgress(film);
  await until('the file to leave the account', () => store.pendingFiles().length === 0);
  store.recordWatch({ item: film, season: 1, episode: 1 }, { progress: 0.3 });
  store.recordSubtitles(film, '{"upload":{"id":"9"}}');
  seen.subtitleFile = fetched === file && await sync.subtitleFile(film) === null && !store.continueWatching().some((entry) => !entry.item?.id);
  store.removeProgress(film);
  // What an older version records on meeting a file row must not be sent back over the file
  store.mergeProgress([{ media_key: 'subtitles:movie-7', is_deleted: true, last_watched: new Date().toISOString() }], 'u');
  seen.subtitleFile &&= !store.mergeProgress([], 'u').some((row) => row.media_key.startsWith('subtitles:'));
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
  seen.introEnded = !one('.intro');
  return seen;
}
