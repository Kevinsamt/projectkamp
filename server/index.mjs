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
//   POST /api/whatsapp/incoming   → dipanggil plugin bot WhatsApp
//   POST /api/otp/verify          → dipanggil aplikasi untuk cek kode

import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, statSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { dirname, extname, join, resolve, sep } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { OtpStore, botReply, maskPhone, normalizePhone, secretsMatch } from './otp_core.mjs';

const MAX_BODY_BYTES = 16 * 1024;

/** Muat KEY=VALUE dari file .env tanpa menimpa environment yang sudah ada. */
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
    if (env[key] === undefined) env[key] = value;
  }
  return true;
}

export function loadConfig(env = process.env) {
  const config = {
    // SERVER_PORT diberikan otomatis oleh panel Pterodactyl/Betabotz.
    port: Number(env.PORT || env.SERVER_PORT || 8001),
    host: env.HOST || (env.SERVER_PORT ? '0.0.0.0' : '127.0.0.1'),
    webRoot: env.WEB_ROOT ? resolve(env.WEB_ROOT) : '',
    allowedOrigins: String(env.CORS_ALLOWED_ORIGINS || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean),
    botNumber: normalizePhone(env.WHATSAPP_BOT_NUMBER) ?? '',
    webhookSecret: env.WHATSAPP_BOT_WEBHOOK_SECRET || '',
    keyword: String(env.OTP_KEYWORD || 'PAMAS').trim().toUpperCase(),
    ttlMinutes: Number(env.OTP_TTL_MINUTES || 5),
    trustProxy: env.TRUST_PROXY === '1',
  };
  const problems = [];
  if (!config.botNumber) problems.push('WHATSAPP_BOT_NUMBER belum diisi / tidak valid');
  if (config.webhookSecret.length < 32) {
    problems.push('WHATSAPP_BOT_WEBHOOK_SECRET minimal 32 karakter');
  }
  if (!/^[A-Z0-9]{3,20}$/.test(config.keyword)) {
    problems.push('OTP_KEYWORD harus 3–20 huruf/angka tanpa spasi');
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

export function createApp(config, { store, now } = {}) {
  const otp =
    store ??
    new OtpStore({
      // Kode tidak perlu bertahan setelah restart, jadi secret HMAC acak.
      secret: randomBytes(32).toString('hex'),
      now,
      config: { ttlMs: config.ttlMinutes * 60 * 1000 },
    });
  const verifyLimiter = new IpLimiter({ limit: 30, windowMs: 5 * 60 * 1000, now });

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
        keyword: config.keyword,
        ttlMinutes: config.ttlMinutes,
      });
    }

    if (req.method === 'POST' && path === '/api/whatsapp/incoming') {
      if (!secretsMatch(req.headers['x-bot-webhook-secret'], config.webhookSecret)) {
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
      if (result === 'success') return send(res, 200, { verified: true });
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
  const body = await readFile(file);
  const ext = extname(file).toLowerCase();
  const longCache = /[\\/](canvaskit|assets)[\\/]/.test(file.slice(webRoot.length));
  res.writeHead(200, {
    'content-type': CONTENT_TYPES[ext] ?? 'application/octet-stream',
    'cache-control': longCache ? 'public, max-age=86400' : 'no-cache',
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'same-origin',
  });
  return res.end(req.method === 'HEAD' ? undefined : body);
}

class HttpError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

// Dijalankan langsung (bukan diimpor oleh test).
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const here = dirname(fileURLToPath(import.meta.url));
  loadDotEnv(join(here, '.env'));
  // Paket hosting: web/ berada di sebelah index.mjs.
  if (!process.env.WEB_ROOT && existsSync(join(here, 'web', 'index.html'))) {
    process.env.WEB_ROOT = join(here, 'web');
  }
  const { config, problems } = loadConfig();
  if (problems.length > 0) {
    console.error('[otp] Konfigurasi belum lengkap:\n - ' + problems.join('\n - '));
    process.exit(1);
  }
  createApp(config).listen(config.port, config.host, () => {
    console.log(
      `[otp] PAMAS OTP server di http://${config.host}:${config.port} ` +
        `(kata kunci "${config.keyword}", bot ${maskPhone(config.botNumber)})` +
        (config.webRoot ? ` + aplikasi web dari ${config.webRoot}` : ''),
    );
  });
}
