// node test/android.mjs <debug apk>. Needs adb and a running emulator or connected device.
import { spawn, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { checkFlow, connect, pause, save, tour } from './drive.mjs';

const PACKAGE = 'app.watchly.android';
const adb = (...args) => execFileSync('adb', args, { encoding: 'utf8', timeout: 30_000, maxBuffer: 32 * 1024 * 1024 }).trim();
const line = (service, text, ...args) => adb('shell', 'dumpsys', service, ...args).split('\n').find((entry) => entry.includes(text))?.trim() ?? '';

/// The emulator's own launcher is slow enough to be reported as frozen, in a window that covers the app and takes its keys.
async function clearLauncherWarning() {
  for (let tries = 0; tries < 5 && line('window', 'mCurrentFocus').includes('Not Responding: com.google.android.apps.nexuslauncher'); tries += 1) {
    adb('shell', 'am', 'force-stop', 'com.google.android.apps.nexuslauncher');
    await pause(2000);
    start(); // the launcher comes back in front of the app
    await pause(1500);
  }
}

/// Presses Back once and waits for its effect. The state of the screen is part of the error, because the test runs unseen.
async function back(what, isDone) {
  await clearLauncherWarning();
  const before = `${line('window', 'mCurrentFocus')} ${line('input_method', 'mInputShown')}`;
  adb('shell', 'input', 'keyevent', 'KEYCODE_BACK');
  for (let attempt = 0; attempt < 20; attempt += 1) {
    await pause(500);
    if (await isDone()) return;
  }
  throw new Error(`Back should ${what}. Before: ${before} After: ${line('window', 'mCurrentFocus')}`);
}

/// The whole screen, so that anything Android draws over the app is in the picture too
async function screenshot(name) {
  await clearLauncherWarning();
  save(name, execFileSync('adb', ['exec-out', 'screencap', '-p'], { maxBuffer: 32 * 1024 * 1024, timeout: 30_000 }));
}

async function attach() {
  const id = adb('shell', 'pidof', PACKAGE);
  adb('forward', 'tcp:9334', `localabstract:webview_devtools_remote_${id}`);
  return { ...(await connect(9334)), screenshot };
}

function start() {
  adb('shell', 'am', 'start', '-W', '-n', `${PACKAGE}/.MainActivity`, '--es', 'testAPI', 'http://127.0.0.1:8766/3');
}

const server = spawn(process.execPath, [fileURLToPath(new URL('server.mjs', import.meta.url))], { stdio: 'inherit' });

let failure;
try {
  adb('install', '-r', process.argv[2]);
  // Android explains full screen once, in a window that takes the first Back press
  adb('shell', 'settings', 'put', 'secure', 'immersive_mode_confirmations', 'confirmed');
  adb('reverse', 'tcp:8766', 'tcp:8766');
  // A tidy status bar for the pictures
  adb('shell', 'settings', 'put', 'global', 'sysui_demo_allowed', '1');
  for (const extras of ['enter', 'clock -e hhmm 0941', 'notifications -e visible false', 'battery -e level 100 -e plugged false']) {
    adb('shell', `am broadcast -a com.android.systemui.demo -e command ${extras}`);
  }
  start();
  await pause(3000);
  const page = await attach();
  await checkFlow(page, 'android');
  await tour(page, 'android');

  // The saved token must survive a restart, which proves the Keystore path works
  console.log('State before Back:', await page.evaluate(`JSON.stringify([document.querySelectorAll('#layers > *').length, document.querySelector('.tab-bar [aria-current]')?.textContent, document.activeElement?.className])`));
  await back('leave the app from Home', () => !line('activity', 'topResumedActivity', 'activities').includes(PACKAGE));
  adb('shell', 'am', 'force-stop', PACKAGE);
  page.close();
  start();
  await pause(3000);
  const again = await attach();
  await pause(4000);
  if (!(await again.evaluate(`Boolean(document.querySelector('.hero'))`))) throw new Error('The token was lost after a restart');

  await again.evaluate(`document.querySelector('.hero .button.round').click()`);
  await pause(4000);
  const wide = await again.evaluate('innerWidth > innerHeight');
  await screenshot('android-player');
  if (!wide) throw new Error('The player should turn to landscape');
  await back('close the player', () => again.evaluate(`!document.querySelector('.player')`));
  await pause(2500);
  await screenshot('android-after-player');
  console.log('Restart, landscape player, and Back work');
} catch (error) {
  failure = error;
  await screenshot('android-at-failure').catch((reason) => console.error('No picture:', reason.message));
  try {
    console.error(line('window', 'mCurrentFocus'), line('activity', 'topResumedActivity', 'activities'));
    console.error(adb('logcat', '-d', '-t', '4000').split('\n').filter((entry) => /FATAL|ANR in|AndroidRuntime|chromium.*(crash|error)|lowmemorykiller|am_kill|has died/i.test(entry)).slice(-25).join('\n'));
  } catch (reason) {
    console.error('The device does not answer either:', reason.message);
  }
}
server.kill();
if (failure) {
  console.error(failure.message);
  process.exit(1);
}
process.exit(0);
