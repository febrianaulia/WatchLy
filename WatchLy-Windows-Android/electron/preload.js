const { contextBridge, ipcRenderer, webFrame } = require('electron');

const argument = (name) => process.argv.find((value) => value.startsWith(`--watchly-${name}=`))?.split('=')[1] ?? null;

if (process.isMainFrame) {
  contextBridge.exposeInMainWorld('watchlyDesktop', {
    testAPI: argument('test-api'),
    playerFrame: argument('player-frame'),
    secrets: {
      get: (key) => ipcRenderer.invoke('secret:get', key),
      set: (key, value) => ipcRenderer.invoke('secret:set', key, value),
      remove: (key) => ipcRenderer.invoke('secret:remove', key),
    },
    openExternal: (url) => ipcRenderer.invoke('open-external', url),
    setPlaying: (isPlaying) => ipcRenderer.send('playing', isPlaying),
    toggleFullScreen: () => ipcRenderer.send('toggle-full-screen'),
    onFullScreenChange: (handler) => ipcRenderer.on('full-screen', (_event, isFull) => handler(isFull)),
    onActivity: (handler) => ipcRenderer.on('activity', () => handler()),
    onBack: (handler) => ipcRenderer.on('back', () => handler()),
  });
} else if (location.hostname === 'vidfast.vc') {
  webFrame.executeJavaScript(ipcRenderer.sendSync('subtitles-script'));
}
