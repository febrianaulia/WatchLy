// node test/android.mjs <debug apk>. Needs adb and a running emulator or connected device.
import { spawn, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { checkFlow, connect, pause, tour } from './drive.mjs';

const PACKAGE = 'app.watchly.android';
const adb = (...args) => execFileSync('adb', args, { encoding: 'utf8' }).trim();
const line = (service, text, ...args) => adb('shell', 'dumpsys', service, ...args).split('\n').find((entry) => entry.includes(text))?.trim() ?? '';

/// Presses Back once and waits for its effect. The state of the screen is part of the error, because the test runs unseen.
async function back(what, isDone) {
  const before = `${line('window', 'mCurrentFocus')} ${line('input_method', 'mInputShown')}`;
  adb('shell', 'input', 'keyevent', 'KEYCODE_BACK');
  for (let attempt = 0; attempt < 20; attempt += 1) {
    await pause(500);
    if (await isDone()) return;
  }
  throw new Error(`Back should ${what}. Before: ${before} After: ${line('window', 'mCurrentFocus')}`);
}

const server = spawn(process.execPath, [fileURLToPath(new URL('server.mjs', import.meta.url))], { stdio: 'inherit' });

let failure;
try {
  adb('install', '-r', process.argv[2]);
  // Android explains full screen once, in a window that takes the first Back press
  adb('shell', 'settings', 'put', 'secure', 'immersive_mode_confirmations', 'confirmed');
  adb('reverse', 'tcp:8766', 'tcp:8766');
  adb('shell', 'am', 'start', '-W', '-n', `${PACKAGE}/.MainActivity`, '--es', 'testAPI', 'http://127.0.0.1:8766/3');
  let id = '';
  for (let attempt = 0; attempt < 30 && !id; attempt += 1) {
    await pause(1000);
    id = adb('shell', `pidof ${PACKAGE} || true`);
  }
  adb('forward', 'tcp:9334', `localabstract:webview_devtools_remote_${id}`);
  const page = await connect(9334);
  await checkFlow(page, 'android');
  await tour(page, 'android');

  // The saved token must survive a restart, which proves the Keystore path works
  console.log('State before Back:', await page.evaluate(`JSON.stringify([document.querySelectorAll('#layers > *').length, document.querySelector('.tab-bar [aria-current]')?.textContent, document.activeElement?.className])`));
  await back('leave the app from Home', () => !line('activity', 'topResumedActivity', 'activities').includes(PACKAGE));
  adb('shell', 'am', 'force-stop', PACKAGE);
  page.close();
  adb('shell', 'am', 'start', '-W', '-n', `${PACKAGE}/.MainActivity`, '--es', 'testAPI', 'http://127.0.0.1:8766/3');
  await pause(4000);
  adb('forward', 'tcp:9334', `localabstract:webview_devtools_remote_${adb('shell', 'pidof', PACKAGE)}`);
  const again = await connect(9334);
  await pause(4000);
  if (!(await again.evaluate(`Boolean(document.querySelector('.hero'))`))) throw new Error('The token was lost after a restart');

  await again.evaluate(`document.querySelector('.hero .button.round').click()`);
  await pause(4000);
  const wide = await again.evaluate('innerWidth > innerHeight');
  await again.screenshot('android-player');
  if (!wide) throw new Error('The player should turn to landscape');
  await back('close the player', () => again.evaluate(`!document.querySelector('.player')`));
  console.log('Restart, landscape player, and Back work');
} catch (error) {
  failure = error;
}
server.kill();
if (failure) {
  console.error(failure.message);
  process.exit(1);
}
process.exit(0);
