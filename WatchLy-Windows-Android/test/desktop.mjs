// node test/desktop.mjs [path to an installed WatchLy.exe]. Without a path it runs the app from this folder.
import { spawn } from 'node:child_process';
import { rmSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkFlow, connect, tour } from './drive.mjs';

const folder = fileURLToPath(new URL('..', import.meta.url));
const installed = process.argv[2];
const [command, args] = installed ? [installed, []] : [createRequire(import.meta.url)('electron'), [folder]];
rmSync(join(tmpdir(), 'watchly-test'), { recursive: true, force: true });
const server = spawn(process.execPath, [fileURLToPath(new URL('server.mjs', import.meta.url))], { stdio: 'inherit' });
const app = spawn(command, [...args, '--remote-debugging-port=9333', '--disable-backgrounding-occluded-windows', '--disable-renderer-backgrounding'], { env: { ...process.env, WATCHLY_TEST_API: 'http://127.0.0.1:8766/3' }, stdio: 'inherit' });

let failure;
try {
  const page = await connect(9333);
  await checkFlow(page, 'desktop');
  await tour(page, 'desktop');
  page.close();
} catch (error) {
  failure = error;
}
app.kill();
server.kill();
if (failure) {
  console.error(failure.message);
  process.exit(1);
}
process.exit(0);
