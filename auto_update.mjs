// Auto-updater tanpa dependency untuk server PAMAS (Betabotz Host & VPS).
// Mengecek version.json di branch rilis (default: `deploy`) secara berkala,
// mengunduh arsip rilis terbaru jika ada commit baru, mengekstrak hanya
// berkas runtime & folder web/ tanpa menyentuh .env, data/, atau bin/, lalu
// memicu restart proses server.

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
import { join } from 'node:path';

export const DEFAULT_REPO = 'Kevinsamt/projectkamp';
export const DEFAULT_BRANCH = 'deploy';

// Auto-update hanya boleh mengunduh dari host GitHub resmi. Mencegah .env
// yang diubah (atau salah isi) mengarahkan server mengunduh & menjalankan
// kode dari host penyerang. Override sadar-risiko: AUTO_UPDATE_ALLOW_ANY_HOST=1.
const ALLOWED_UPDATE_HOSTS = new Set([
  'github.com',
  'api.github.com',
  'raw.githubusercontent.com',
  'codeload.github.com',
  'objects.githubusercontent.com',
]);

export function assertAllowedUpdateHost(url, env = process.env) {
  if (String(env.AUTO_UPDATE_ALLOW_ANY_HOST || '').trim() === '1') return;
  let host;
  try {
    host = new URL(url).host.toLowerCase();
  } catch {
    throw new Error(`URL update tidak valid: ${url}`);
  }
  if (!ALLOWED_UPDATE_HOSTS.has(host)) {
    throw new Error(
      `Host update tidak diizinkan: ${host}. Auto-update hanya dari GitHub; ` +
        `set AUTO_UPDATE_ALLOW_ANY_HOST=1 di .env bila memang disengaja.`,
    );
  }
}

const RUNTIME_FILES = [
  'run.js',
  'index.mjs',
  'otp_core.mjs',
  'tunnel.mjs',
  'auto_update.mjs',
  'user_store.mjs',
  'portal_data_store.mjs',
  'package.json',
  'version.json',
];

const RUNTIME_DIRS = ['web', 'deploy', 'whatsapp-bot'];

export function shouldEnableAutoUpdate(dir, env = process.env) {
  const flag = String(env.AUTO_UPDATE_ENABLED ?? '').trim().toLowerCase();
  if (flag === '0' || flag === 'false' || flag === 'off') return false;
  if (flag === '1' || flag === 'true' || flag === 'on') return true;
  // Di repo git lokal (dev laptop), matikan default agar tidak menimpa source code.
  return !existsSync(join(dir, '..', '.git'));
}

export function resolveUpdateConfig(env = process.env) {
  const repo = String(env.AUTO_UPDATE_REPO || DEFAULT_REPO).trim();
  const branch = String(env.AUTO_UPDATE_BRANCH || DEFAULT_BRANCH).trim();
  const versionUrl = String(
    env.AUTO_UPDATE_VERSION_URL ||
      `https://raw.githubusercontent.com/${repo}/${branch}/version.json`,
  ).trim();
  const tarballUrl = String(
    env.AUTO_UPDATE_TARBALL_URL ||
      `https://github.com/${repo}/archive/refs/heads/${branch}.tar.gz`,
  ).trim();
  const token = String(env.AUTO_UPDATE_TOKEN || env.GITHUB_TOKEN || '').trim();
  const intervalSeconds = Math.max(15, Number(env.AUTO_UPDATE_INTERVAL_SECONDS || 60) || 60);
  return {
    repo,
    branch,
    versionUrl,
    tarballUrl,
    token,
    intervalMs: intervalSeconds * 1000,
  };
}

export function readLocalVersion(dir) {
  const file = join(dir, 'version.json');
  if (!existsSync(file)) return null;
  try {
    const data = JSON.parse(readFileSync(file, 'utf8'));
    return data && typeof data === 'object' ? data : null;
  } catch {
    return null;
  }
}

export function defaultExtractTarGz(archivePath, destDir) {
  return new Promise((resolve, reject) => {
    const child = spawn('tar', ['-xzf', archivePath, '-C', destDir, '--strip-components=1'], {
      stdio: ['ignore', 'ignore', 'pipe'],
    });
    let stderr = '';
    child.stderr.on('data', (chunk) => {
      stderr += String(chunk);
    });
    child.on('error', reject);
    child.on('exit', (code) => {
      if (code === 0) {
        resolve();
      } else {
        reject(new Error(`tar gagal (kode ${code}): ${stderr.trim()}`));
      }
    });
  });
}

function applyStageToDir(stageDir, targetDir) {
  for (const name of RUNTIME_FILES) {
    const src = join(stageDir, name);
    if (!existsSync(src)) continue;
    const dst = join(targetDir, name);
    const tmp = `${dst}.updating`;
    copyFileSync(src, tmp);
    renameSync(tmp, dst);
  }
  for (const dirName of RUNTIME_DIRS) {
    const src = join(stageDir, dirName);
    if (!existsSync(src)) continue;
    const dst = join(targetDir, dirName);
    const backup = `${dst}.old`;
    const staging = `${dst}.new`;
    rmSync(staging, { recursive: true, force: true });
    rmSync(backup, { recursive: true, force: true });
    cpSync(src, staging, { recursive: true });
    if (existsSync(dst)) {
      renameSync(dst, backup);
    }
    renameSync(staging, dst);
    rmSync(backup, { recursive: true, force: true });
  }
}

function isAllowedUpdateUrl(rawUrl) {
  try {
    const parsed = new URL(rawUrl);
    if (parsed.protocol === 'https:') return true;
    return (
      parsed.protocol === 'http:' &&
      (parsed.hostname === '127.0.0.1' || parsed.hostname === 'localhost')
    );
  } catch {
    return false;
  }
}

export async function checkAndApplyUpdate(
  dir,
  {
    env = process.env,
    fetchImpl = fetch,
    extractTarGz = defaultExtractTarGz,
    log = console.log,
  } = {},
) {
  const config = resolveUpdateConfig(env);
  if (!isAllowedUpdateUrl(config.versionUrl) || !isAllowedUpdateUrl(config.tarballUrl)) {
    return { updated: false, reason: 'insecure_url' };
  }
  assertAllowedUpdateHost(config.versionUrl, env);
  assertAllowedUpdateHost(config.tarballUrl, env);
  const authHeaders = config.token
    ? { authorization: `Bearer ${config.token}` }
    : {};
  const sep = config.versionUrl.includes('?') ? '&' : '?';
  const versionRes = await fetchImpl(`${config.versionUrl}${sep}_ts=${Date.now()}`, {
    headers: { 'cache-control': 'no-cache', pragma: 'no-cache', ...authHeaders },
  });
  if (!versionRes.ok) {
    if (versionRes.status === 401 || versionRes.status === 403 || versionRes.status === 404) {
      log(
        `[update] Gagal cek versi (HTTP ${versionRes.status}). Jika repo GitHub Private, ubah ke Public atau isi GITHUB_TOKEN di .env.`,
      );
    }
    return { updated: false, reason: `http_${versionRes.status}` };
  }
  const remote = await versionRes.json();
  const remoteCommit = String(remote?.commit || '').trim();
  if (!/^[0-9a-z_-]{7,64}$/i.test(remoteCommit)) {
    return { updated: false, reason: 'invalid_version' };
  }

  const local = readLocalVersion(dir);
  if (local?.commit === remoteCommit) {
    return { updated: false, reason: 'up_to_date', commit: remoteCommit };
  }

  const short = String(remote?.short || remoteCommit.slice(0, 7));
  log(`[update] Versi baru ditemukan (${short}); mengunduh paket...`);

  const tmpRoot = join(dir, `.tmp-update-${Date.now()}`);
  const archivePath = `${tmpRoot}.tar.gz`;
  try {
    const tarRes = await fetchImpl(config.tarballUrl, {
      redirect: 'follow',
      headers: authHeaders,
    });
    if (!tarRes.ok) {
      throw new Error(`gagal unduh arsip (HTTP ${tarRes.status})`);
    }
    const bytes = Buffer.from(await tarRes.arrayBuffer());
    if (bytes.length < 1024) {
      throw new Error('arsip update terlalu kecil / tidak valid');
    }
    writeFileSync(archivePath, bytes);
    mkdirSync(tmpRoot, { recursive: true });
    await extractTarGz(archivePath, tmpRoot);

    if (!existsSync(join(tmpRoot, 'index.mjs')) || !existsSync(join(tmpRoot, 'version.json'))) {
      throw new Error('isi arsip update tidak lengkap');
    }
    applyStageToDir(tmpRoot, dir);
    log(`[update] Paket ${short} diterapkan (.env & data/ tetap aman).`);
    return { updated: true, commit: remoteCommit, short };
  } finally {
    rmSync(archivePath, { force: true });
    rmSync(tmpRoot, { recursive: true, force: true });
  }
}

export function startAutoUpdater(
  dir,
  {
    env = process.env,
    fetchImpl = fetch,
    extractTarGz = defaultExtractTarGz,
    log = console.log,
    onUpdated = () => {},
    initialDelayMs = 5_000,
  } = {},
) {
  if (!shouldEnableAutoUpdate(dir, env)) {
    return null;
  }
  const config = resolveUpdateConfig(env);
  let stopped = false;
  let running = false;
  let timer = null;

  const tick = async () => {
    if (stopped || running) return;
    running = true;
    try {
      const result = await checkAndApplyUpdate(dir, { env, fetchImpl, extractTarGz, log });
      if (result.updated && !stopped) {
        await onUpdated(result);
      }
    } catch (error) {
      log(`[update] Gagal cek/terapkan update: ${error.message}`);
    } finally {
      running = false;
    }
  };

  log(
    `[update] Auto-update aktif (${config.repo}@${config.branch}, cek tiap ${Math.round(config.intervalMs / 1000)} dtk).`,
  );
  const firstTimer = setTimeout(tick, initialDelayMs);
  firstTimer.unref?.();
  timer = setInterval(tick, config.intervalMs);
  timer.unref?.();

  return {
    checkNow: tick,
    stop() {
      stopped = true;
      clearTimeout(firstTimer);
      if (timer) clearInterval(timer);
    },
  };
}
