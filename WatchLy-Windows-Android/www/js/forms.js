import * as tmdb from './tmdb.js';
import * as store from './store.js';
import * as sync from './sync.js';
import { VERSION, deviceName, requirement, openExternal } from './platform.js';
import { h, icon, dialog, confirmDialog, button, iconButton, wordmark, logoImage, artworkImage } from './ui.js';

const TOKEN_PAGE = 'https://www.themoviedb.org/settings/api';
const REPOSITORY = 'https://github.com/febrianaulia/WatchLy';

function field(label, options) {
  const input = h('input', { spellcheck: false, autocapitalize: 'off', ...options });
  return { input, node: h('label.field', {}, h('span', {}, label), input) };
}

/// Shows a busy label while `action` runs and its error message if it fails.
function submitButton(title, busyTitle, message, action) {
  const node = h('button.button.wide', { type: 'submit' }, title);
  node.run = async (event) => {
    event.preventDefault();
    node.disabled = true;
    node.textContent = busyTitle;
    message.replaceChildren();
    try {
      await action();
    } catch (error) {
      message.replaceChildren(h('p.error', { role: 'alert' }, error.message));
    } finally {
      node.disabled = false;
      node.textContent = title;
    }
  };
  return node;
}

export function tokenForm(title, onDone) {
  const token = field('TMDB Read Access Token', { type: 'password', placeholder: 'Paste your token (v4)', autocomplete: 'off' });
  const message = h('div');
  const submit = submitButton(title, 'Checking the token', message, async () => {
    await tmdb.validateToken(token.input.value);
    await sync.saveToken(token.input.value);
    token.input.value = '';
    onDone();
  });
  return h('form.form', { onsubmit: submit.run }, token.node, message, submit,
    h('div.form-foot', {}, h('button.link', { type: 'button', onclick: () => openExternal(TOKEN_PAGE) }, 'Get a free TMDB token'),
      h('span.muted', {}, `Stored encrypted on this ${deviceName} device`)));
}

function accountForm(onSignedIn) {
  let isNew = false;
  const email = field('Email', { type: 'email', placeholder: 'you@example.com', autocomplete: 'username' });
  const password = field('Password', { type: 'password', placeholder: 'Enter your password', autocomplete: 'current-password' });
  const message = h('div');
  const holder = h('div');
  const form = h('form.form', {}, email.node, password.node, serverSetup(), message, holder);

  function show() {
    const submit = submitButton(isNew ? 'Create Account' : 'Sign In & Sync', isNew ? 'Creating the account' : 'Signing in', message, async () => {
      if (isNew && !(await sync.signUp(email.input.value, password.input.value))) {
        message.replaceChildren(h('p.success', { role: 'status' }, 'Check your email to confirm the account, then sign in.'));
        isNew = false;
        return show();
      }
      if (!isNew) await sync.signIn(email.input.value, password.input.value);
      password.input.value = '';
      onSignedIn();
    });
    form.onsubmit = submit.run;
    holder.replaceChildren(submit, h('p.form-foot', {}, h('span.muted', {}, isNew ? 'Already have an account?' : 'New to WatchLy?'),
      h('button.link', { type: 'button', onclick: () => { isNew = !isNew; message.replaceChildren(); show(); } }, isNew ? 'Sign in' : 'Create an account')));
  }
  show();
  return form;
}

function serverSetup() {
  const url = field('Project URL', { type: 'url', placeholder: 'https://your-project.supabase.co', value: sync.server.url });
  const key = field('Publishable or anon key', { type: 'text', placeholder: 'Paste the key', value: sync.server.key });
  const message = h('div');
  return h('details.server', {}, h('summary', {}, 'Supabase Server Setup'), url.node, key.node, message,
    button('Save Server', async () => {
      try {
        await sync.saveServer(url.input.value, key.input.value);
        message.replaceChildren(h('p.success', { role: 'status' }, 'Server saved.'));
      } catch (error) {
        message.replaceChildren(h('p.error', { role: 'alert' }, error.message));
      }
    }, '.quiet'));
}

export function onboarding(onReady) {
  const holder = h('div');
  const tabs = h('div.capsules');
  const modes = { 'Sign In with Email': () => (sync.isSignedIn() ? linkToken() : accountForm(() => (tmdb.hasToken() ? onReady() : show(mode)))), 'TMDB Token Only': () => tokenForm('Connect TMDB', onReady) };
  let mode = Object.keys(modes)[0];
  const linkToken = () => h('div', {}, h('p.success', {}, `Signed in as ${sync.status().email}. Add your TMDB token once and it will follow this account.`), tokenForm('Link Token & Continue', onReady));

  function show(next) {
    mode = next;
    tabs.replaceChildren(...Object.keys(modes).map((name) =>
      h('button.capsule', { type: 'button', 'aria-pressed': name === mode, onclick: () => show(name) }, name)));
    holder.replaceChildren(modes[mode]());
  }
  show(mode);
  return h('main.onboarding', {}, h('div.brand', {}, logoImage(30), wordmark()),
    h('div.onboarding-body', {}, h('h1', {}, 'Movies and series, ready to play.'),
      h('p.secondary', {}, 'Sign in with your WatchLy email to sync Continue Watching and your TMDB token across devices, or connect with a TMDB token only.'),
      tabs, holder));
}

export function openSettings({ onTokenChanged, onSignedIn }) {
  const account = h('div');
  const library = h('div.settings-library');
  const headline = h('div');
  const syncSection = h('section', {}, h('h2', {}, 'Sync Across Devices'), account);
  const showAccount = () => {
    syncSection.hidden = sync.isSignedIn();
    const { email, isSyncing, lastSynced, lastError } = sync.status();
    headline.replaceChildren(...(sync.isSignedIn() ? [
      row(email, isSyncing ? 'Syncing' : lastSynced ? `Synced at ${new Date(lastSynced).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}` : 'Signed in',
        button('Sync Now', sync.sync),
        button('Sign Out', async () => {
          if (await confirmDialog({ title: 'Sign out?', message: 'WatchLy stops syncing on this device. Your library stays here.', action: 'Sign Out' })) sync.signOut();
        }, '.quiet')),
      lastError && h('p.error', { role: 'alert' }, lastError),
    ].filter(Boolean) : [h('p.secondary', {}, 'Sign in to sync your library.')]));
    account.replaceChildren(...(sync.isSignedIn() ? [] : [accountForm(onSignedIn)]));
  };
  const opened = new Set();
  const pictures = (name, items) => strip(items, opened.has(name), () => { opened[opened.has(name) ? 'delete' : 'add'](name); showLibrary(); });
  const showLibrary = () => {
    const watching = store.continueWatching().map((entry) => entry.item);
    const watched = store.watchHistory().map((entry) => entry.item);
    library.replaceChildren(...[
      clearRow('Continue Watching', watching.length, 'Titles you start appear here', 'Continue Watching', () => store.clearProgress()), pictures('watching', watching),
      clearRow('Watch History', watched.length, 'Films you finish appear here', 'Watch History', () => store.clearProgress(true)), pictures('watched', watched),
      clearRow('My List', store.myList().length, 'Titles you save appear here', 'My List', store.clearMyList), pictures('list', store.myList()),
    ].filter(Boolean));
  };

  let wasSignedIn = null;
  const stopSync = sync.onChange(() => {
    // A failed sign-in must not rebuild the form and drop what was typed
    if (sync.isSignedIn() || wasSignedIn) showAccount();
    wasSignedIn = sync.isSignedIn();
  });
  const stopStore = store.onChange(showLibrary);
  wasSignedIn = sync.isSignedIn();
  showAccount();
  showLibrary();

  const token = h('div', {}, row('Connected', 'Your token works for browsing and search.', button('Replace Token', () => {
    token.replaceChildren(tokenForm('Save Token', () => { layer.close(); onTokenChanged(); }));
    token.querySelector('input').focus();
  }, '.quiet')));
  const layer = dialog('Settings', [
    h('div.title-close', {}, iconButton('close', 'Close', () => layer.close(), '.dark')),
    h('header.settings-head', {}, h('div.settings-brand', {}, logoImage(40), wordmark()), h('h1', {}, 'Settings'), headline),
    h('section', {}, h('h2', {}, 'Your Library'), library),
    syncSection,
    h('section', {}, h('h2', {}, 'TMDB Catalog'), token),
    h('button.row-button', { type: 'button', onclick: openAbout }, h('span', {}, h('b', {}, 'About WatchLy'), h('span.muted', {}, `${deviceName} Edition, version ${VERSION}`)), icon('right')),
  ], { className: '.sheet', onClose: () => { stopSync(); stopStore(); } });
}

/// The first titles of a list as artwork. The last one says how many are left out, and opens the whole list.
function strip(items, isOpen, toggle) {
  if (!items.length) return null;
  const picture = (item) => h('span', {}, artworkImage(item, { eager: true }));
  const cells = (isOpen ? items : items.slice(0, 3)).map(picture);
  if (!isOpen && items.length > 3) {
    cells[2] = h('button', { type: 'button', 'aria-label': `Show all ${items.length} titles`, onclick: toggle }, cells[2].firstChild, h('b', {}, `+${items.length - 2}`));
  }
  return h('div', {}, h('div.strip', {}, cells), isOpen && items.length > 3 && button('Show less', toggle, '.quiet'));
}

const row = (title, detail, ...buttons) => h('div.row', {}, h('span', {}, h('b', {}, title), h('span.muted', {}, detail)), h('div.actions', {}, buttons));

function clearRow(title, count, emptyText, place, clear) {
  const amount = `${count} title${count === 1 ? '' : 's'}`;
  const clearButton = button('Clear', async () => {
    if (await confirmDialog({ title: `Clear ${title}?`, message: `This removes ${amount} from ${place}.`, action: 'Clear' })) clear();
  }, '.quiet');
  clearButton.disabled = count === 0;
  clearButton.setAttribute('aria-label', `Clear ${title}`);
  return row(title, count ? amount : emptyText, clearButton);
}

export function openAbout() {
  const count = (value, label) => h('div', {}, h('b', {}, String(value)), h('span.muted', {}, label));
  const link = (title, detail, url) => h('button.row-button', { type: 'button', onclick: () => openExternal(url) }, h('span', {}, h('b', {}, title), h('span.muted', {}, detail)), icon('out'));
  const layer = dialog('About WatchLy', [
    h('div.title-close', {}, iconButton('close', 'Close', () => layer.close(), '.dark')),
    h('div.about-head', {}, logoImage(78), wordmark(), h('b', {}, `WatchLy for ${deviceName}, version ${VERSION}`), h('span.secondary', {}, 'TMDB catalog and stream viewer.')),
    h('div.counts', {}, count(store.continueWatching().length, 'In progress'), count(store.myList().length, 'On My List'), count(store.likeCount(), 'Liked')),
    h('dl', {}, [['Catalog', 'TMDB'], ['Playback', 'VidFast'], ['Sync', sync.isSignedIn() ? 'On' : 'Off'], ['Requires', requirement]]
      .map(([label, value]) => h('div', {}, h('dt', {}, label), h('dd', {}, value)))),
    link('Source code', 'github.com/febrianaulia/WatchLy', REPOSITORY),
    link('Report a problem', 'Opens GitHub Issues', `${REPOSITORY}/issues`),
    link('The Movie Database', 'themoviedb.org', 'https://www.themoviedb.org'),
    h('footer.about-foot', {}, h('p.secondary', {}, 'Copyright © 2026 Febrian Aulia. All rights reserved.'),
      h('p.muted', {}, 'Powered by TMDB API and VidFast.', h('br'), 'Not endorsed or certified by TMDB.')),
  ], { className: '.sheet.about' });
}
