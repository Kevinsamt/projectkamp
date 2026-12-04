// Server OTP PAMAS — tanpa dependency npm (Node.js 18+).
//
// Jalankan:  node server/index.mjs   (membaca .env di folder yang sama)
//
// Di hosting panel (Pterodactyl/Betabotz) server ini juga menyajikan aplikasi
// Flutter web dari folder web/ di sebelahnya, jadi cukup SATU port untuk
// aplikasi + /api. Port diambil dari SERVER_PORT yang diberikan panel.
// Endpoint (prefix /api):
//   GET  /api/health              → cek hidup
//   GET  /api/otp/config          → nomor bot & kata kunci (dipakai aplikasi)
//   POST /api/admin/login        → verifikasi kredensial admin dari .env
//   POST /api/whatsapp/incoming   → dipanggil plugin bot WhatsApp
//   POST /api/otp/verify          → dipanggil aplikasi untuk cek kode

import { randomBytes } from 'node:crypto';
import { createReadStream, existsSync, readFileSync, statSync } from 'node:fs';
import { createServer } from 'node:http';
import { dirname, extname, join, resolve, sep } from 'node:path';
import { pipeline } from 'node:stream';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { constants as zlibConstants, createGzip } from 'node:zlib';
import { AccountStore } from './auth_store.mjs';
import { OtpStore, botReply, maskPhone, normalizePhone, secretsMatch } from './otp_core.mjs';

const MAX_BODY_BYTES = 16 * 1024;

function normalizedEmail(value) {
  return String(value ?? '').trim().toLowerCase();
}

/** Muat KEY=VALUE dari .env; nilai environment kosong boleh diisi dari file. */
export function loadDotEnv(path, env = process.env) {
  if (!existsSync(path)) return false;
  for (const raw of readFileSync(path, 'utf8').split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (/^(['"]).*\1$/.test(value)) value = value.slice(1, -1);
    if (env[key] === undefined || String(env[key]).trim() === '') {
      env[key] = value;
    }
  }
  return true;
}

/** Keep PAMAS first for the app; retain configured commands as legacy aliases. */
function keywordList(value, ...extra) {
  const words = [value, ...extra]
    .filter(Boolean)
    .flatMap((v) => String(v).split(','))
    .map((w) => w.trim().toUpperCase())
    .filter(Boolean);
  return [...new Set(words)];
}

export function loadConfig(env = process.env) {
  const config = {
    // SERVER_PORT diberikan otomatis oleh panel Pterodactyl/Betabotz dan
    // selalu didahulukan, jadi PORT di .env hanya berlaku di VPS biasa.
    port: Number(env.SERVER_PORT || env.PORT || 8001),
    host: env.HOST || (env.SERVER_PORT ? '0.0.0.0' : '127.0.0.1'),
    webRoot: env.WEB_ROOT ? resolve(env.WEB_ROOT) : '',
    allowedOrigins: String(env.CORS_ALLOWED_ORIGINS || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean),
    botNumber: normalizePhone(env.WHATSAPP_BOT_NUMBER) ?? '',
    webhookSecret: env.WHATSAPP_BOT_WEBHOOK_SECRET || '',
    // Kata yang dikirim pengguna ke bot. Kata pertama tiap daftar dipakai
    // aplikasi untuk instruksi; sisanya alias.
    loginKeywords: keywordList(
      'PAMAS',
      env.OTP_LOGIN_KEYWORDS || 'LOGIN,MASUK',
      env.OTP_KEYWORD,
    ),
    registerKeywords: keywordList(
      'PAMAS',
      env.OTP_REGISTER_KEYWORDS || 'DAFTAR,REGISTER',
    ),
    ttlMinutes: Number(env.OTP_TTL_MINUTES || 5),
    trustProxy: env.TRUST_PROXY === '1',
    adminAccounts: Array.from({ length: 6 }, (_, index) => {
      const number = index + 1;
      return {
        email: String(env[`ADMIN_${number}_EMAIL`] || '').trim().toLowerCase(),
        password: String(env[`ADMIN_${number}_PASSWORD`] || ''),
      };
    }).filter((account) => account.email && account.password),
  };
  const problems = [];
  if (!config.botNumber) problems.push('WHATSAPP_BOT_NUMBER belum diisi / tidak valid');
  if (config.webhookSecret.length < 32) {
    problems.push('WHATSAPP_BOT_WEBHOOK_SECRET minimal 32 karakter');
  } else if (/replace-with|ISI_|GANTI/i.test(config.webhookSecret)) {
    problems.push('WHATSAPP_BOT_WEBHOOK_SECRET masih contoh; ganti dengan secret acak');
  }
  const all = [...config.loginKeywords, ...config.registerKeywords].filter(
    (keyword) => keyword !== 'PAMAS',
  );
  if (config.loginKeywords.length === 0 || config.registerKeywords.length === 0) {
    problems.push('OTP_LOGIN_KEYWORDS dan OTP_REGISTER_KEYWORDS tidak boleh kosong');
  } else if (all.some((k) => !/^[A-Z0-9]{3,20}$/.test(k))) {
    problems.push('Kata kunci OTP harus 3–20 huruf/angka tanpa spasi');
  } else if (new Set(all).size !== all.length) {
    problems.push('Kata kunci masuk & daftar tidak boleh sama');
  }
  return { config, problems };
}

/** Batas sederhana per IP (jendela geser). */
class IpLimiter {
  constructor({ limit, windowMs, now = () => Date.now() }) {
    Object.assign(this, { limit, windowMs, now, hits: new Map() });
  }

  allow(ip) {
    const now = this.now();
    const recent = (this.hits.get(ip) ?? []).filter((t) => now - t < this.windowMs);
    if (recent.length >= this.limit) {
      this.hits.set(ip, recent);
      return false;
    }
    recent.push(now);
    this.hits.set(ip, recent);
    if (this.hits.size > 10_000) this.hits.clear();
    return true;
  }
}

export function createApp(config, { store, now, accountStore } = {}) {
  const otp =
    store ??
    new OtpStore({
      // Kode tidak perlu bertahan setelah restart, jadi secret HMAC acak.
      secret: randomBytes(32).toString('hex'),
      now,
      config: { ttlMs: config.ttlMinutes * 60 * 1000 },
    });
  const verifyLimiter = new IpLimiter({ limit: 30, windowMs: 5 * 60 * 1000, now });
  const adminLoginLimiter = new IpLimiter({
    limit: 10,
    windowMs: 15 * 60 * 1000,
    now,
  });
  const authLimiter = new IpLimiter({
    limit: 20,
    windowMs: 15 * 60 * 1000,
    now,
  });
  const accounts = accountStore ?? new AccountStore(null);
  const verifiedPhones = new Map();
  const pendingLogins = new Map();
  const pendingAdminLogins = new Map();
  const currentTime = now ?? (() => Date.now());

  function hasPhoneGrant(phone, consume = false) {
    const normalized = normalizePhone(phone);
    const expiresAt = normalized ? verifiedPhones.get(normalized) : undefined;
    if (!expiresAt || expiresAt <= currentTime()) {
      if (normalized) verifiedPhones.delete(normalized);
      return false;
    }
    if (consume) verifiedPhones.delete(normalized);
    return true;
  }

  function createPendingLogin(map, accountId, phone) {
    const id = randomBytes(24).toString('hex');
    map.set(id, { accountId, phone, expiresAt: currentTime() + 5 * 60 * 1000 });
    return id;
  }

  function clientIp(req) {
    if (config.trustProxy) {
      const forwarded = String(req.headers['x-forwarded-for'] || '').split(',')[0].trim();
      if (forwarded) return forwarded;
    }
    return req.socket.remoteAddress || 'unknown';
  }

  function applyCors(req, res) {
    const origin = req.headers.origin;
    if (origin && config.allowedOrigins.includes(origin)) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
      res.setHeader('Access-Control-Allow-Headers', 'content-type');
      res.setHeader('Access-Control-Max-Age', '600');
    }
  }

  function send(res, status, body) {
    const json = JSON.stringify(body);
    res.writeHead(status, {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
    });
    res.end(json);
  }

  async function readJson(req) {
    const type = String(req.headers['content-type'] || '');
    if (!type.includes('application/json')) throw new HttpError(415, 'unsupported_media_type');
    let size = 0;
    const chunks = [];
    for await (const chunk of req) {
      size += chunk.length;
      if (size > MAX_BODY_BYTES) throw new HttpError(413, 'payload_too_large');
      chunks.push(chunk);
    }
    try {
      const value = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}');
      if (value === null || typeof value !== 'object') throw new Error('not object');
      return value;
    } catch {
      throw new HttpError(400, 'invalid_json');
    }
  }

  async function route(req, res) {
    const url = new URL(req.url, 'http://localhost');
    const path = url.pathname.replace(/\/+$/, '') || '/';
    applyCors(req, res);

    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      return res.end();
    }

    if (req.method === 'GET' && path === '/api/health') {
      return send(res, 200, { ok: true });
    }

    if (req.method === 'GET' && path === '/api/otp/config') {
      return send(res, 200, {
        whatsappBotNumber: config.botNumber,
        loginKeyword: config.loginKeywords[0],
        registerKeyword: config.registerKeywords[0],
        // Untuk aplikasi versi lama.
        keyword: config.loginKeywords[0],
        ttlMinutes: config.ttlMinutes,
      });
    }

    if (req.method === 'POST' && path === '/api/admin/login') {
      if (!adminLoginLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const email = String(body.email || '').trim().toLowerCase();
      const password = String(body.password || '');
      if (!email || !password) {
        return send(res, 400, { error: 'invalid_input' });
      }
      const adminAccounts = config.adminAccounts || [];
      if (adminAccounts.length === 0) {
        return send(res, 503, { error: 'admin_not_configured' });
      }
      const account = adminAccounts.find((item) => item.email === email);
      if (!account || !secretsMatch(password, account.password)) {
        return send(res, 401, { error: 'invalid_credentials' });
      }
      const name = email
        .split('@')[0]
        .replace(/[._-]+/g, ' ')
        .replace(/\b\w/g, (letter) => letter.toUpperCase());
      const phone = accounts.getAdminPhone(email);
      if (!phone) return send(res, 200, { authenticated: true, email, name });
      const loginId = createPendingLogin(pendingAdminLogins, email, phone);
      return send(res, 200, {
        authenticated: false,
        requiresOtp: true,
        email,
        name,
        phone,
        loginId,
      });
    }

    if (req.method === 'POST' && path === '/api/admin/complete-login') {
      const body = await readJson(req);
      const pending = pendingAdminLogins.get(String(body.loginId || ''));
      if (!pending || pending.expiresAt <= currentTime()) {
        pendingAdminLogins.delete(String(body.loginId || ''));
        return send(res, 401, { error: 'login_expired' });
      }
      if (!hasPhoneGrant(pending.phone, true)) {
        return send(res, 401, { error: 'otp_required' });
      }
      pendingAdminLogins.delete(String(body.loginId));
      return send(res, 200, {
        authenticated: true,
        email: pending.accountId,
        phone: pending.phone,
      });
    }

    if (req.method === 'POST' && path === '/api/admin/phone') {
      if (!authLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const email = normalizedEmail(body.email);
      const password = String(body.password || '');
      const phone = normalizePhone(body.phone);
      const account = (config.adminAccounts || []).find((item) => item.email === email);
      if (!account || !secretsMatch(password, account.password)) {
        return send(res, 401, { error: 'invalid_credentials' });
      }
      if (!phone || !hasPhoneGrant(phone, true)) {
        return send(res, 401, { error: 'otp_required' });
      }
      accounts.setAdminPhone(email, phone);
      return send(res, 200, { saved: true, phone });
    }

    if (req.method === 'POST' && path === '/api/auth/login') {
      if (!authLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const result = accounts.authenticate(body.identifier, body.password);
      if (result.status === 'password_not_set') {
        return send(res, 409, { error: 'password_not_set' });
      }
      if (result.status !== 'success') {
        return send(res, 401, { error: 'invalid_credentials' });
      }
      const account = result.account;
      const loginId = createPendingLogin(pendingLogins, account.id, account.phone);
      return send(res, 200, {
        requiresOtp: true,
        loginId,
        account,
      });
    }

    if (req.method === 'POST' && path === '/api/auth/complete-login') {
      const body = await readJson(req);
      const loginId = String(body.loginId || '');
      const pending = pendingLogins.get(loginId);
      if (!pending || pending.expiresAt <= currentTime()) {
        pendingLogins.delete(loginId);
        return send(res, 401, { error: 'login_expired' });
      }
      if (!hasPhoneGrant(pending.phone, true)) {
        return send(res, 401, { error: 'otp_required' });
      }
      const account = accounts.getAccount(pending.accountId);
      pendingLogins.delete(loginId);
      if (!account) return send(res, 401, { error: 'invalid_credentials' });
      return send(res, 200, { authenticated: true, account });
    }

    if (req.method === 'POST' && path === '/api/auth/register') {
      if (!authLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const phone = normalizePhone(body.phone);
      if (!phone || !hasPhoneGrant(phone, true)) {
        return send(res, 401, { error: 'otp_required' });
      }
      const result = accounts.registerMember({
        email: body.email,
        phone,
        password: body.password,
        name: body.name,
        profile: body.profile,
      });
      if (result.status === 'invalid_input') {
        return send(res, 400, { error: 'invalid_input' });
      }
      if (result.status === 'contact_taken') {
        return send(res, 409, { error: 'contact_taken' });
      }
      return send(res, 201, { account: result.account });
    }

    if (req.method === 'POST' && path === '/api/auth/set-password') {
      if (!authLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const phone = normalizePhone(body.phone);
      if (!phone || !hasPhoneGrant(phone, true)) {
        return send(res, 401, { error: 'otp_required' });
      }
      const result = accounts.setPassword({
        email: body.email,
        phone,
        password: body.password,
      });
      if (result.status === 'invalid_input') {
        return send(res, 400, { error: 'invalid_input' });
      }
      if (result.status === 'contact_mismatch') {
        return send(res, 409, { error: 'contact_mismatch' });
      }
      if (result.status === 'not_found') {
        return send(res, 404, { error: 'account_not_found' });
      }
      return send(res, 200, { account: result.account });
    }

    if (req.method === 'POST' && path === '/api/whatsapp/incoming') {
      if (!secretsMatch(req.headers['x-bot-webhook-secret'], config.webhookSecret)) {
        console.warn(
          '[otp] Pesan bot DITOLAK: secret tidak cocok. Samakan SECRET_WEBHOOK di ' +
            'pamas-otp.js dengan WHATSAPP_BOT_WEBHOOK_SECRET di .env, lalu restart.',
        );
        return send(res, 401, { error: 'unauthorized' });
      }
      const body = await readJson(req);
      const reply = botReply(otp, body, config);
      const phone = normalizePhone(body.from);
      console.log(
        `[otp] pesan masuk dari ${phone ? maskPhone(phone) : 'nomor tidak dikenal'}`,
      );
      return send(res, 200, { reply });
    }

    if (req.method === 'POST' && path === '/api/otp/verify') {
      if (!verifyLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const result = otp.verify(body.phone, body.code);
      if (result === 'success') {
        const phone = normalizePhone(body.phone);
        if (phone) verifiedPhones.set(phone, currentTime() + 5 * 60 * 1000);
        return send(res, 200, { verified: true });
      }
      const status = result === 'too_many_attempts' ? 429 : 400;
      return send(res, status, { verified: false, error: result });
    }

    if (path.startsWith('/api')) return send(res, 404, { error: 'not_found' });
    if (config.webRoot && (req.method === 'GET' || req.method === 'HEAD')) {
      return serveStatic(config.webRoot, path, req, res);
    }
    return send(res, 404, { error: 'not_found' });
  }

  return createServer((req, res) => {
    route(req, res).catch((error) => {
      if (error instanceof HttpError) return send(res, error.status, { error: error.code });
      console.error('[otp] error tak terduga:', error);
      return send(res, 500, { error: 'internal_error' });
    });
  });
}

const CONTENT_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.woff2': 'font/woff2',
  '.frag': 'text/plain; charset=utf-8',
  '.map': 'application/json; charset=utf-8',
  '.bin': 'application/octet-stream',
  '.txt': 'text/plain; charset=utf-8',
};

/** Sajikan Flutter web; path tanpa ekstensi jatuh ke index.html (SPA). */
async function serveStatic(webRoot, urlPath, req, res) {
  let decoded;
  try {
    decoded = decodeURIComponent(urlPath);
  } catch {
    res.writeHead(400);
    return res.end();
  }
  let file = resolve(webRoot, `.${decoded === '/' ? '/index.html' : decoded}`);
  // Cegah path traversal keluar dari folder web/.
  if (file !== webRoot && !file.startsWith(webRoot + sep)) {
    res.writeHead(403);
    return res.end();
  }
  if (!existsSync(file) || statSync(file).isDirectory()) {
    if (extname(decoded)) {
      res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
      return res.end('Not found');
    }
    file = join(webRoot, 'index.html');
  }
  const fileStat = statSync(file);
  const ext = extname(file).toLowerCase();
  const longCache = /[\\/](canvaskit|assets)[\\/]/.test(file.slice(webRoot.length));
  const acceptsGzip = String(req.headers['accept-encoding'] || '')
    .split(',')
    .some((encoding) => {
      const [name, ...parameters] = encoding.trim().split(';');
      if (name.toLowerCase() !== 'gzip') return false;
      const quality = parameters.find((parameter) => /^\s*q=/i.test(parameter));
      return !quality || Number(quality.split('=')[1]) > 0;
    });
  const compressible = /\.(?:css|html|js|json|mjs|svg|txt)$/.test(ext);
  const etag = `"${fileStat.size.toString(16)}-${Math.trunc(fileStat.mtimeMs).toString(16)}"`;
  const modifiedSince = Date.parse(String(req.headers['if-modified-since'] || ''));
  const notModified =
    req.headers['if-none-match'] === etag ||
    (!req.headers['if-none-match'] &&
      Number.isFinite(modifiedSince) &&
      Math.trunc(fileStat.mtimeMs / 1000) <= Math.trunc(modifiedSince / 1000));
  const headers = {
    'content-type': CONTENT_TYPES[ext] ?? 'application/octet-stream',
    'cache-control': longCache ? 'public, max-age=86400' : 'no-cache',
    etag,
    'last-modified': fileStat.mtime.toUTCString(),
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'same-origin',
  };
  if (/\.(?:css|html|js|json|mjs|svg|txt)$/.test(ext)) {
    headers.vary = 'Accept-Encoding';
  }
  if (notModified) {
    res.writeHead(304, headers);
    return res.end();
  }
  if (req.method === 'HEAD') {
    if (acceptsGzip && compressible) headers['content-encoding'] = 'gzip';
    else headers['content-length'] = fileStat.size;
    res.writeHead(200, headers);
    return res.end();
  }

  const streams = [createReadStream(file)];
  if (acceptsGzip && compressible) {
    headers['content-encoding'] = 'gzip';
    streams.push(createGzip({ level: zlibConstants.Z_BEST_SPEED }));
  } else {
    headers['content-length'] = fileStat.size;
  }
  res.writeHead(200, headers);
  streams.push(res);
  pipeline(...streams, (error) => {
    if (!error || error.code === 'ERR_STREAM_PREMATURE_CLOSE') return;
    console.error(`[http] Gagal mengirim file ${file}:`, error);
    if (!res.headersSent) send(res, 500, { error: 'file_read_error' });
    else res.destroy();
  });
}

class HttpError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

/**
 * Jalankan server: muat .env di folder ini, sajikan web/ bila ada, lalu
 * dengarkan di port panel/konfigurasi. Dipanggil oleh run.js (panel
 * Betabotz) atau saat file ini dijalankan langsung.
 */
export function start() {
  const here = dirname(fileURLToPath(import.meta.url));
  loadDotEnv(join(here, '.env'));
  const configuredWebRoot = process.env.WEB_ROOT
    ? resolve(process.env.WEB_ROOT)
    : '';
  const bundledWebRoot = join(here, 'web');
  if (configuredWebRoot && existsSync(join(configuredWebRoot, 'index.html'))) {
    process.env.WEB_ROOT = configuredWebRoot;
  } else if (existsSync(join(bundledWebRoot, 'index.html'))) {
    if (configuredWebRoot) {
      console.warn(
        `[otp] WEB_ROOT=${configuredWebRoot} tidak berisi index.html; ` +
          `menggunakan web bawaan ${bundledWebRoot}.`,
      );
    }
    process.env.WEB_ROOT = bundledWebRoot;
  } else if (configuredWebRoot) {
    console.error(
      `[otp] index.html tidak ditemukan di WEB_ROOT=${configuredWebRoot} ` +
        `atau ${bundledWebRoot}.`,
    );
    process.env.WEB_ROOT = configuredWebRoot;
  } else {
    console.error(`[otp] ${join(bundledWebRoot, 'index.html')} tidak ditemukan.`);
  }
  const { config, problems } = loadConfig();
  if (problems.length > 0) {
    console.error('[otp] Konfigurasi belum lengkap (cek file .env):\n - ' + problems.join('\n - '));
    process.exit(1);
  }
  const env = process.env;
  if (env.SERVER_PORT) {
    console.log(`[otp] Port ${config.port} dari panel (SERVER_PORT).`);
    if (env.PORT && env.PORT !== env.SERVER_PORT) {
      console.log(`[otp] PORT=${env.PORT} di .env diabaikan karena berjalan di panel.`);
    }
  }
  const accountStore = new AccountStore(join(here, 'data', 'accounts.json'));
  return createApp(config, { accountStore }).listen(config.port, config.host, () => {
    console.log(
      `[otp] PAMAS OTP server di http://${config.host}:${config.port} ` +
        `(masuk: ${config.loginKeywords.join('/')}, daftar: ` +
        `${config.registerKeywords.join('/')}, bot ${maskPhone(config.botNumber)})` +
        (config.webRoot ? ` + aplikasi web dari ${config.webRoot}` : ''),
    );
  });
}

// Dijalankan langsung: node index.mjs (bukan diimpor oleh run.js / test).
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) start();
