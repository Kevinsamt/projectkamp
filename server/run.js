// File start untuk panel Betabotz Host / Pterodactyl / VPS (`node run.js`).
// Jika file runtime belum lengkap (mis. baru paste run.js saja di panel),
// otomatis mengunduh paket terbaru dari GitHub branch `deploy` tanpa menyentuh
// .env atau data/, lalu menjalankan & memantau update berikutnya tiap 60 detik.
import { spawn } from 'node:child_process';
import {
  copyFileSync,
  cpSync,
  existsSync,
  mkdirSync,
  readFileSync,
  renameSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const baseEnv = { ...process.env };

function applyDotEnv(path) {
  if (!existsSync(path)) return;
  for (const raw of readFileSync(path, 'utf8').split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (/^(['"]).*\1$/.test(value)) value = value.slice(1, -1);
    if (process.env[key] === undefined) process.env[key] = value;
  }
}

applyDotEnv(join(here, '.env'));

async function bootstrapIfNeeded() {
  if (existsSync(join(here, '..', '.git'))) return;
  const needBootstrap =
    !existsSync(join(here, 'auto_update.mjs')) ||
    !existsSync(join(here, 'index.mjs')) ||
    !existsSync(join(here, 'web', 'index.html'));
  if (!needBootstrap) return;

  const repo = String(process.env.AUTO_UPDATE_REPO || 'Kevinsamt/projectkamp').trim();
  const branch = String(process.env.AUTO_UPDATE_BRANCH || 'deploy').trim();
  const token = String(process.env.AUTO_UPDATE_TOKEN || process.env.GITHUB_TOKEN || '').trim();
  const url = String(
    process.env.AUTO_UPDATE_TARBALL_URL ||
      (token
        ? `https://api.github.com/repos/${repo}/tarball/${branch}`
        : `https://github.com/${repo}/archive/refs/heads/${branch}.tar.gz`),
  ).trim();

  console.log(`[bootstrap] Mengunduh paket PAMAS dari ${repo}@${branch}...`);
  const tmpRoot = join(here, `.tmp-boot-${Date.now()}`);
  const archive = `${tmpRoot}.tar.gz`;
  try {
    const res = await fetch(url, {
      redirect: 'follow',
      headers: token
        ? {
            authorization: `Bearer ${token}`,
            accept: 'application/vnd.github+json',
            'user-agent': 'pamas-auto-updater',
          }
        : {},
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const buf = Buffer.from(await res.arrayBuffer());
    writeFileSync(archive, buf);
    mkdirSync(tmpRoot, { recursive: true });
    await new Promise((resolve, reject) => {
      const p = spawn('tar', ['-xzf', archive, '-C', tmpRoot, '--strip-components=1'], {
        stdio: 'inherit',
      });
      p.on('error', reject);
      p.on('exit', (code) => (code === 0 ? resolve() : reject(new Error(`tar kode ${code}`))));
    });
    for (const f of [
      'index.mjs',
      'otp_core.mjs',
      'tunnel.mjs',
      'auto_update.mjs',
      'user_store.mjs',
      'portal_data_store.mjs',
      'package.json',
      'version.json',
    ]) {
      const src = join(tmpRoot, f);
      if (existsSync(src)) copyFileSync(src, join(here, f));
    }
    for (const d of ['web', 'deploy', 'whatsapp-bot']) {
      const src = join(tmpRoot, d);
      if (!existsSync(src)) continue;
      const dst = join(here, d);
      const next = `${dst}.new`;
      rmSync(next, { recursive: true, force: true });
      cpSync(src, next, { recursive: true });
      rmSync(dst, { recursive: true, force: true });
      renameSync(next, dst);
    }
    console.log('[bootstrap] Paket PAMAS siap.');
  } finally {
    rmSync(archive, { force: true });
    rmSync(tmpRoot, { recursive: true, force: true });
  }
}

await bootstrapIfNeeded();
const { startAutoUpdater } = await import('./auto_update.mjs');
const { startConfiguredTunnel } = await import('./tunnel.mjs');

let child = null;
let shuttingDown = false;
let restarting = false;
let tunnelHandle = null;

function spawnServer() {
  restarting = false;
  child = spawn(process.execPath, [join(here, 'index.mjs')], {
    cwd: here,
    env: { ...baseEnv, PAMAS_SUPERVISED: '1', PAMAS_TUNNEL_MANAGED: '1' },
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
      console.error(
        `[supervisor] Server berhenti (kode ${code}${signal ? `, ${signal}` : ''}); restart dalam 2 dtk...`,
      );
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
    tunnelHandle?.stop();
    if (child && child.exitCode === null) {
      child.kill(sig);
    } else {
      process.exit(0);
    }
  });
}

const tunnelPort = Number(process.env.SERVER_PORT || process.env.PORT || 8001);
tunnelHandle = await startConfiguredTunnel(here, {
  port: tunnelPort,
  env: process.env,
}).catch((error) => {
  console.error('[tunnel]', error.message);
  return null;
});

const updater = startAutoUpdater(here, {
  env: process.env,
  onUpdated: restartForUpdate,
});

spawnServer();
