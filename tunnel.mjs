// Cloudflare Tunnel opsional: membuat server PAMAS bisa dibuka dari internet
// (mis. https://pamas.stbhinneka.my.id atau Quick Tunnel gratis
// https://xxxx.trycloudflare.com) tanpa membuka port di panel. Tunnel
// menyambung KELUAR ke Cloudflare, jadi cocok untuk panel Betabotz/Pterodactyl
// yang port-nya tidak bisa diakses publik.
//
// - Jika CLOUDFLARE_TUNNEL_TOKEN diisi: memakai tunnel permanen berdomain.
// - Jika kosong di server hosting (atau CLOUDFLARE_QUICK_TUNNEL=1): memakai
//   Cloudflare Quick Tunnel gratis dan mencetak link HTTPS ke Console.

import { spawn } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const RELEASE_BASE = 'https://github.com/cloudflare/cloudflared/releases/latest/download';
const QUICK_URL_RE = /https:\/\/[a-z0-9-]+\.trycloudflare\.com/i;

export function extractQuickTunnelUrl(line) {
  const match = String(line || '').match(QUICK_URL_RE);
  return match ? match[0] : null;
}

export function cloudflaredDownloadUrl(arch = process.arch, env = process.env) {
  if (env.CLOUDFLARED_DOWNLOAD_URL) return env.CLOUDFLARED_DOWNLOAD_URL;
  const name = { x64: 'amd64', arm64: 'arm64', arm: 'arm', ia32: '386' }[arch];
  if (!name) throw new Error(`Arsitektur ${arch} tidak didukung cloudflared`);
  return `${RELEASE_BASE}/cloudflared-linux-${name}`;
}

/** Pastikan bin/cloudflared ada; unduh bila belum. Mengembalikan path-nya. */
export async function ensureCloudflared(dir, { env = process.env, log = console.log } = {}) {
  const binDir = join(dir, 'bin');
  const bin = join(binDir, 'cloudflared');
  if (existsSync(bin)) return bin;
  const url = cloudflaredDownloadUrl(process.arch, env);
  log(`[tunnel] Mengunduh cloudflared dari ${url} (sekali saja)...`);
  const res = await fetch(url, { redirect: 'follow' });
  if (!res.ok) throw new Error(`Gagal mengunduh cloudflared: HTTP ${res.status}`);
  const data = Buffer.from(await res.arrayBuffer());
  if (data.length < 1000) throw new Error('File cloudflared yang diunduh tidak valid');
  mkdirSync(binDir, { recursive: true });
  const tmp = `${bin}.download`;
  writeFileSync(tmp, data);
  chmodSync(tmp, 0o755);
  renameSync(tmp, bin);
  log(`[tunnel] cloudflared siap (${(data.length / 1024 / 1024).toFixed(1)} MB).`);
  return bin;
}

async function spawnCloudflaredLoop(
  dir,
  { args, spawnEnv, env = process.env, log = console.log, maxRestarts = Infinity, startLabel, onLine },
) {
  let bin;
  try {
    bin = await ensureCloudflared(dir, { env, log });
  } catch (error) {
    log(`[tunnel] ${error.message}. Server tetap jalan tanpa tunnel.`);
    return null;
  }

  let restarts = 0;
  let stopped = false;
  let child;
  const run = () => {
    child = spawn(bin, args, {
      env: spawnEnv,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    const relay = (chunk) => {
      for (const line of String(chunk).split(/\r?\n/)) {
        const trimmed = line.trim();
        if (!trimmed) continue;
        onLine?.(trimmed);
        // Tampilkan hanya baris penting agar Console panel tetap rapi.
        if (/ERR|WRN|Registered tunnel connection|error|failed/i.test(trimmed)) {
          log(`[tunnel] ${trimmed.replace(/^\S+\s+/, '')}`);
        }
      }
    };
    child.stdout.on('data', relay);
    child.stderr.on('data', relay);
    child.on('exit', (code) => {
      if (stopped) return;
      restarts += 1;
      if (restarts > maxRestarts) {
        log('[tunnel] cloudflared berhenti terus; tunnel dimatikan.');
        return;
      }
      const delay = Math.min(30_000, 2_000 * restarts);
      log(`[tunnel] cloudflared berhenti (kode ${code}); dijalankan ulang dalam ${delay / 1000} detik.`);
      setTimeout(run, delay).unref();
    });
  };
  run();
  log(startLabel);
  return {
    stop() {
      stopped = true;
      child?.kill();
    },
    get restarts() {
      return restarts;
    },
  };
}

/**
 * Jalankan tunnel berdomain bila CLOUDFLARE_TUNNEL_TOKEN ada. Token dikirim
 * lewat environment (bukan argumen) agar tidak terlihat di daftar proses.
 */
export async function startTunnel(dir, { env = process.env, log = console.log, maxRestarts = Infinity } = {}) {
  const token = String(env.CLOUDFLARE_TUNNEL_TOKEN || '').trim();
  if (!token) return null;
  if (token.includes('ISI_') || token.length < 50) {
    log('[tunnel] CLOUDFLARE_TUNNEL_TOKEN belum diisi dengan benar — tunnel tidak dijalankan.');
    return null;
  }
  return spawnCloudflaredLoop(dir, {
    args: ['tunnel', '--no-autoupdate', 'run'],
    spawnEnv: { ...env, TUNNEL_TOKEN: token },
    env,
    log,
    maxRestarts,
    startLabel: '[tunnel] Cloudflare Tunnel dijalankan.',
  });
}

/**
 * Jalankan Cloudflare Quick Tunnel gratis (tanpa token/domain) yang memberi
 * alamat publik HTTPS sementara https://xxxx.trycloudflare.com di Console.
 */
export async function startQuickTunnel(
  dir,
  { port = 8001, env = process.env, log = console.log, maxRestarts = Infinity, onUrl } = {},
) {
  let announcedUrl = '';
  return spawnCloudflaredLoop(dir, {
    args: ['tunnel', '--no-autoupdate', '--url', `http://127.0.0.1:${port}`],
    spawnEnv: { ...env },
    env,
    log,
    maxRestarts,
    startLabel: `[tunnel] Menyiapkan link publik otomatis (Quick Tunnel -> 127.0.0.1:${port})...`,
    onLine: (line) => {
      const url = extractQuickTunnelUrl(line);
      if (url && url !== announcedUrl) {
        announcedUrl = url;
        log(`[tunnel] Link publik siap dibuka di browser: ${announcedUrl}`);
        onUrl?.(announcedUrl);
      }
    },
  });
}

/**
 * Jalankan tunnel sesuai .env/lingkungan: pakai CLOUDFLARE_TUNNEL_TOKEN bila ada,
 * atau Quick Tunnel gratis saat di hosting tanpa .git (bila tidak dimatikan).
 */
export async function startConfiguredTunnel(
  dir,
  { port = 8001, env = process.env, log = console.log } = {},
) {
  const token = String(env.CLOUDFLARE_TUNNEL_TOKEN || '').trim();
  if (token) {
    log(`[tunnel] Di Cloudflare, arahkan public hostname ke http://localhost:${port}`);
    return startTunnel(dir, { env, log });
  }
  const inHosting = !existsSync(join(dir, '..', '.git'));
  const quickFlag = String(env.CLOUDFLARE_QUICK_TUNNEL ?? '').trim().toLowerCase();
  const enableQuick =
    quickFlag === '1' || quickFlag === 'true' || (quickFlag === '' && inHosting);
  if (!enableQuick) return null;
  return startQuickTunnel(dir, { port, env, log });
}
