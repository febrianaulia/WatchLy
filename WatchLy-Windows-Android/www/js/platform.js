// The two shells expose the same small set of native calls: window.watchlyDesktop (Electron) and WatchLyNative (Android).
const desktop = window.watchlyDesktop;
const android = window.Capacitor?.isNativePlatform?.() ? window.Capacitor.registerPlugin('WatchLyNative') : null;

export const VERSION = '1.21';
export const isAndroid = Boolean(android);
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
        get: async (key) => (await android.getSecret({ key })).value ?? null,
        set: (key, value) => android.setSecret({ key, value }),
        remove: (key) => android.removeSecret({ key }),
      }
    : inBrowser;

export function openExternal(url) {
  if (desktop) return desktop.openExternal(url);
  if (android) return android.openExternal({ url });
  window.open(url, '_blank', 'noopener');
}

/// Landscape, immersive, and awake on Android; pointer reports on Windows, where the video frame swallows mouse events.
export function setPlaying(isPlaying) {
  desktop?.setPlaying(isPlaying);
  android?.setPlaying({ isPlaying });
}

/// Where the video page is opened: directly on Android, through electron/player-frame.js on Windows.
export const playerFrame = desktop?.playerFrame ?? 'https://vidfast.vc';
export const toggleFullScreen = desktop ? () => desktop.toggleFullScreen() : null;
export const onFullScreenChange = (handler) => desktop?.onFullScreenChange(handler);
export const testAPI = desktop?.testAPI ?? window.watchlyTestAPI ?? (android && (await android.getTestAPI()).url) ?? null;
