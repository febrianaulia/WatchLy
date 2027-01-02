const { app, BrowserWindow, ipcMain, net, protocol, safeStorage, screen, shell, Menu } = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const servePlayerFrame = require('./player-frame');

const ROOT = path.join(__dirname, '..', 'www');
const TITLE_BAR = { color: '#28272a', symbolColor: '#d2d2d2', height: 32 };
const EXTERNAL_HOSTS = ['www.youtube.com', 'www.themoviedb.org', 'github.com'];

// Tests point the app at a server on this computer. Other addresses are ignored.
const testAPI = /^http:\/\/127\.0\.0\.1:\d+\/3$/.test(process.env.WATCHLY_TEST_API ?? '') ? process.env.WATCHLY_TEST_API : null;
if (testAPI) app.setPath('userData', path.join(app.getPath('temp'), 'watchly-test'));

protocol.registerSchemesAsPrivileged([{ scheme: 'watchly', privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true } }]);
if (!app.requestSingleInstanceLock()) app.quit();

let window;
let pointerTimer;

// Secrets are encrypted with the Windows account (DPAPI)

const secretsPath = () => path.join(app.getPath('userData'), 'secrets.json');
function readSecrets() {
  try {
    return JSON.parse(fs.readFileSync(secretsPath(), 'utf8'));
  } catch {
    return {};
  }
}

function changeSecrets(change) {
  const all = readSecrets();
  change(all);
  fs.writeFileSync(secretsPath(), JSON.stringify(all), { mode: 0o600 });
}

ipcMain.handle('secret:get', (_event, key) => {
  const saved = readSecrets()[key];
  if (!saved) return null;
  try {
    return safeStorage.decryptString(Buffer.from(saved, 'base64'));
  } catch {
    return null; // written by another Windows account, so it cannot be read here
  }
});
ipcMain.handle('secret:set', (_event, key, value) =>
  changeSecrets((all) => { all[key] = safeStorage.encryptString(String(value)).toString('base64'); }));
ipcMain.handle('secret:remove', (_event, key) => changeSecrets((all) => { delete all[key]; }));

ipcMain.handle('open-external', (_event, address) => {
  const url = new URL(address);
  if (url.protocol === 'https:' && EXTERNAL_HOSTS.includes(url.hostname)) return shell.openExternal(url.href);
});
ipcMain.on('player-script', (event) => { event.returnValue = fs.readFileSync(path.join(ROOT, 'js', 'vidfast-touch.js'), 'utf8'); });
ipcMain.on('toggle-full-screen', () => window.setFullScreen(!window.isFullScreen()));

// The video frame keeps mouse events to itself, so movement is read from the screen while something plays
ipcMain.on('playing', (_event, isPlaying) => {
  clearInterval(pointerTimer);
  window.isPlayingVideo = isPlaying;
  if (!isPlaying) return window.setFullScreen(false);
  let last = screen.getCursorScreenPoint();
  pointerTimer = setInterval(() => {
    const point = screen.getCursorScreenPoint();
    if (point.x !== last.x || point.y !== last.y) window.webContents.send('activity');
    last = point;
  }, 200);
});

function createWindow(playerFrame) {
  window = new BrowserWindow({
    width: 1380,
    height: 860,
    minWidth: 480,
    minHeight: 560,
    show: false,
    title: 'WatchLy',
    backgroundColor: '#141414',
    titleBarStyle: 'hidden',
    titleBarOverlay: TITLE_BAR,
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      nodeIntegrationInSubFrames: true, // runs the preload in the video frame too, without giving it Node
      additionalArguments: [`--watchly-player-frame=${playerFrame}`, ...(testAPI ? [`--watchly-test-api=${testAPI}`] : [])],
    },
  });
  window.once('ready-to-show', () => window.show());
  for (const name of ['enter-full-screen', 'leave-full-screen']) {
    window.on(name, () => window.webContents.send('full-screen', window.isFullScreen()));
  }

  const { webContents } = window;
  // Streams open advertising windows and try to replace the page. Neither is allowed.
  webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  webContents.on('will-navigate', (event) => event.preventDefault());
  webContents.session.setPermissionRequestHandler((_contents, permission, answer) => answer(permission === 'fullscreen'));
  webContents.session.on('will-download', (event) => event.preventDefault());
  webContents.on('before-input-event', (event, input) => {
    if (input.type !== 'keyDown') return;
    if (input.key === 'F11') {
      event.preventDefault();
      window.setFullScreen(!window.isFullScreen());
    } else if (input.key === 'Escape' && window.isPlayingVideo) {
      event.preventDefault();
      if (window.isFullScreen()) window.setFullScreen(false);
      else webContents.send('back');
    }
  });
  window.loadURL('watchly://app/index.html');
}

app.on('second-instance', () => {
  if (window.isMinimized()) window.restore();
  window.focus();
});
app.on('window-all-closed', () => app.quit());

app.whenReady().then(async () => {
  Menu.setApplicationMenu(null);
  app.setAppUserModelId('app.watchly.windows');
  protocol.handle('watchly', (request) => {
    const file = path.normalize(path.join(ROOT, decodeURIComponent(new URL(request.url).pathname)));
    if (!file.startsWith(ROOT + path.sep)) return new Response(null, { status: 403 });
    return net.fetch(pathToFileURL(file).href);
  });
  createWindow(await servePlayerFrame());
});
