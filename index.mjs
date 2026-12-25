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
//   POST /api/otp/request         → aplikasi membuka permintaan kode
//   POST /api/otp/verify          → dipanggil aplikasi untuk cek kode
//
// Bot hanya membalas kode untuk nomor yang sedang punya permintaan dari
// aplikasi: login (dibuka saat password benar), daftar, lupa password, atau
// ganti nomor. Satu permintaan = satu kode: PAMAS berikutnya tidak memberi
// kode baru sampai pengguna menekan "Kirim ulang kode" di aplikasi. Setelah
// kode terverifikasi, permintaan ditutup.

import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import { dirname, extname, join, resolve, sep } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { promisify } from 'node:util';
import {
  brotliCompress as brotliCallback,
  constants as zlibConstants,
  gzip as gzipCallback,
} from 'node:zlib';
import {
  OtpStore,
  botReply,
  commandOf,
  maskPhone,
  normalizePhone,
  secretsMatch,
} from './otp_core.mjs';
import { startConfiguredTunnel } from './tunnel.mjs';
import { PortalDataStore, jobMatchesUser } from './portal_data_store.mjs';
import { UserStore, isAwaitingVerification, safeUserView } from './user_store.mjs';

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

/** "pamas, otp" → ["PAMAS", "OTP"]. */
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
    // Kata yang dikirim pengguna ke bot, sama untuk daftar, masuk, dan
    // ganti nomor. Kata pertama dipakai aplikasi untuk instruksi; sisanya alias.
    keywords: keywordList(env.OTP_KEYWORDS || env.OTP_KEYWORD || 'PAMAS'),
    ttlMinutes: Number(env.OTP_TTL_MINUTES || 5),
    trustProxy: env.TRUST_PROXY === '1',
    dataFile: env.DATA_FILE ? resolve(env.DATA_FILE) : '',
    portalFile: env.PORTAL_FILE ? resolve(env.PORTAL_FILE) : '',
  };
  const problems = [];
  if (!config.botNumber) problems.push('WHATSAPP_BOT_NUMBER belum diisi / tidak valid');
  if (config.webhookSecret.length < 32) {
    problems.push('WHATSAPP_BOT_WEBHOOK_SECRET minimal 32 karakter');
  } else if (/replace-with|ISI_|GANTI/i.test(config.webhookSecret)) {
    problems.push('WHATSAPP_BOT_WEBHOOK_SECRET masih contoh; ganti dengan secret acak');
  }
  if (config.keywords.some((k) => !/^[A-Z0-9]{3,20}$/.test(k))) {
    problems.push('OTP_KEYWORDS harus 3–20 huruf/angka tanpa spasi');
  }
  // Pengaturan versi lama (LOGIN/DAFTAR/RESET) sudah tidak dipakai.
  const legacy = ['OTP_LOGIN_KEYWORDS', 'OTP_REGISTER_KEYWORDS', 'OTP_RESET_KEYWORDS'].filter(
    (k) => env[k],
  );
  return { config, problems, legacy };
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

export function createApp(config, { store, userStore, portalStore, now, env = process.env } = {}) {
  const otp =
    store ??
    new OtpStore({
      // Kode tidak perlu bertahan setelah restart, jadi secret HMAC acak.
      secret: randomBytes(32).toString('hex'),
      now,
      config: { ttlMs: config.ttlMinutes * 60 * 1000 },
    });
  const users = userStore ?? new UserStore({ dataFile: config.dataFile || '', env });
  const portal = portalStore ?? new PortalDataStore({ dataFile: config.portalFile || '', now });
  const verifyLimiter = new IpLimiter({ limit: 30, windowMs: 5 * 60 * 1000, now });
  // Batasi tebakan kata sandi per IP dan per akun agar rotasi proxy tidak
  // bisa dipakai untuk brute-force.
  const loginLimiter = new IpLimiter({ limit: 20, windowMs: 5 * 60 * 1000, now });
  const accountLimiter = new IpLimiter({ limit: 10, windowMs: 10 * 60 * 1000, now });
  const currentTime = now ?? (() => Date.now());

  // Nomor yang boleh menerima kode dari bot: nomor → { expiresAt, issued }.
  const otpRequests = new Map();
  const OTP_REQUEST_MS = 5 * 60 * 1000;

  function openOtpRequest(phone) {
    const normalized = normalizePhone(phone);
    if (!normalized) return;
    otpRequests.set(normalized, {
      expiresAt: currentTime() + OTP_REQUEST_MS,
      issued: false,
    });
    if (otpRequests.size > 10_000) otpRequests.clear();
  }

  /** Permintaan kode yang masih berlaku untuk [phone], atau `undefined`. */
  function otpRequestFor(phone) {
    const normalized = normalizePhone(phone);
    const request = normalized ? otpRequests.get(normalized) : undefined;
    if (!request || request.expiresAt <= currentTime()) {
      if (normalized) otpRequests.delete(normalized);
      return undefined;
    }
    return request;
  }

  function clientIp(req) {
    if (config.trustProxy) {
      // Pakai header yang diisi infrastruktur tepercaya. CF-Connecting-IP
      // (Cloudflare) dan X-Real-IP (nginx) di-set oleh proxy dan tidak
      // diteruskan dari klien, jadi tidak bisa dipalsukan.
      const cf = String(req.headers['cf-connecting-ip'] || '').trim();
      if (cf) return cf;
      const real = String(req.headers['x-real-ip'] || '').trim();
      if (real) return real;
      // Proxy tepercaya menambahkan IP klien asli di AKHIR daftar; nilai
      // paling depan dikirim klien sendiri, jadi JANGAN dipercaya (mencegah
      // bypass batas percobaan dengan memalsukan X-Forwarded-For).
      const hops = String(req.headers['x-forwarded-for'] || '')
        .split(',')
        .map((part) => part.trim())
        .filter(Boolean);
      if (hops.length > 0) return hops[hops.length - 1];
    }
    return req.socket.remoteAddress || 'unknown';
  }

  function applyCors(req, res) {
    const origin = req.headers.origin;
    if (origin && config.allowedOrigins.includes(origin)) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PATCH, DELETE, OPTIONS');
      res.setHeader('Access-Control-Allow-Headers', 'content-type, authorization');
      res.setHeader('Access-Control-Expose-Headers', 'x-otp-proof');
      res.setHeader('Access-Control-Max-Age', '600');
    }
  }

  function send(res, status, body, extraHeaders = {}) {
    const json = JSON.stringify(body);
    res.writeHead(status, {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
      'x-frame-options': 'DENY',
      'content-security-policy': "default-src 'none'; frame-ancestors 'none'",
      ...extraHeaders,
    });
    res.end(json);
  }

  async function readJson(req, maxBytes = MAX_BODY_BYTES) {
    const type = String(req.headers['content-type'] || '');
    if (!type.includes('application/json')) throw new HttpError(415, 'unsupported_media_type');
    let size = 0;
    const chunks = [];
    for await (const chunk of req) {
      size += chunk.length;
      if (size > maxBytes) throw new HttpError(413, 'payload_too_large');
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

  const sseClients = new Set();
  let portalVersion = 1;
  let usersVersion = 1;
  const heartbeat = setInterval(() => {
    for (const client of sseClients) {
      try {
        client.write(': ping\n\n');
      } catch {
        sseClients.delete(client);
      }
    }
  }, 25_000);
  if (typeof heartbeat.unref === 'function') heartbeat.unref();

  function broadcastEvent(scope) {
    if (scope === 'portal' || scope === 'all') portalVersion += 1;
    if (scope === 'users' || scope === 'all') usersVersion += 1;
    if (sseClients.size === 0) return;
    const frame = `data: ${JSON.stringify({
      scope,
      portalVersion,
      usersVersion,
      ts: currentTime(),
    })}\n\n`;
    for (const client of sseClients) {
      try {
        client.write(frame);
      } catch {
        sseClients.delete(client);
      }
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

    if (req.method === 'GET' && path === '/api/version') {
      return send(res, 200, {
        portalVersion,
        usersVersion,
        version: portalVersion + usersVersion,
      });
    }

    if (req.method === 'GET' && path === '/api/events') {
      if (sseClients.size >= 500) {
        return send(res, 503, { error: 'too_many_connections' });
      }
      res.writeHead(200, {
        'content-type': 'text/event-stream; charset=utf-8',
        'cache-control': 'no-cache, no-transform',
        connection: 'keep-alive',
        'x-accel-buffering': 'no',
        'x-content-type-options': 'nosniff',
        'x-frame-options': 'DENY',
      });
      res.write(': connected\n\n');
      sseClients.add(res);
      const drop = () => sseClients.delete(res);
      req.on('close', drop);
      res.on('error', drop);
      return;
    }

    if (req.method === 'GET' && path === '/api/otp/config') {
      return send(res, 200, {
        whatsappBotNumber: config.botNumber,
        keyword: config.keywords[0],
        // Untuk aplikasi versi lama yang membaca kata kunci terpisah.
        loginKeyword: config.keywords[0],
        registerKeyword: config.keywords[0],
        ttlMinutes: config.ttlMinutes,
      });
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
      const phone = normalizePhone(body.from);
      const isKeyword = config.keywords.includes(commandOf(body.text));
      const request = isKeyword ? otpRequestFor(phone) : undefined;
      let reply;
      if (isKeyword && !request) {
        reply =
          'Belum ada permintaan kode untuk nomor ini. Masuk dulu di ' +
          'aplikasi PAMAS (email/WhatsApp dan kata sandi), atau mulai daftar / ' +
          'lupa password, lalu kirim *PAMAS* lagi.';
      } else if (request?.issued) {
        reply =
          'Kode untuk permintaan ini sudah dikirim. Pakai kode di pesan ' +
          'sebelumnya. Bila kode kedaluwarsa atau tidak sampai, tekan ' +
          '*Kirim ulang kode* di aplikasi PAMAS, lalu kirim *PAMAS* lagi.';
      } else {
        reply = botReply(otp, body, config);
        // Tandai terkirim hanya bila kode benar-benar dibuat (bukan balasan
        // "tunggu" karena cooldown).
        if (request && /\*\d{6}\*/.test(reply)) request.issued = true;
      }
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
      const targetPhone = normalizePhone(body.phone);
      if (targetPhone && !accountLimiter.allow(`verify:${targetPhone}`)) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const result = otp.verify(body.phone, body.code);
      if (result === 'success') {
        const verifiedPhone = normalizePhone(body.phone);
        if (verifiedPhone) otpRequests.delete(verifiedPhone);
        const otpProof = users.issueOtpProof(body.phone);
        return send(res, 200, { verified: true }, otpProof ? { 'x-otp-proof': otpProof } : {});
      }
      const status = result === 'too_many_attempts' ? 429 : 400;
      return send(res, status, { verified: false, error: result });
    }

    if (req.method === 'POST' && path === '/api/otp/request') {
      if (!loginLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      let phone = normalizePhone(body.phone);
      switch (body.purpose) {
        case 'login': {
          // "Kirim ulang kode" saat login: hanya bila kata sandi benar.
          const result = users.verifyLoginWithPassword(
            String(body.contact || '').trim(),
            typeof body.password === 'string' ? body.password : '',
          );
          if (result.error === 'banned') return send(res, 403, { error: 'banned' });
          if (result.error) return send(res, 401, { error: 'invalid_credentials' });
          phone = normalizePhone(result.user.whatsapp);
          break;
        }
        case 'register':
          // Sengaja tidak mengecek apakah nomor sudah terdaftar di sini,
          // agar tidak bisa dipakai menebak nomor anggota (enumeration).
          break;
        case 'reset': {
          // Hanya buka permintaan kode kalau nomor benar-benar terdaftar dan
          // tidak diblokir, tapi tetap balas 200 yang identik agar tidak
          // membocorkan daftar nomor terdaftar.
          const existing = phone ? users.findByContact('whatsapp', phone) : null;
          if (!phone) return send(res, 400, { error: 'invalid_phone' });
          if (existing && existing.status !== 'banned') {
            openOtpRequest(phone);
          }
          return send(res, 200, { requested: true, ttlMinutes: OTP_REQUEST_MS / 60000 });
        }
        case 'contact':
          break;
        case 'delete': {
          const authHeader = String(req.headers.authorization || '');
          const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
          const requester = users.userForToken(token);
          if (!requester) return send(res, 401, { error: 'unauthorized' });
          phone = normalizePhone(requester.whatsapp);
          break;
        }
        default:
          return send(res, 400, { error: 'invalid_purpose' });
      }
      if (!phone) return send(res, 400, { error: 'invalid_phone' });
      openOtpRequest(phone);
      return send(res, 200, { requested: true, ttlMinutes: OTP_REQUEST_MS / 60000 });
    }

    const authHeader = String(req.headers.authorization || '');
    const bearerToken = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
    const actor = users.userForToken(bearerToken);
    // Pendaftar yang belum di-ACC staff (menunggu / ditolak) hanya boleh
    // melihat status pendaftarannya, memperbaiki data, dan keluar.
    const awaitingVerification = isAwaitingVerification(actor);
    if (awaitingVerification) {
      const allowed =
        (req.method === 'GET' && path === '/api/auth/me') ||
        (req.method === 'POST' && path === '/api/auth/logout') ||
        (req.method === 'PATCH' && path === '/api/me') ||
        (req.method === 'DELETE' && path === '/api/me') ||
        (req.method === 'GET' && path === '/api/portal') ||
        (req.method === 'GET' && path === '/api/users');
      if (!allowed && path.startsWith('/api/')) {
        return send(res, 403, { error: 'pending_verification' });
      }
    }

    if (req.method === 'GET' && path === '/api/users') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      if (awaitingVerification) return send(res, 200, { users: [] });
      return send(res, 200, { users: users.visibleUsersFor(actor) });
    }

    if (req.method === 'POST' && path === '/api/users') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 256 * 1024);
      const result = users.createUserByAdmin(actor, body);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error === 'contact_taken') return send(res, 409, { error: 'contact_taken' });
      if (result.error) return send(res, 400, { error: result.error });
      broadcastEvent('users');
      return send(res, 201, { user: safeUserView(result.user) });
    }

    // Satu pintu masuk: email / nomor WhatsApp + kata sandi, lalu bukti OTP
    // WhatsApp untuk nomor yang terdaftar di akun (verifikasi dua langkah).
    // Langkah 1 (tanpa otpProof) → 401 otp_required + nomor tujuan kode.
    // Langkah 2 (dengan otpProof dari /api/otp/verify) → token sesi.
    if (req.method === 'POST' && path === '/api/auth/login') {
      if (!loginLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const contact = String(body.contact || '').trim();
      const accountKey = `login:${normalizePhone(contact) || contact.toLowerCase()}`;
      if (contact && !accountLimiter.allow(accountKey)) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const password = typeof body.password === 'string' ? body.password : '';
      const result = users.verifyLoginWithPassword(contact, password);
      if (result.error === 'banned') return send(res, 403, { error: 'banned' });
      if (result.error) return send(res, 401, { error: 'invalid_credentials' });
      const phone = normalizePhone(result.user.whatsapp);
      // Akun tanpa nomor WhatsApp belum bisa menerima OTP (email belum punya
      // server SMTP), jadi cukup kata sandi.
      if (phone && !users.consumeOtpProof(body.otpProof, phone)) {
        // Kata sandi benar: buka permintaan kode untuk nomor akun, kecuali
        // permintaan sebelumnya masih berlaku (agar PAMAS tidak dibalas kode
        // baru hanya karena tombol Masuk ditekan lagi).
        if (!body.otpProof && !otpRequestFor(phone)) openOtpRequest(phone);
        return send(res, 401, { error: 'otp_required', otpPhone: phone });
      }
      const { token, expiresAt } = users.issueSession(result.user.id, {
        client: body.client,
      });
      portal.logActivity('login', result.user, 'Masuk ke aplikasi');
      return send(res, 200, { token, expiresAt, user: result.user });
    }

    if (req.method === 'POST' && path === '/api/auth/register') {
      const body = await readJson(req);
      const rawDraft = body.user && typeof body.user === 'object' ? body.user : body;
      const draft = {
        ...rawDraft,
        ...(typeof body.password === 'string' && body.password ? { password: body.password } : {}),
      };
      // Pendaftaran selalu wajib OTP WhatsApp untuk nomor yang didaftarkan
      // (kanal email belum punya server OTP, jadi tidak boleh dipakai).
      if (!users.consumeOtpProof(body.otpProof, draft.whatsapp)) {
        return send(res, 401, { error: 'otp_required' });
      }
      const result = users.registerMember(draft);
      if (result.error === 'contact_taken') return send(res, 409, { error: 'contact_taken' });
      if (result.error) return send(res, 400, { error: result.error });
      const { token, expiresAt } = users.issueSession(result.user.id, {
        client: body.client,
      });
      broadcastEvent('users');
      return send(res, 201, { token, expiresAt, user: safeUserView(result.user) });
    }

    if (req.method === 'POST' && path === '/api/auth/reset-password') {
      if (!loginLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const phone = String(body.phone || body.contact || '').trim();
      const password = typeof body.password === 'string' ? body.password : '';
      if (!users.consumeOtpProof(body.otpProof, phone)) {
        return send(res, 401, { error: 'otp_required' });
      }
      const result = users.resetPasswordWithOtp(phone, password);
      if (result.error === 'user_not_found') return send(res, 404, { error: 'user_not_found' });
      if (result.error === 'banned') return send(res, 403, { error: 'banned' });
      if (result.error) return send(res, 400, { error: result.error });
      if (result.user) {
        portal.logActivity('password', result.user, 'Reset kata sandi (lupa sandi)');
      }
      broadcastEvent('portal');
      return send(res, 200, { ok: true });
    }

    if (req.method === 'POST' && path === '/api/auth/logout') {
      if (actor) portal.logActivity('logout', actor, 'Keluar dari aplikasi');
      users.revokeSession(bearerToken);
      return send(res, 200, { ok: true });
    }

    if (req.method === 'GET' && path === '/api/auth/me') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      return send(res, 200, { user: safeUserView(actor) });
    }

    if (req.method === 'PATCH' && path === '/api/me') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 4 * 1024 * 1024);
      if (body.password !== undefined || body.currentPassword !== undefined) {
        if (!loginLimiter.allow(clientIp(req)) || !accountLimiter.allow(`pwd:${actor.id}`)) {
          return send(res, 429, { error: 'rate_limited' });
        }
      }
      const result = users.updateSelf(actor, body, {
        consumeProof: (proof, phone) => users.consumeOtpProof(proof, phone),
        currentToken: bearerToken,
      });
      if (result.error === 'contact_taken') return send(res, 409, { error: 'contact_taken' });
      if (result.error === 'otp_required') return send(res, 401, { error: 'otp_required' });
      if (result.error === 'invalid_credentials') {
        return send(res, 403, { error: 'invalid_credentials' });
      }
      if (result.error) return send(res, 400, { error: result.error });
      // Catat perubahan kredensial sensitif untuk log admin (#7.2).
      const changes = result.changes ?? {};
      if (changes.password) portal.logActivity('password', actor, 'Mengubah kata sandi');
      if (changes.whatsapp) portal.logActivity('whatsapp', actor, 'Mengubah nomor WhatsApp');
      if (changes.email) portal.logActivity('email', actor, 'Mengubah email');
      if (changes.resubmitted) {
        portal.notifyMembers(
          users.staffIds(),
          'moderation',
          `${result.user.name || 'Pendaftar'} memperbaiki data pendaftaran dan mengajukan ulang verifikasi.`,
        );
        broadcastEvent('portal');
      }
      const newDegrees = changes.newDegreeRequests ?? [];
      if (newDegrees.length > 0) {
        const moderatorIds = users.users
          .filter((u) => u.role === 'admin' || u.role === 'staff')
          .map((u) => u.id);
        portal.notifyMembers(
          moderatorIds,
          'moderation',
          `${actor.name} mengajukan gelar baru: ${newDegrees.join(', ')}.`,
        );
        broadcastEvent('portal');
      }
      broadcastEvent('users');
      return send(res, 200, { user: result.user });
    }

    async function verifyTwoStepDelete(verifier) {
      const hasJson = String(req.headers['content-type'] || '').includes('application/json');
      const body = hasJson ? await readJson(req) : {};
      const phone = normalizePhone(verifier.whatsapp);
      if (phone && !users.consumeOtpProof(body.otpProof, phone)) {
        if (!body.otpProof && !otpRequestFor(phone)) openOtpRequest(phone);
        return { errorStatus: 401, errorBody: { error: 'otp_required', otpPhone: phone } };
      }
      return { ok: true };
    }

    if (req.method === 'DELETE' && path === '/api/me') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      if (actor.role === 'admin') return send(res, 403, { error: 'forbidden' });
      const check = await verifyTwoStepDelete(actor);
      if (!check.ok) return send(res, check.errorStatus, check.errorBody);
      const result = users.deleteSelf(actor);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      portal.removeUserData(actor.id);
      broadcastEvent('all');
      return send(res, 200, { ok: true });
    }

    if (req.method === 'POST' && path === '/api/users/import') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 256 * 1024);
      const result = users.importMembers(actor, body.users);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error) return send(res, 400, { error: result.error });
      broadcastEvent('users');
      return send(res, 200, { added: result.added });
    }

    if (req.method === 'GET' && path.startsWith('/api/users/')) {
      const rest = path.slice('/api/users/'.length);
      const parts = rest.split('/');
      if (parts.length === 3 && parts[1] === 'documents') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const targetId = decodeURIComponent(parts[0] || '');
        const docId = decodeURIComponent(parts[2] || '');
        const result = users.getDocumentFor(actor, targetId, docId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        return send(res, 200, { document: result.document });
      }
    }

    if ((req.method === 'PATCH' || req.method === 'DELETE') && path.startsWith('/api/users/')) {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const targetId = decodeURIComponent(path.slice('/api/users/'.length));
      if (!targetId || targetId.includes('/')) {
        return send(res, 404, { error: 'not_found' });
      }
      if (req.method === 'DELETE') {
        if (actor.role !== 'admin' && actor.role !== 'staff') {
          return send(res, 403, { error: 'forbidden' });
        }
        const target = users.findById(targetId);
        if (!target) return send(res, 404, { error: 'not_found' });
        if (target.id === actor.id || target.role === 'admin') {
          return send(res, 403, { error: 'forbidden' });
        }
        const check = await verifyTwoStepDelete(actor);
        if (!check.ok) return send(res, check.errorStatus, check.errorBody);
        const result = users.deleteByAdmin(actor, targetId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        portal.removeUserData(targetId);
        broadcastEvent('all');
        return send(res, 200, { ok: true });
      }
      const body = await readJson(req, 4 * 1024 * 1024);
      const before = users.findById(targetId);
      const result = users.updateByAdminOrStaff(actor, targetId, body);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
      if (result.error === 'contact_taken') return send(res, 409, { error: 'contact_taken' });
      if (result.error) return send(res, 400, { error: result.error });
      // Pengajuan gelar yang selesai ditinjau: beri tahu anggotanya.
      const reviewed = (before?.pendingDegrees ?? []).filter(
        (d) => !(result.user.pendingDegrees ?? []).includes(d),
      );
      if (reviewed.length > 0) {
        for (const degree of reviewed) {
          const approved = (result.user.degrees ?? []).includes(degree);
          portal.notifyMembers(
            [targetId],
            'moderation',
            approved
              ? `Gelar ${degree} sudah diverifikasi dan tampil di profilmu.`
              : `Pengajuan gelar ${degree} ditolak. Hubungi admin PAMAS bila perlu bukti tambahan.`,
          );
        }
        broadcastEvent('portal');
      }
      broadcastEvent('users');
      return send(res, 200, { user: result.user });
    }

    if (req.method === 'GET' && path === '/api/portal') {
      return send(
        res,
        200,
        portal.snapshotFor(awaitingVerification ? null : actor, {
          allowPublicFeed: !awaitingVerification,
        }),
      );
    }

    if (req.method === 'POST' && path === '/api/jobs') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 1.5 * 1024 * 1024);
      const result = portal.addJob(actor, body);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      // Notifikasi lowongan baru ke seluruh anggota aktif. Anggota yang
      // jenjang & jurusannya sesuai syarat utama mendapat pesan "cocok".
      const jobLabel =
        `${result.job?.title ?? 'posisi baru'}` +
        (result.job?.company ? ` di ${result.job.company}` : '');
      const matched = [];
      const others = [];
      for (const uid of users.activeMemberIds()) {
        const m = jobMatchesUser(result.job, users.findById(uid));
        (m.match ? matched : others).push(uid);
      }
      portal.notifyMembers(
        matched,
        'announcement',
        `Lowongan cocok untukmu: ${jobLabel}. Sesuai jenjang & jurusanmu, cek sekarang!`,
        { jobId: result.job?.id },
      );
      portal.notifyMembers(others, 'announcement', `Lowongan baru: ${jobLabel}.`, {
        jobId: result.job?.id,
      });
      broadcastEvent('portal');
      return send(res, 201, { job: result.job });
    }

    if (req.method === 'POST' && path === '/api/companies') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 512 * 1024);
      const result = portal.addCompany(actor, body);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error) return send(res, 400, { error: result.error });
      broadcastEvent('portal');
      return send(res, 201, { company: result.company });
    }

    if (path.startsWith('/api/companies/')) {
      const companyId = decodeURIComponent(path.slice('/api/companies/'.length));
      if (!companyId || companyId.includes('/')) {
        return send(res, 404, { error: 'not_found' });
      }
      if (req.method === 'PATCH') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 512 * 1024);
        const result = portal.updateCompany(actor, companyId, body);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error) return send(res, 400, { error: result.error });
        broadcastEvent('portal');
        return send(res, 200, { company: result.company });
      }
      if (req.method === 'DELETE') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.deleteCompany(actor, companyId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 200, { ok: true });
      }
    }

    if (req.method === 'POST' && path === '/api/trainings') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 1.5 * 1024 * 1024);
      const result = portal.addTraining(actor, body);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error) return send(res, 400, { error: result.error });
      // Notifikasi prioritas ke seluruh anggota aktif: pelatihan baru.
      portal.notifyMembers(
        users.activeMemberIds(),
        'announcement',
        `Pelatihan baru: ${result.training?.title ?? 'kelas baru'}.`,
        { trainingId: result.training?.id },
      );
      broadcastEvent('portal');
      return send(res, 201, { training: result.training });
    }

    if (path.startsWith('/api/trainings/')) {
      const rest = path.slice('/api/trainings/'.length);
      const parts = rest.split('/');
      const trainingId = decodeURIComponent(parts[0] || '');
      if (!trainingId) return send(res, 404, { error: 'not_found' });

      if (parts.length === 1 && req.method === 'PATCH') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 1.5 * 1024 * 1024);
        const result = portal.updateTraining(actor, trainingId, body);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error) return send(res, 400, { error: result.error });
        broadcastEvent('portal');
        return send(res, 200, { training: result.training });
      }
      if (parts.length === 1 && req.method === 'DELETE') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.deleteTraining(actor, trainingId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 200, { ok: true });
      }
      // Anggota mendaftar / batal daftar pelatihan (#4).
      if (parts.length === 2 && parts[1] === 'register' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.registerTraining(actor, trainingId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 201, { registeredTrainingIds: result.registeredTrainingIds });
      }
      // Batal daftar pelatihan — wajib sertakan alasan (#7.3).
      if (parts.length === 2 && parts[1] === 'withdraw' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 8 * 1024);
        const result = portal.withdrawTraining(actor, trainingId, body.reason ?? '');
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error === 'reason_required') {
          return send(res, 400, { error: 'reason_required' });
        }
        broadcastEvent('portal');
        return send(res, 200, { registeredTrainingIds: result.registeredTrainingIds });
      }
      if (parts.length === 4 && parts[1] === 'modules' && parts[3] === 'complete' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const moduleId = decodeURIComponent(parts[2] || '');
        const body = await readJson(req, 16 * 1024);
        const result = portal.completeTrainingModule(
          actor,
          trainingId,
          moduleId,
          body.completed !== false,
        );
        if (result.error === 'unauthorized') return send(res, 401, { error: 'unauthorized' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error) return send(res, 400, { error: result.error });
        broadcastEvent('portal');
        return send(res, 200, result);
      }
      if (parts.length === 4 && parts[1] === 'modules' && parts[3] === 'submissions' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const moduleId = decodeURIComponent(parts[2] || '');
        const body = await readJson(req, 2560 * 1024);
        const result = portal.submitTrainingTask(actor, trainingId, moduleId, body);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error === 'file_too_large') return send(res, 413, { error: result.error });
        if (result.error) return send(res, 400, { error: result.error });
        broadcastEvent('portal');
        return send(res, 201, { submission: result.submission });
      }
      if (parts.length === 4 && parts[1] === 'submissions' && parts[3] === 'file' && req.method === 'GET') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const subId = decodeURIComponent(parts[2] || '');
        const result = portal.getSubmissionFile(actor, trainingId, subId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        return send(res, 200, { submission: result.submission });
      }
      if (parts.length === 4 && parts[1] === 'submissions' && parts[3] === 'grade' && req.method === 'PATCH') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const subId = decodeURIComponent(parts[2] || '');
        const body = await readJson(req, 32 * 1024);
        const result = portal.gradeTrainingSubmission(actor, trainingId, subId, body);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error) return send(res, 400, { error: result.error });
        broadcastEvent('portal');
        return send(res, 200, { submission: result.submission });
      }
    }

    if (req.method === 'GET' && path === '/api/jobs/stats') {
      const result = portal.jobStats(actor, {
        eligibleFor: (job) =>
          users
            .activeMemberIds()
            .filter((uid) => jobMatchesUser(job, users.findById(uid)).match).length,
      });
      if (result.error) return send(res, 403, { error: 'forbidden' });
      return send(res, 200, result);
    }

    if (path.startsWith('/api/jobs/')) {
      const rest = path.slice('/api/jobs/'.length);
      const parts = rest.split('/');
      const jobId = decodeURIComponent(parts[0] || '');
      if (parts.length === 1 && req.method === 'PATCH') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 1.5 * 1024 * 1024);
        const result = portal.updateJob(actor, jobId, body);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 200, { job: result.job });
      }
      if (parts.length === 1 && req.method === 'DELETE') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.deleteJob(actor, jobId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        broadcastEvent('portal');
        return send(res, 200, { ok: true });
      }
      if (parts.length === 2 && parts[1] === 'view' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.recordJobView(actor, jobId);
        // Staff/admin membuka lowongan tidak dihitung; tetap balas sukses.
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        return send(res, 200, { ok: true, counted: Boolean(result.counted) });
      }
      if (parts.length === 2 && parts[1] === 'save' && req.method === 'POST') {
        const result = portal.toggleSave(actor, jobId);
        if (result.error === 'unauthorized') return send(res, 401, { error: 'unauthorized' });
        broadcastEvent('portal');
        return send(res, 200, result);
      }
      if (parts.length === 2 && parts[1] === 'apply' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 3 * 1024 * 1024).catch(() => ({}));
        const result = portal.applyJob(actor, jobId, body?.coverLetter);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error === 'closed') return send(res, 409, { error: 'closed' });
        if (result.error === 'already_applied') return send(res, 409, { error: 'already_applied' });
        broadcastEvent('portal');
        return send(res, 201, result);
      }
      if (parts.length === 2 && parts[1] === 'application-status' && req.method === 'PATCH') {
        // Pelamar sendiri yang mengonfirmasi tahap lamarannya.
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 4 * 1024).catch(() => ({}));
        const result = portal.updateMyApplicationStatus(actor, jobId, body?.status);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error) return send(res, 409, { error: result.error });
        broadcastEvent('portal');
        return send(res, 200, { application: result.application });
      }
      if (parts.length === 2 && parts[1] === 'withdraw' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 8 * 1024).catch(() => ({}));
        const result = portal.withdrawApplication(actor, jobId, body?.reason);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error === 'reason_required') {
          return send(res, 400, { error: 'reason_required' });
        }
        if (result.error === 'withdrawal_window_closed') {
          return send(res, 409, { error: 'withdrawal_window_closed' });
        }
        // Pembatalan otomatis masuk ke panel admin (notifikasi + daftar).
        portal.notifyMembers(
          users.staffIds(),
          'moderation',
          `${actor.name || 'Anggota'} membatalkan lamaran` +
            (result.cancellation?.jobTitle
              ? ` "${result.cancellation.jobTitle}"`
              : '') + '.',
          {},
        );
        broadcastEvent('portal');
        return send(res, 200, { ok: true });
      }
      if (parts.length === 3 && parts[1] === 'applicants' && parts[2] === 'cover-letter' && req.method === 'GET') {
        if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
          return send(res, 403, { error: 'forbidden' });
        }
        const applicantId = decodeURIComponent(url.searchParams.get('userId') || '');
        const result = portal.applicantCoverLetter(actor, applicantId, jobId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        return send(res, 200, { coverLetter: result.coverLetter });
      }
    }

    if (req.method === 'POST' && path === '/api/posts') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 8 * 1024 * 1024);
      const result = portal.createPost(actor, body);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error === 'rate_limited') return send(res, 429, { error: 'rate_limited' });
      if (result.error) return send(res, 400, { error: result.error });
      broadcastEvent('portal');
      return send(res, 201, { post: result.post });
    }

    if (path.startsWith('/api/posts/')) {
      const rest = path.slice('/api/posts/'.length);
      const parts = rest.split('/');
      const postId = decodeURIComponent(parts[0] || '');
      if (parts.length === 1 && req.method === 'DELETE') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.deletePost(actor, postId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 200, { ok: true });
      }
      if (parts.length === 2 && parts[1] === 'like' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.toggleLike(actor, postId);
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 200, { post: result.post });
      }
      if (parts.length === 2 && parts[1] === 'comments' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req);
        const result = portal.addComment(actor, postId, body.text);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error === 'rate_limited') return send(res, 429, { error: 'rate_limited' });
        if (result.error) return send(res, 400, { error: result.error });
        broadcastEvent('portal');
        return send(res, 201, { post: result.post });
      }
      if (parts.length === 3 && parts[1] === 'comments' && req.method === 'DELETE') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const commentId = decodeURIComponent(parts[2] || '');
        const result = portal.deleteComment(actor, postId, commentId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        broadcastEvent('portal');
        return send(res, 200, { post: result.post });
      }
      if (parts.length === 2 && parts[1] === 'report' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req);
        const result = portal.reportPost(actor, postId, body);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'already_reported') return send(res, 409, { error: 'already_reported' });
        broadcastEvent('portal');
        return send(res, 201, { report: result.report });
      }
      if (parts.length === 2 && parts[1] === 'dismiss-reports' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.dismissReports(actor, postId);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        broadcastEvent('portal');
        return send(res, 200, { ok: true });
      }
    }

    // -------------------------------------------------- Customer Service chat
    if (req.method === 'POST' && path === '/api/chats') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      const body = await readJson(req, 64 * 1024);
      const result = portal.sendUserMessage(actor, body?.text, actor.name);
      if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
      if (result.error === 'empty') return send(res, 400, { error: 'empty' });
      if (result.error === 'rate_limited') return send(res, 429, { error: 'rate_limited' });
      // Beri tahu staff ada pesan CS baru.
      portal.notifyMembers(
        users.staffIds(),
        'chat',
        `Pesan Customer Service baru dari ${actor.name || 'anggota'}.`,
        // chatUserId = anggota pengirim, agar notifikasi staff bisa diklik
        // langsung ke percakapan anggota tsb (tanpa menimpa userId penerima).
        { chatUserId: actor.id },
      );
      broadcastEvent('portal');
      return send(res, 201, { chat: result.chat });
    }

    if (path.startsWith('/api/chats/')) {
      const rest = path.slice('/api/chats/'.length);
      const parts = rest.split('/');
      const seg0 = decodeURIComponent(parts[0] || '');

      // Anggota / staff menandai pesan sudah dibaca.
      if (parts.length === 1 && seg0 === 'read' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        portal.markChatRead(actor, actor.id);
        return send(res, 200, { ok: true });
      }

      // Staff mengirim pesan ke anggota (butuh thread sudah open).
      if (parts.length === 2 && parts[1] === 'send' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 64 * 1024);
        const result = portal.sendStaffMessage(actor, seg0, body?.text);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'empty') return send(res, 400, { error: 'empty' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        if (result.error === 'awaiting_consent') {
          return send(res, 409, { error: 'awaiting_consent' });
        }
        portal.notifyMembers(
          [seg0],
          'chat',
          'Balasan baru dari Customer Service PAMAS.',
          { chatUserId: seg0 },
        );
        broadcastEvent('portal');
        return send(res, 201, { chat: result.chat });
      }

      // Staff/admin menerima (ACC) atau menolak permintaan chat dari anggota.
      if (parts.length === 2 && parts[1] === 'respond' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const body = await readJson(req, 4 * 1024);
        const result = portal.respondChatRequest(actor, seg0, body?.accept === true);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
        portal.notifyMembers(
          [seg0],
          'chat',
          result.accepted
            ? 'Customer Service PAMAS menerima percakapan Anda. Silakan lanjut chat.'
            : 'Customer Service PAMAS belum dapat melayani percakapan Anda saat ini.',
          { chatUserId: seg0 },
        );
        broadcastEvent('portal');
        return send(res, 200, { chat: result.chat });
      }

      // Edit (PATCH) / hapus (DELETE) satu pesan chat. Pemilik pesan atau
      // staff/admin. Versi lama / isi terhapus dicatat ke log aktivitas.
      if (parts.length === 3 && parts[1] === 'messages') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const messageId = decodeURIComponent(parts[2] || '');
        if (req.method === 'PATCH') {
          const body = await readJson(req, 64 * 1024);
          const result = portal.editMessage(actor, seg0, messageId, body?.text);
          if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
          if (result.error === 'empty') return send(res, 400, { error: 'empty' });
          if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
          broadcastEvent('portal');
          return send(res, 200, { chat: result.chat });
        }
        if (req.method === 'DELETE') {
          const result = portal.deleteMessage(actor, seg0, messageId);
          if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
          if (result.error === 'not_found') return send(res, 404, { error: 'not_found' });
          broadcastEvent('portal');
          return send(res, 200, { chat: result.chat });
        }
      }

      // Staff menandai thread anggota sudah dibaca.
      if (parts.length === 2 && parts[1] === 'read' && req.method === 'POST') {
        if (!actor) return send(res, 401, { error: 'unauthorized' });
        const result = portal.markChatRead(actor, seg0);
        if (result.error === 'forbidden') return send(res, 403, { error: 'forbidden' });
        return send(res, 200, { ok: true });
      }
    }

    if (req.method === 'GET' && path === '/api/applications') {
      if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
        return send(res, 403, { error: 'forbidden' });
      }
      const applications = portal.allApplications().map((a) => {
        const u = users.findById(a.userId);
        return {
          ...a,
          applicantName: u ? u.name : 'Anggota',
          applicantUniversity: u ? u.university || '' : '',
          applicantWhatsapp: u ? u.whatsapp || '' : '',
        };
      });
      return send(res, 200, { applications });
    }

    if (req.method === 'POST' && path === '/api/applications/status') {
      if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
        return send(res, 403, { error: 'forbidden' });
      }
      // Tahap lamaran kini dikonfirmasi pelamar sendiri; staff/admin cukup
      // mengirim berkas ke perusahaan.
      return send(res, 409, { error: 'member_managed' });
    }

    if (req.method === 'POST' && path === '/api/ai/chat') {
      if (!verifyLimiter.allow(clientIp(req))) {
        return send(res, 429, { error: 'rate_limited' });
      }
      const body = await readJson(req);
      const message = String(body.message || '').trim().slice(0, 800);
      if (!message) return send(res, 400, { error: 'invalid_fields' });

      const geminiKey = String(env.GEMINI_API_KEY || '').trim();
      const openaiKey = String(env.OPENAI_API_KEY || '').trim();
      if (!geminiKey && !openaiKey) {
        return send(res, 200, { configured: false, reply: null });
      }

      const jobSummary = portal.jobs
        .slice(0, 8)
        .map((j) => `${j.title} di ${j.company} (${j.workType}, ${j.location})`)
        .join('; ');
      const trainingSummary = portal.trainings
        .slice(0, 6)
        .map((t) => `${t.title} (${t.badgeLabel})`)
        .join('; ');
      const sysPrompt =
        'Kamu adalah Asisten AI PAMAS Connect (Persatuan Alumni dan Mahasiswa Aspirasi). ' +
        'Jawab singkat, ramah, jelas dalam Bahasa Indonesia. Jika butuh verifikasi akun atau bantuan staf langsung, arahkan ke Chat Admin. ' +
        (jobSummary ? `Lowongan aktif: ${jobSummary}. ` : '') +
        (trainingSummary ? `Kelas pelatihan aktif: ${trainingSummary}.` : '');

      try {
        if (geminiKey) {
          const r = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${encodeURIComponent(geminiKey)}`,
            {
              method: 'POST',
              headers: { 'content-type': 'application/json' },
              body: JSON.stringify({
                systemInstruction: { parts: [{ text: sysPrompt }] },
                contents: [{ role: 'user', parts: [{ text: message }] }],
              }),
            },
          );
          if (r.ok) {
            const out = await r.json();
            const reply = out?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || null;
            if (reply) return send(res, 200, { configured: true, reply });
          }
        } else if (openaiKey) {
          const r = await fetch('https://api.openai.com/v1/chat/completions', {
            method: 'POST',
            headers: {
              'content-type': 'application/json',
              authorization: `Bearer ${openaiKey}`,
            },
            body: JSON.stringify({
              model: env.OPENAI_MODEL || 'gpt-4o-mini',
              messages: [
                { role: 'system', content: sysPrompt },
                { role: 'user', content: message },
              ],
            }),
          });
          if (r.ok) {
            const out = await r.json();
            const reply = out?.choices?.[0]?.message?.content?.trim() || null;
            if (reply) return send(res, 200, { configured: true, reply });
          }
        }
      } catch {
        // Jatuh kembali ke penjawab lokal klien bila panggilan eksternal gagal.
      }
      return send(res, 200, { configured: true, reply: null });
    }

    if (req.method === 'POST' && path === '/api/notifications/read') {
      if (!actor) return send(res, 401, { error: 'unauthorized' });
      portal.markNotificationsRead(actor);
      broadcastEvent('portal');
      return send(res, 200, { ok: true });
    }

    if (path.startsWith('/api')) return send(res, 404, { error: 'not_found' });
    if (config.webRoot && (req.method === 'GET' || req.method === 'HEAD')) {
      return serveStatic(config.webRoot, path, req, res);
    }
    return send(res, 404, { error: 'not_found' });
  }

  const server = createServer((req, res) => {
    route(req, res).catch((error) => {
      if (error instanceof HttpError) return send(res, error.status, { error: error.code });
      console.error('[otp] error tak terduga:', error);
      return send(res, 500, { error: 'internal_error' });
    });
  });
  server.on('close', () => {
    clearInterval(heartbeat);
    for (const client of sseClients) {
      try {
        client.end();
      } catch {}
    }
    sseClients.clear();
  });
  return server;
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
const brotliAsync = promisify(brotliCallback);
const gzipAsync = promisify(gzipCallback);

// Tipe yang layak dikompres br/gzip (teks & wasm). PNG/JPG/woff2 sudah terkompres.
const COMPRESSIBLE_EXT = new Set([
  '.js', '.mjs', '.css', '.html', '.json', '.svg', '.wasm', '.ttf', '.otf',
  '.map', '.txt', '.frag',
]);

// Cache aset statis di memori per file+mtime+size (br, gzip, dan raw) agar tidak
// membaca disk atau mengompres ulang tiap request; dibersihkan bila > 64 MB.
const staticCache = new Map();
let staticCacheBytes = 0;

function trackStaticCache(key, entry, bytes) {
  if (staticCacheBytes + bytes > 64 * 1024 * 1024 || staticCache.size > 200) {
    staticCache.clear();
    staticCacheBytes = 0;
  }
  staticCache.set(key, entry);
  staticCacheBytes += bytes;
}

async function getStaticEntry(file, st) {
  let entry = staticCache.get(file);
  if (!entry || entry.mtimeMs !== st.mtimeMs || entry.size !== st.size) {
    const raw = await readFile(file);
    entry = { mtimeMs: st.mtimeMs, size: st.size, raw };
    trackStaticCache(file, entry, raw.length);
  }
  return entry;
}

async function getCompressedBody(file, st, encoding) {
  const entry = await getStaticEntry(file, st);
  if (encoding === 'br') {
    if (!entry.br) {
      entry.br = await brotliAsync(entry.raw, {
        params: { [zlibConstants.BROTLI_PARAM_QUALITY]: 5 },
      });
      staticCacheBytes += entry.br.length;
    }
    return entry.br;
  }
  if (encoding === 'gzip') {
    if (!entry.gzip) {
      entry.gzip = await gzipAsync(entry.raw, { level: 6 });
      staticCacheBytes += entry.gzip.length;
    }
    return entry.gzip;
  }
  return entry.raw;
}

const STATIC_CSP =
  "default-src 'self'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval' https://www.gstatic.com; style-src 'self' 'unsafe-inline'; font-src 'self' https://fonts.gstatic.com data:; img-src 'self' data: blob:; media-src 'self' data: blob:; connect-src 'self' blob: data: https://www.gstatic.com https://fonts.gstatic.com; worker-src 'self' blob:; frame-ancestors 'none'; base-uri 'self'; object-src 'none'";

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
  let st;
  try {
    st = await stat(file);
    if (st.isDirectory()) st = null;
  } catch {
    st = null;
  }
  if (!st) {
    if (extname(decoded)) {
      res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
      return res.end('Not found');
    }
    file = join(webRoot, 'index.html');
    try {
      st = await stat(file);
    } catch {
      res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
      return res.end('Not found');
    }
  }
  const ext = extname(file).toLowerCase();
  const relPath = file.slice(webRoot.length);
  // Hanya aset ber-versi SDK (canvaskit) & ikon aplikasi yang aman di-cache
  // lama. Sisanya (index.html, main.dart.js, flutter_bootstrap.js, dan aset
  // Flutter di folder assets/) memakai nama file tetap tiap build, jadi harus
  // selalu divalidasi ulang (no-cache) supaya update langsung terlihat tanpa
  // perlu hard-refresh.
  const longCache = /[\\/](canvaskit|icons)[\\/]/.test(relPath);
  const cacheControl = longCache
      ? 'public, max-age=86400'
      : 'no-cache, must-revalidate';
  const etag = `W/"${st.size.toString(36)}-${Math.trunc(st.mtimeMs).toString(36)}"`;
  const baseHeaders = {
    'content-type': CONTENT_TYPES[ext] ?? 'application/octet-stream',
    'cache-control': cacheControl,
    etag,
    'x-content-type-options': 'nosniff',
    'x-frame-options': 'DENY',
    'referrer-policy': 'same-origin',
    'content-security-policy': STATIC_CSP,
  };
  const ifNoneMatch = String(req.headers['if-none-match'] || '');
  if (ifNoneMatch === etag) {
    res.writeHead(304, baseHeaders);
    return res.end();
  }
  const acceptEnc = String(req.headers['accept-encoding'] || '');
  let encoding = null;
  if (COMPRESSIBLE_EXT.has(ext) && st.size > 1024) {
    if (/\bbr\b/.test(acceptEnc)) encoding = 'br';
    else if (/\bgzip\b/.test(acceptEnc)) encoding = 'gzip';
  }
  if (req.method === 'HEAD') {
    res.writeHead(200, {
      ...baseHeaders,
      ...(encoding ? { 'content-encoding': encoding, vary: 'Accept-Encoding' } : {}),
    });
    return res.end();
  }
  const payload = await getCompressedBody(file, st, encoding);
  res.writeHead(200, {
    ...baseHeaders,
    ...(encoding ? { 'content-encoding': encoding, vary: 'Accept-Encoding' } : {}),
  });
  return res.end(payload);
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
  // Paket hosting: web/ di sebelah index.mjs; mode dev lokal: ../build/web.
  if (!process.env.WEB_ROOT) {
    const hostingWeb = join(here, 'web');
    const localBuildWeb = join(here, '..', 'build', 'web');
    if (existsSync(join(hostingWeb, 'index.html'))) {
      process.env.WEB_ROOT = hostingWeb;
    } else if (existsSync(join(localBuildWeb, 'index.html'))) {
      process.env.WEB_ROOT = localBuildWeb;
    }
  }
  if (!process.env.DATA_FILE) {
    process.env.DATA_FILE = join(here, 'data', 'pamas-users.json');
  }
  if (!process.env.PORTAL_FILE) {
    process.env.PORTAL_FILE = join(here, 'data', 'pamas-portal.json');
  }
  const { config, problems, legacy } = loadConfig();
  if (legacy.length > 0) {
    console.warn(
      `[otp] ${legacy.join(' & ')} di .env sudah tidak dipakai. Kata kunci bot ` +
        `sekarang satu untuk semua: OTP_KEYWORDS (bawaan PAMAS).`,
    );
  }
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
  return createApp(config).listen(config.port, config.host, () => {
    console.log(
      `[otp] PAMAS OTP server di http://${config.host}:${config.port} ` +
        `(kata kunci: ${config.keywords.join('/')}, bot ${maskPhone(config.botNumber)})` +
        (config.webRoot ? ` + aplikasi web dari ${config.webRoot}` : ''),
    );
    if (env.PAMAS_TUNNEL_MANAGED !== '1') {
      startConfiguredTunnel(here, { port: config.port, env }).catch((error) =>
        console.error('[tunnel]', error.message),
      );
    }
  });
}

// Dijalankan langsung: node index.mjs (bukan diimpor oleh run.js / test).
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) start();
