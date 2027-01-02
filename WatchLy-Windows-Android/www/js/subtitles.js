// Runs inside VidFast's own page, before its code. VidFast keeps the subtitle language and look in its storage, but forgets
// the timing, the release picked from OpenSubtitles, and files added by hand. WatchLy passes what it saved for the title in
// the address after "#watchly=", and this page reports every change back to the page that holds it. A file added by hand is
// sent once, and asked for again when the title is opened.
// The timing and the release are reached through names inside VidFast's player. If those change, nothing is restored and
// the player works as it would without this file.
(() => {
  if (location.hostname !== 'vidfast.vc' || window.watchlySubtitles) return;
  window.watchlySubtitles = true;

  const STORED = ['language', 'subtitles_font_color', 'subtitles_font_size', 'subtitles_background_opacity', 'subtitles_position'];
  let saved = null;
  try {
    saved = JSON.parse(decodeURIComponent(location.hash.split('#watchly=')[1]));
    for (const key of STORED) {
      if (typeof saved.look?.[key] === 'string') localStorage.setItem(key, saved.look[key]);
      else localStorage.removeItem(key);
    }
  } catch { /* nothing saved yet */ }

  /// Finds the player's subtitle functions and its current values in the React tree.
  function findPlayer() {
    const holder = [document, ...document.querySelectorAll('*')].find((node) => Object.keys(node).some((key) => key.startsWith('__reactContainer$')));
    if (!holder) return null;
    const root = holder[Object.keys(holder).find((key) => key.startsWith('__reactContainer$'))];
    const waiting = [root.stateNode?.current ?? root];
    while (waiting.length) {
      const fiber = waiting.pop();
      if (fiber.sibling) waiting.push(fiber.sibling);
      if (fiber.child) waiting.push(fiber.child);
      let choices, chooseFile, values, timing;
      for (let hook = fiber.memoizedState; hook && typeof hook === 'object' && 'next' in hook; hook = hook.next) {
        const current = hook.memoizedState?.current;
        if (current?.subtitleChoices) { choices = current.subtitleChoices; chooseFile = current.pickSubtitleFile; }
        if (current && typeof current === 'object' && 'subtitlesTiming' in current) values = current;
        // Color, size, background, position, and timing are kept in this order
        if (/^#[0-9a-f]{6}$/i.test(hook.memoizedState) && !timing) timing = hook.next?.next?.next?.next;
      }
      if (choices && values) return { choices, chooseFile, values, setTiming: timing?.memoizedState === values.subtitlesTiming ? timing.queue?.dispatch : null };
    }
    return null;
  }

  // Files added by hand

  const LARGEST = 1_000_000; // characters, after compression
  let added = saved?.upload ?? null;
  let unsent = null;
  let isRestoring = false;
  const nameOf = (file) => file.name.replace(/\.[^.]+$/, '').slice(0, 80) || 'Subtitles'; // as VidFast labels it
  const through = async (stream, type) => new Uint8Array(await new Response(new Blob([stream]).stream().pipeThrough(type)).arrayBuffer());

  addEventListener('change', async ({ target }) => {
    const file = target?.type === 'file' && target.files?.[0];
    if (!file || isRestoring) return;
    let text = '';
    for (const byte of await through(await file.arrayBuffer(), new CompressionStream('gzip'))) text += String.fromCharCode(byte);
    const data = btoa(text);
    if (data.length > LARGEST) return;
    added = { id: `${Date.now()}`, name: file.name, label: nameOf(file) };
    unsent = JSON.stringify({ ...added, data });
  }, true);

  /// True until something other than VidFast's own track for the saved language is chosen, by hand or by this file
  function isDefault() {
    const selected = findPlayer()?.choices.selected;
    return !selected || (!['upload', 'opensubtitles'].includes(selected.source) && selected.track.srclang === localStorage.getItem('language'));
  }

  /// Asks until there is an answer, because a page that loads ahead has nobody to answer it until Play is pressed.
  async function savedFile() {
    let answer;
    const listen = ({ source, data }) => { if (source === parent && data && 'watchlySubtitleFile' in data) answer = { text: data.watchlySubtitleFile }; };
    addEventListener('message', listen);
    for (let tries = 0; tries < 1200 && !answer && isDefault(); tries += 1) {
      if (tries % 4 === 0) parent.postMessage({ watchlySubtitleRequest: true }, '*');
      await pause(500);
    }
    removeEventListener('message', listen);
    return JSON.parse(answer?.text ?? 'null');
  }

  async function restoreFile(upload) {
    const file = await savedFile();
    if (file?.id !== upload.id || !isDefault()) return;
    const bytes = await through(Uint8Array.from(atob(file.data), (letter) => letter.charCodeAt(0)), new DecompressionStream('gzip'));
    const transfer = new DataTransfer();
    transfer.items.add(new File([bytes], file.name));
    // VidFast opens the file dialog from its own code. Here the saved file takes the place of the dialog.
    const { click } = HTMLInputElement.prototype;
    HTMLInputElement.prototype.click = function () {
      this.files = transfer.files;
      this.dispatchEvent(new Event('change', { bubbles: true }));
    };
    isRestoring = true;
    try {
      findPlayer().chooseFile?.();
    } finally {
      HTMLInputElement.prototype.click = click;
      isRestoring = false;
    }
    await until(() => !isDefault(), 10);
  }

  const episodeOf = ({ values }) => (values.season ? `${values.season}x${values.episode}` : null);

  function read(player) {
    const selected = player.choices.selected;
    const look = {};
    for (const key of STORED) if (localStorage.getItem(key) !== null) look[key] = localStorage.getItem(key);
    // VidFast clears the selection for a moment while it changes servers
    if (look.language && !selected) return null;
    const isAdded = selected?.source === 'upload' && selected.track.label === added?.label;
    const item = selected?.source === 'opensubtitles' ? selected.item : null;
    return {
      look,
      episode: episodeOf(player),
      timing: Number(player.values.subtitlesTiming) || 0,
      release: item && { language: item.language, detail: item.detail },
      ...(isAdded && { upload: added }),
    };
  }

  const serverOf = ({ values }) => (values.servers ?? []).find((server) => server.selected)?.name;

  const pause = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));
  async function until(test, tries) {
    for (; tries > 0; tries -= 1) {
      const value = test();
      if (value) return value;
      await pause(500);
    }
    return null;
  }

  async function restore() {
    if (!saved || saved.episode !== episodeOf(findPlayer())) return;
    if (Number.isFinite(saved.timing) && saved.timing) findPlayer().setTiming?.(saved.timing);
    if (saved.upload) return restoreFile(saved.upload);
    if (!saved.release) return;
    const source = findPlayer().choices.openSubtitles;
    source?.open();
    const groups = await until(() => source?.snapshot().status === 'ready' && source.snapshot().groups, 30);
    const items = (groups ?? []).flatMap((group) => group.items);
    // The ids change with every search, the release names do not
    const item = items.find(({ language, detail }) => language === saved.release.language && detail === saved.release.detail);
    if (!item) return;
    for (let tries = 0; tries < 10 && isDefault(); tries += 1) {
      if (await source.pick(item, isDefault)) return;
      await pause(1000);
    }
  }

  async function run() {
    if (!await until(() => findPlayer()?.values.videoRef?.current?.readyState >= 1, 120)) return;
    await restore().catch(() => {});
    await pause(500);
    let last = JSON.stringify(read(findPlayer()) ?? saved);
    let server = serverOf(findPlayer());
    for (;;) {
      await pause(1000);
      const player = findPlayer();
      if (!player) continue;
      // Changing the server makes VidFast forget added files
      const { upload } = JSON.parse(last) ?? {};
      if (upload && !player.choices.selected && serverOf(player) !== server) {
        await pause(3000);
        await restoreFile(upload).catch(() => {});
      }
      server = serverOf(findPlayer() ?? player);
      const now = read(findPlayer() ?? player);
      if (!now || JSON.stringify(now) === last) continue;
      last = JSON.stringify(now);
      // Only now is it certain that VidFast could read the file
      if (now.upload && unsent) parent.postMessage({ watchlySubtitleFile: unsent }, '*');
      if (now.upload) unsent = null;
      parent.postMessage({ watchlySubtitles: last }, '*');
    }
  }
  run();
})();
