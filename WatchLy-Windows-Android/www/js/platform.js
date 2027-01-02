// The two shells offer the same few native calls: window.watchlyDesktop (Electron) and NativePlugin.java (Android).
const desktop = window.watchlyDesktop;
const call = (method, options = {}) => window.Capacitor.nativePromise('WatchLyNative', method, options);
const android = !desktop && Boolean(window.Capacitor?.nativePromise);

export const VERSION = '1.35';
export const isAndroid = android;
export const deviceName = isAndroid ? 'Android' : 'Windows';
export const requirement = isAndroid ? 'Android 8 or later' : 'Windows 10 or later';

const inBrowser = {
  get: async (key) => sessionStorage.getItem(`secret.${key}`),
  set: async (key, value) => sessionStorage.setItem(`secret.${key}`, value),
  remove: async (key) => sessionStorage.removeItem(`secret.${key}`),
};

/// Secrets are encrypted by Windows (DPAPI) or the Android Keystore, never written in plain text.
export const secrets = desktop
  ? desktop.secrets
  : android
    ? {
        get: async (key) => (await call('getSecret', { key })).value ?? null,
        set: (key, value) => call('setSecret', { key, value }),
        remove: (key) => call('removeSecret', { key }),
      }
    : inBrowser;

export function openExternal(url) {
  if (desktop) return desktop.openExternal(url);
  if (android) return call('openExternal', { url });
  window.open(url, '_blank', 'noopener');
}

/// Landscape, immersive, and awake on Android; pointer reports on Windows, where the video frame swallows mouse events.
export function setPlaying(isPlaying) {
  desktop?.setPlaying(isPlaying);
  if (android) call('setPlaying', { isPlaying });
}

/// Where the video page is opened: directly on Android, through electron/player-frame.js on Windows.
export const playerFrame = desktop?.playerFrame ?? 'https://vidfast.vc';
export const toggleFullScreen = desktop ? () => desktop.toggleFullScreen() : null;
export const onFullScreenChange = (handler) => desktop?.onFullScreenChange(handler);
export const testAPI = desktop?.testAPI ?? window.watchlyTestAPI ?? (android ? (await call('getTestAPI')).url : null) ?? null;
