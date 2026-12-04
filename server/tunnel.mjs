// Cloudflare Tunnel opsional: membuat server PAMAS bisa dibuka dari internet
// (mis. https://pamas.stbhinneka.my.id) tanpa membuka port di panel. Tunnel
// menyambung KELUAR ke Cloudflare, jadi cocok untuk panel Betabotz/Pterodactyl
// yang port-nya tidak bisa diakses publik.
//
// Aktif bila CLOUDFLARE_TUNNEL_TOKEN diisi di .env. Program `cloudflared`
// (resmi dari Cloudflare) diunduh sekali ke folder bin/ lalu dijalankan
// berdampingan dengan server; bila berhenti, dijalankan ulang otomatis.

import { spawn } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const RELEASE_BASE = 'https://github.com/cloudflare/cloudflared/releases/latest/download';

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

/**
 * Jalankan tunnel bila token ada. Token dikirim lewat environment (bukan
 * argumen) agar tidak terlihat di daftar proses.
 */
export async function startTunnel(dir, { env = process.env, log = console.log, maxRestarts = Infinity } = {}) {
  const token = String(env.CLOUDFLARE_TUNNEL_TOKEN || '').trim();
  if (!token) return null;
  if (token.includes('ISI_') || token.length < 50) {
    log('[tunnel] CLOUDFLARE_TUNNEL_TOKEN belum diisi dengan benar — tunnel tidak dijalankan.');
    return null;
  }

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
    child = spawn(bin, ['tunnel', '--no-autoupdate', 'run'], {
      env: { ...env, TUNNEL_TOKEN: token },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    const relay = (chunk) => {
      for (const line of String(chunk).split(/\r?\n/)) {
        if (!line.trim()) continue;
        // Tampilkan hanya baris penting agar Console panel tetap rapi.
        if (/ERR|WRN|Registered tunnel connection|error|failed/i.test(line)) {
          log(`[tunnel] ${line.replace(/^\S+\s+/, '')}`);
        }
      }
    };
    child.stdout.on('data', relay);
    child.stderr.on('data', relay);
    child.on('exit', (code) => {
      if (stopped) return;
      restarts += 1;
      if (restarts > maxRestarts) {
        log('[tunnel] cloudflared berhenti terus; tunnel dimatikan. Cek token.');
        return;
      }
      const delay = Math.min(30_000, 2_000 * restarts);
      log(`[tunnel] cloudflared berhenti (kode ${code}); dijalankan ulang dalam ${delay / 1000} detik.`);
      setTimeout(run, delay).unref();
    });
  };
  run();
  log('[tunnel] Cloudflare Tunnel dijalankan.');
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
