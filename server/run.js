// File start untuk panel Betabotz Host / Pterodactyl / VPS (menjalankan `node run.js`).
// Menjaga server index.mjs tetap berjalan dan otomatis me-restart saat
// auto_update.mjs menarik rilis baru dari GitHub.
import { spawn } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { startAutoUpdater } from './auto_update.mjs';
import { loadDotEnv } from './index.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const baseEnv = { ...process.env };
loadDotEnv(join(here, '.env'));

let child = null;
let shuttingDown = false;
let restarting = false;

function spawnServer() {
  restarting = false;
  child = spawn(process.execPath, [join(here, 'index.mjs')], {
    cwd: here,
    env: { ...baseEnv, PAMAS_SUPERVISED: '1' },
    stdio: 'inherit',
  });
  child.on('exit', (code, signal) => {
    if (shuttingDown) {
      process.exit(code ?? 0);
      return;
    }
    if (restarting) {
      spawnServer();
      return;
    }
    if (code && code !== 0) {
      console.error(`[supervisor] Server berhenti (kode ${code}${signal ? `, ${signal}` : ''}); restart dalam 2 dtk...`);
      setTimeout(() => {
        if (!shuttingDown) spawnServer();
      }, 2000).unref();
    } else if (!restarting) {
      process.exit(0);
    }
  });
}

function restartForUpdate(info) {
  if (shuttingDown || restarting) return;
  restarting = true;
  console.log(`[update] Me-restart server untuk menjalankan versi ${info?.short || 'terbaru'}...`);
  if (child && child.exitCode === null) {
    child.kill('SIGTERM');
    setTimeout(() => {
      if (restarting && child && child.exitCode === null) {
        child.kill('SIGKILL');
      }
    }, 5000).unref();
  } else {
    spawnServer();
  }
}

for (const sig of ['SIGINT', 'SIGTERM']) {
  process.on(sig, () => {
    shuttingDown = true;
    updater?.stop();
    if (child && child.exitCode === null) {
      child.kill(sig);
    } else {
      process.exit(0);
    }
  });
}

const updater = startAutoUpdater(here, {
  env: process.env,
  onUpdated: restartForUpdate,
});

spawnServer();
