// Jalankan: node --test server/
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { test } from 'node:test';
import { createApp } from './index.mjs';
import { OtpStore, botReply, normalizePhone } from './otp_core.mjs';

const SECRET = 'x'.repeat(40);
const CONFIG = {
  port: 0,
  host: '127.0.0.1',
  allowedOrigins: ['https://pamas.example'],
  botNumber: '6281200000009',
  webhookSecret: SECRET,
  keywords: ['PAMAS'],
  ttlMinutes: 5,
  trustProxy: false,
};

function fakeClock(start = 1_000_000) {
  let t = start;
  return { now: () => t, advance: (ms) => (t += ms) };
}

test('normalizePhone menyamakan format', () => {
  assert.equal(normalizePhone('0812-3456-7890'), '6281234567890');
  assert.equal(normalizePhone('+62 812 3456 7890'), '6281234567890');
  assert.equal(normalizePhone('6281234567890@s.whatsapp.net'), '6281234567890');
  assert.equal(normalizePhone('6281234567890:12@s.whatsapp.net'), '6281234567890');
  assert.equal(normalizePhone('20590000000074@lid'), null);
  assert.equal(normalizePhone('123'), null);
});

test('kode sekali pakai, salah dihitung, kedaluwarsa', () => {
  const clock = fakeClock();
  const store = new OtpStore({ secret: SECRET, now: clock.now, random: () => 4242 });
  const issued = store.issue('081234567890');
  assert.equal(issued.ok, true);
  assert.equal(issued.code, '004242');

  assert.equal(store.verify('081234567890', '000000'), 'invalid');
  assert.equal(store.verify('6281234567890', '004242'), 'success');
  assert.equal(store.verify('6281234567890', '004242'), 'expired'); // sudah dipakai

  clock.advance(31_000);
  store.issue('081234567890');
  clock.advance(5 * 60 * 1000 + 1);
  assert.equal(store.verify('081234567890', '004242'), 'expired');
});

test('maksimal 5 percobaan salah', () => {
  const store = new OtpStore({ secret: SECRET, random: () => 111111 });
  store.issue('081234567890');
  for (let i = 0; i < 5; i++) assert.equal(store.verify('081234567890', '999999'), 'invalid');
  assert.equal(store.verify('081234567890', '111111'), 'too_many_attempts');
});

test('cooldown & batas permintaan kode', () => {
  const clock = fakeClock();
  const store = new OtpStore({ secret: SECRET, now: clock.now });
  assert.equal(store.issue('081234567890').ok, true);
  assert.equal(store.issue('081234567890').reason, 'cooldown');
  for (let i = 0; i < 4; i++) {
    clock.advance(31_000);
    assert.equal(store.issue('081234567890').ok, true);
  }
  clock.advance(31_000);
  assert.equal(store.issue('081234567890').reason, 'rate_limited');
});

test('balasan bot: satu kata kunci PAMAS untuk daftar, masuk, dan kirim ulang', () => {
  const clock = fakeClock();
  const store = new OtpStore({ secret: SECRET, now: clock.now, random: () => 123456 });
  const opts = { keywords: ['PAMAS'], ttlMinutes: 5 };
  const say = (text) => botReply(store, { from: '081234567890', text }, opts);
  assert.match(say('halo'), /Kirim \*PAMAS\* untuk mendapatkan kode/);
  assert.match(say('DAFTAR'), /Kirim \*PAMAS\*/); // kata lama tidak dipakai lagi
  assert.match(say('.pamas'), /^Kode verifikasi PAMAS kamu: \*123456\*/);
  assert.match(say('Pamas'), /Tunggu \d+ detik/); // cooldown 30 detik
  clock.advance(31_000);
  assert.match(say('pamas'), /^Kode verifikasi PAMAS kamu:/); // kirim ulang
});

async function withServer(fn) {
  const store = new OtpStore({ secret: SECRET, random: () => 654321 });
  const server = createApp(CONFIG, { store });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(base);
  } finally {
    server.close();
  }
}

test('HTTP: alur bot → verifikasi aplikasi', async () => {
  await withServer(async (base) => {
    const json = { 'content-type': 'application/json' };

    // Tanpa secret → ditolak.
    let res = await fetch(`${base}/api/whatsapp/incoming`, {
      method: 'POST',
      headers: json,
      body: JSON.stringify({ from: '6281234567890', text: 'PAMAS' }),
    });
    assert.equal(res.status, 401);

    const fromBot = () =>
      fetch(`${base}/api/whatsapp/incoming`, {
        method: 'POST',
        headers: { ...json, 'x-bot-webhook-secret': SECRET },
        body: JSON.stringify({ from: '6281234567890', text: 'PAMAS' }),
      });

    // Belum ada permintaan dari aplikasi → bot tidak memberi kode.
    res = await fromBot();
    assert.equal(res.status, 200);
    let { reply } = await res.json();
    assert.match(reply, /Belum ada permintaan kode/);
    assert.doesNotMatch(reply, /\d{6}/);

    res = await fetch(`${base}/api/otp/request`, {
      method: 'POST',
      headers: json,
      body: JSON.stringify({ phone: '081234567890', purpose: 'contact' }),
    });
    assert.equal(res.status, 200);
    res = await fromBot();
    ({ reply } = await res.json());
    assert.match(reply, /654321/);
    // Satu permintaan = satu kode.
    ({ reply } = await (await fromBot()).json());
    assert.match(reply, /sudah dikirim/);

    res = await fetch(`${base}/api/otp/verify`, {
      method: 'POST',
      headers: { ...json, origin: 'https://pamas.example' },
      body: JSON.stringify({ phone: '081234567890', code: '000000' }),
    });
    assert.equal(res.status, 400);
    assert.equal(res.headers.get('access-control-allow-origin'), 'https://pamas.example');
    assert.equal((await res.json()).error, 'invalid');

    res = await fetch(`${base}/api/otp/verify`, {
      method: 'POST',
      headers: json,
      body: JSON.stringify({ phone: '081234567890', code: '654321' }),
    });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { verified: true });

    res = await fetch(`${base}/api/otp/config`, { headers: { origin: 'https://evil.example' } });
    assert.equal(res.headers.get('access-control-allow-origin'), null);
    assert.deepEqual(await res.json(), {
      whatsappBotNumber: '6281200000009',
      keyword: 'PAMAS',
      loginKeyword: 'PAMAS',
      registerKeyword: 'PAMAS',
      ttlMinutes: 5,
    });
  });
});

test('loadDotEnv membaca .env tanpa menimpa env yang ada', async () => {
  const { mkdtempSync, writeFileSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { loadDotEnv } = await import('./index.mjs');
  const dir = mkdtempSync(join(tmpdir(), 'pamas-env-'));
  const file = join(dir, '.env');
  writeFileSync(file, '# komentar\nA=1\nB="dua kata"\nC=dari-file\n');
  const env = { C: 'sudah-ada' };
  assert.equal(loadDotEnv(file, env), true);
  assert.deepEqual(env, { A: '1', B: 'dua kata', C: 'sudah-ada' });
  assert.equal(loadDotEnv(join(dir, 'tidak-ada'), env), false);
});

test('mode hosting: web/ + /api di satu port, SPA fallback, tanpa traversal', async () => {
  const { mkdtempSync, mkdirSync, writeFileSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const web = mkdtempSync(join(tmpdir(), 'pamas-web-'));
  writeFileSync(join(web, 'index.html'), '<title>PAMAS</title>');
  writeFileSync(join(web, 'main.dart.js'), 'console.log(1);'.repeat(120));
  mkdirSync(join(web, 'assets'));
  writeFileSync(join(web, 'assets', 'a.json'), '{}');
  mkdirSync(join(web, 'canvaskit'));
  writeFileSync(join(web, 'canvaskit', 'ck.wasm'), 'x'.repeat(50));

  const server = createApp({ ...CONFIG, webRoot: web });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    let res = await fetch(`${base}/`);
    assert.equal(res.status, 200);
    assert.match(res.headers.get('content-type'), /text\/html/);
    assert.match(await res.text(), /PAMAS/);

    res = await fetch(`${base}/main.dart.js`, { headers: { 'accept-encoding': 'br, gzip' } });
    assert.equal(res.status, 200);
    assert.match(res.headers.get('content-type'), /javascript/);
    assert.equal(res.headers.get('content-encoding'), 'br');
    const etag = res.headers.get('etag');
    assert.ok(etag);
    const cachedRes = await fetch(`${base}/main.dart.js`, { headers: { 'if-none-match': etag } });
    assert.equal(cachedRes.status, 304);

    // Aset app (nama tetap tiap build) harus divalidasi ulang, bukan di-cache lama.
    res = await fetch(`${base}/assets/a.json`);
    assert.match(res.headers.get('cache-control'), /no-cache/);

    // Aset ber-versi SDK (canvaskit) tetap boleh di-cache lama.
    res = await fetch(`${base}/canvaskit/ck.wasm`);
    assert.match(res.headers.get('cache-control'), /max-age/);

    // Rute aplikasi (tanpa ekstensi) → index.html.
    res = await fetch(`${base}/profil/saya`);
    assert.match(await res.text(), /PAMAS/);

    // File tidak ada / traversal / API tak dikenal.
    assert.equal((await fetch(`${base}/tidak-ada.js`)).status, 404);
    assert.notEqual((await fetch(`${base}/..%2f..%2fetc%2fpasswd`)).status, 200);
    assert.equal((await fetch(`${base}/api/tidak-ada`)).status, 404);
    assert.equal((await fetch(`${base}/api/health`)).status, 200);
  } finally {
    server.close();
  }
});

test('SERVER_PORT dari panel dipakai & host 0.0.0.0', async () => {
  const { loadConfig } = await import('./index.mjs');
  const { config } = loadConfig({
    PORT: '8001', // dari .env — tetap kalah dari port panel
    SERVER_PORT: '25565',
    WHATSAPP_BOT_NUMBER: '6281200000009',
    WHATSAPP_BOT_WEBHOOK_SECRET: 'y'.repeat(32),
  });
  assert.equal(config.port, 25565);
  assert.equal(config.host, '0.0.0.0');
});

test('konfigurasi: kata kunci default, alias, dan secret contoh ditolak', async () => {
  const { loadConfig } = await import('./index.mjs');
  const base = { WHATSAPP_BOT_NUMBER: '6281200000009' };
  let { config, problems } = loadConfig({ ...base, WHATSAPP_BOT_WEBHOOK_SECRET: 'z'.repeat(40) });
  assert.deepEqual(problems, []);
  assert.deepEqual(config.keywords, ['PAMAS']);

  let legacy;
  ({ config, legacy } = loadConfig({
    ...base,
    WHATSAPP_BOT_WEBHOOK_SECRET: 'z'.repeat(40),
    OTP_KEYWORDS: 'pamas, otp',
    OTP_LOGIN_KEYWORDS: 'LOGIN,MASUK',
    OTP_RESET_KEYWORDS: 'RESET',
  }));
  assert.deepEqual(config.keywords, ['PAMAS', 'OTP']);
  assert.deepEqual(legacy, ['OTP_LOGIN_KEYWORDS', 'OTP_RESET_KEYWORDS']);

  ({ problems } = loadConfig({
    ...base,
    WHATSAPP_BOT_WEBHOOK_SECRET: 'replace-with-random-secret-at-least-32-characters',
  }));
  assert.match(problems.join(), /masih contoh/);

  ({ problems } = loadConfig({
    ...base,
    WHATSAPP_BOT_WEBHOOK_SECRET: 'z'.repeat(40),
    OTP_KEYWORDS: 'PA MAS',
  }));
  assert.match(problems.join(), /OTP_KEYWORDS/);
});

/** Satu pintu masuk: sandi → kode dari bot WA → verifikasi → login + bukti OTP. */
async function loginTwoStep(url, contact, password, code) {
  const post = (path, body, headers = {}) =>
    fetch(`${url}${path}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', ...headers },
      body: JSON.stringify(body),
    });
  let res = await post('/api/auth/login', { contact, password });
  assert.equal(res.status, 401);
  const { error, otpPhone } = await res.json();
  assert.equal(error, 'otp_required');
  await post('/api/whatsapp/incoming', { from: otpPhone, text: 'PAMAS' }, {
    'x-bot-webhook-secret': SECRET,
  });
  res = await post('/api/otp/verify', { phone: otpPhone, code });
  assert.equal(res.status, 200);
  const otpProof = res.headers.get('x-otp-proof');
  assert.ok(otpProof);
  return post('/api/auth/login', { contact, password, otpProof });
}

test('user & role: login satu pintu (sandi + OTP WA), register, admin ubah role & tersimpan', async () => {
  const { mkdtempSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');

  const dir = mkdtempSync(join(tmpdir(), 'pamas-users-'));
  const dataFile = join(dir, 'users.json');

  // Default produksi mulai bersih tanpa data dummy.
  const emptyUsers = new UserStore();
  const emptyPortal = new PortalDataStore();
  assert.equal(emptyUsers.users.length, 0);
  assert.equal(emptyPortal.jobs.length, 0);
  assert.equal(emptyPortal.posts.length, 0);

  // 1. Verifikasi OTP WA untuk Admin lalu login & ubah role Andi -> staff.
  await withServer(async (base) => {
    const store = new OtpStore({ secret: SECRET, random: () => 246810 });
    const userStore = new UserStore({ dataFile, initialUsers: DEMO_USERS });
    const portalStore = new PortalDataStore({ seedDemo: true });
    const s = createApp(CONFIG, { store, userStore, portalStore });
    s.listen(0, '127.0.0.1');
    await once(s, 'listening');
    const url = `http://127.0.0.1:${s.address().port}`;
    try {
      // Tanpa login: direktori anggota terkunci (anti-scrape).
      let res = await fetch(`${url}/api/users`);
      assert.equal(res.status, 401);

      const login = (body) =>
        fetch(`${url}/api/auth/login`, {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify(body),
        });

      // Tanpa kata sandi tidak bisa masuk (dulu cukup email / bukti OTP saja).
      res = await login({ channel: 'email', contact: 'admin.pamas@gmail.com' });
      assert.equal(res.status, 401);
      res = await login({ channel: 'whatsapp', contact: '6281200000001', otpProof: 'x' });
      assert.equal(res.status, 401);

      // Sandi benar tapi bukti OTP palsu → tetap diminta OTP.
      res = await login({ contact: 'admin.pamas@gmail.com', password: 'pamas123', otpProof: 'salah' });
      assert.equal(res.status, 401);
      assert.deepEqual(await res.json(), { error: 'otp_required', otpPhone: '6281200000001' });

      // Bukti OTP milik nomor lain (Andi) tidak bisa dipakai untuk akun admin.
      await fetch(`${url}/api/otp/request`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '6281234567890', purpose: 'contact' }),
      });
      await fetch(`${url}/api/whatsapp/incoming`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
        body: JSON.stringify({ from: '6281234567890', text: 'PAMAS' }),
      });
      res = await fetch(`${url}/api/otp/verify`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '6281234567890', code: '246810' }),
      });
      const andiProof = res.headers.get('x-otp-proof');
      assert.ok(andiProof);
      res = await login({ contact: 'admin.pamas@gmail.com', password: 'pamas123', otpProof: andiProof });
      assert.equal(res.status, 401);

      // Satu pintu: sandi benar + OTP ke nomor WhatsApp admin.
      res = await loginTwoStep(url, 'admin.pamas@gmail.com', 'pamas123', '246810');
      assert.equal(res.status, 200);
      const { token: adminToken, user: adminUser } = await res.json();
      assert.equal(adminUser.role, 'admin');
      assert.equal(adminUser.passwordHash, undefined);

      // Daftar /api/users untuk admin/staff tidak menampilkan akun admin.
      res = await fetch(`${url}/api/users`, {
        headers: { authorization: `Bearer ${adminToken}` },
      });
      assert.equal(res.status, 200);
      assert.equal((await res.json()).users.some((u) => u.role === 'admin'), false);

      // Admin menjadikan Andi sebagai staff.
      res = await fetch(`${url}/api/users/u-andi`, {
        method: 'PATCH',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${adminToken}`,
        },
        body: JSON.stringify({ role: 'staff' }),
      });
      assert.equal(res.status, 200);
      assert.equal((await res.json()).user.role, 'staff');

      // Anggota biasa tidak boleh ubah role sendiri via /api/me.
      res = await loginTwoStep(url, 'sari.lubis@gmail.com', 'pamas123', '246810');
      assert.equal(res.status, 200);
      const { token: sariToken } = await res.json();
      res = await fetch(`${url}/api/me`, {
        method: 'PATCH',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${sariToken}`,
        },
        body: JSON.stringify({ role: 'admin', city: 'Binjai', skills: 'Excel, Canva' }),
      });
      assert.equal(res.status, 200);
      const updatedSari = (await res.json()).user;
      assert.equal(updatedSari.role, 'anggota');
      // Data diri anggota terkunci; data karier (CV) tetap bisa diubah.
      assert.equal(updatedSari.city, 'Medan');
      assert.equal(updatedSari.skills, 'Excel, Canva');

      // Admin posting lowongan baru → muncul di /api/portal.
      res = await fetch(`${url}/api/jobs`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${adminToken}`,
        },
        body: JSON.stringify({
          companyId: 'pt-bank-sumut',
          title: 'Frontend Flutter Engineer',
          company: 'PT Bank Sumut',
          location: 'Medan, Sumatera Utara',
          workType: 'Full-time',
          workMode: 'Hybrid',
          badgeType: 'officialPartner',
          badgeLabel: 'Mitra Resmi Aspirasi',
          logoText: '»',
          logoSubtext: 'banksumut',
          logoColor: 0xFF1D4ED8,
          description: 'Membangun aplikasi mobile perbankan.',
          requirements: ['Flutter'],
          benefits: ['BPJS'],
        }),
      });
      assert.equal(res.status, 201);
      res = await fetch(`${url}/api/portal`, { headers: { authorization: `Bearer ${sariToken}` } });
      assert.equal((await res.json()).jobs.some((j) => j.title === 'Frontend Flutter Engineer'), true);
      // Pengunjung tanpa login menerima kabar publik Beranda, bukan lowongan/PT/pelatihan.
      res = await fetch(`${url}/api/portal`);
      const anon = await res.json();
      assert.deepEqual(anon.jobs, []);
      assert.ok(Array.isArray(anon.posts) && anon.posts.length >= 1);
      assert.deepEqual(anon.companies, []);
      assert.deepEqual(anon.trainings, []);
      assert.ok(anon.stats.jobs >= 1);
    } finally {
      s.close();
    }
  });

  // 2. Simulasi server restart: muat ulang dari file JSON, role Andi tetap 'staff'.
  const reloaded = new UserStore({ dataFile, initialUsers: DEMO_USERS });
  assert.equal(reloaded.findById('u-andi').role, 'staff');
  assert.equal(reloaded.findById('u-sari').city, 'Medan');
  assert.equal(reloaded.findById('u-sari').skills, 'Excel, Canva');

  // 3. Login pakai email / nomor WA + password & daftar anggota baru dengan password.
  await withServer(async () => {
    const store = new OtpStore({ secret: SECRET, random: () => 246810 });
    const s = createApp(CONFIG, { store, userStore: reloaded });
    s.listen(0, '127.0.0.1');
    await once(s, 'listening');
    const url = `http://127.0.0.1:${s.address().port}`;
    try {
      // Salah sandi ditolak.
      let res = await fetch(`${url}/api/auth/login`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ mode: 'password', contact: 'admin.pamas@gmail.com', password: 'salah' }),
      });
      assert.equal(res.status, 401);

      // Benar pakai nomor WA / email.
      res = await loginTwoStep(url, '081200000001', 'pamas123', '246810');
      assert.equal(res.status, 200);
      const adminBody = await res.json();
      assert.equal(adminBody.user.role, 'admin');
      assert.equal(adminBody.user.passwordHash, undefined);

      // Register anggota baru: wajib OTP WhatsApp nomor yang didaftarkan
      // (dulu kanal "email" bisa daftar tanpa verifikasi apa pun).
      const budi = {
        channel: 'email',
        password: 'rahasia123',
        user: { name: 'Budi Siregar', email: 'budi@gmail.com', whatsapp: '081355556666' },
      };
      const register = (body) =>
        fetch(`${url}/api/auth/register`, {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify(body),
        });
      res = await register(budi);
      assert.equal(res.status, 401);
      assert.equal((await res.json()).error, 'otp_required');
      await fetch(`${url}/api/otp/request`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '081355556666', purpose: 'register' }),
      });
      await fetch(`${url}/api/whatsapp/incoming`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
        body: JSON.stringify({ from: '6281355556666', text: 'PAMAS' }),
      });
      res = await fetch(`${url}/api/otp/verify`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '081355556666', code: '246810' }),
      });
      const budiProof = res.headers.get('x-otp-proof');
      assert.ok(budiProof);
      res = await register({ ...budi, otpProof: budiProof });
      assert.equal(res.status, 201);
      assert.equal((await res.json()).user.name, 'Budi Siregar');
      // Login lagi: kata sandi benar → lanjut OTP ke nomor Budi.
      res = await fetch(`${url}/api/auth/login`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ contact: 'budi@gmail.com', password: 'rahasia123' }),
      });
      assert.deepEqual(await res.json(), { error: 'otp_required', otpPhone: '6281355556666' });

      // Admin tambah akun satu per satu dengan role staff + kata sandi.
      res = await fetch(`${url}/api/users`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${adminBody.token}`,
        },
        body: JSON.stringify({
          name: 'Dewi Anggraini',
          email: 'dewi.staff@gmail.com',
          whatsapp: '081366667777',
          university: 'USU',
          role: 'staff',
          password: 'staffpassword1',
        }),
      });
      assert.equal(res.status, 201);
      const createdDewi = (await res.json()).user;
      assert.equal(createdDewi.role, 'staff');
      assert.equal(createdDewi.status, 'active');

      // Akun baru langsung bisa login pakai password.
      res = await loginTwoStep(url, 'dewi.staff@gmail.com', 'staffpassword1', '246810');
      assert.equal(res.status, 200);
      assert.equal((await res.json()).user.role, 'staff');
    } finally {
      s.close();
    }
  });
});

test('env admin: ADMIN_1..ADMIN_6 dari .env tersinkron dan login lewat /api/auth/login', async () => {
  const s = createApp(CONFIG, {
    env: {
      ADMIN_1_EMAIL: 'ketua@pamas.id',
      ADMIN_1_PASSWORD: 'SandiKuatKetua123!',
    },
  });
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const res = await fetch(`${url}/api/auth/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        contact: 'ketua@pamas.id',
        password: 'SandiKuatKetua123!',
      }),
    });
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.user.role, 'admin');
    assert.equal(body.user.status, 'active');
    assert.equal(body.user.passwordHash, undefined);
    assert.ok(body.token);
  } finally {
    s.close();
  }
});

test('env admin: kata sandi yang sudah diubah/reset tidak tertimpa balik oleh .env saat restart', async () => {
  const { mkdtempSync, rmSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { UserStore } = await import('./user_store.mjs');

  const dir = mkdtempSync(join(tmpdir(), 'pamas-env-pw-'));
  try {
    const dataFile = join(dir, 'users.json');
    const env = {
      ADMIN_1_EMAIL: 'ketua@pamas.id',
      ADMIN_1_PASSWORD: 'SandiAwalEnv123!',
      ADMIN_1_WHATSAPP: '6281200000011',
    };

    const first = new UserStore({ dataFile, initialUsers: [], env });
    assert.ok(first.verifyLoginWithPassword('ketua@pamas.id', 'SandiAwalEnv123!').user);

    // Admin mengganti/mereset kata sandi ke sandi baru.
    const reset = first.resetPasswordWithOtp('6281200000011', 'SandiBaruPilihan99!');
    assert.ok(reset.user);

    // Simulasikan restart server (mis. setelah auto_update): sandi baru tetap berlaku.
    const restarted = new UserStore({ dataFile, initialUsers: [], env });
    assert.ok(restarted.verifyLoginWithPassword('ketua@pamas.id', 'SandiBaruPilihan99!').user);
    assert.equal(
      restarted.verifyLoginWithPassword('ketua@pamas.id', 'SandiAwalEnv123!').error,
      'invalid_credentials',
    );
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('reset password: pakai OTP WhatsApp kata kunci PAMAS lalu login dengan sandi baru', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  await withServer(async () => {
    const store = new OtpStore({ secret: SECRET, random: () => 556677 });
    const userStore = new UserStore({ initialUsers: DEMO_USERS });
    const s = createApp(CONFIG, { store, userStore });
    s.listen(0, '127.0.0.1');
    await once(s, 'listening');
    const url = `http://127.0.0.1:${s.address().port}`;
    try {
      // Lupa password membuka permintaan kode, lalu PAMAS ke bot.
      let res = await fetch(`${url}/api/otp/request`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '081234567890', purpose: 'reset' }),
      });
      assert.equal(res.status, 200);
      await fetch(`${url}/api/whatsapp/incoming`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
        body: JSON.stringify({ from: '081234567890', text: 'PAMAS' }),
      });
      res = await fetch(`${url}/api/otp/verify`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '081234567890', code: '556677' }),
      });
      assert.equal(res.status, 200);
      const resetProof = res.headers.get('x-otp-proof');
      assert.ok(resetProof);

      // Reset password via /api/auth/reset-password.
      res = await fetch(`${url}/api/auth/reset-password`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          phone: '081234567890',
          password: 'SandiBaruAndi99',
          otpProof: resetProof,
        }),
      });
      assert.equal(res.status, 200);

      // Login ulang dengan sandi baru berhasil sampai otp_required.
      res = await fetch(`${url}/api/auth/login`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ contact: 'andi@example.com', password: 'SandiBaruAndi99' }),
      });
      assert.equal(res.status, 401);
      assert.equal((await res.json()).error, 'otp_required');
    } finally {
      s.close();
    }
  });
});

test('bot: satu permintaan satu kode; kirim ulang lewat aplikasi; tutup setelah masuk', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  let t = 1_000_000;
  let seq = 100000;
  const store = new OtpStore({ secret: SECRET, now: () => t, random: () => seq++ });
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(CONFIG, { store, userStore });
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  const post = (path, body, headers = {}) =>
    fetch(`${url}${path}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', ...headers },
      body: JSON.stringify(body),
    });
  const bot = async (from) => {
    t += 31_000; // lewati cooldown 30 detik
    const res = await post('/api/whatsapp/incoming', { from, text: 'PAMAS' }, {
      'x-bot-webhook-secret': SECRET,
    });
    return (await res.json()).reply;
  };
  const andi = '6281234567890';
  try {
    assert.match(await bot(andi), /Belum ada permintaan kode/);

    // Kata sandi salah tidak membuka permintaan.
    let res = await post('/api/auth/login', { contact: 'andi@example.com', password: 'salah' });
    assert.equal(res.status, 401);
    assert.match(await bot(andi), /Belum ada permintaan kode/);

    // Kata sandi benar → satu kode; PAMAS berikutnya tidak memberi kode.
    res = await post('/api/auth/login', { contact: 'andi@example.com', password: 'pamas123' });
    assert.equal((await res.json()).error, 'otp_required');
    const first = (await bot(andi)).match(/\*(\d{6})\*/)[1];
    const again = await bot(andi);
    assert.match(again, /sudah dikirim/);
    assert.doesNotMatch(again, /\d{6}/);
    // Menekan Masuk lagi juga tidak membuka kode baru.
    await post('/api/auth/login', { contact: 'andi@example.com', password: 'pamas123' });
    assert.match(await bot(andi), /sudah dikirim/);

    // Kirim ulang kode: hanya dengan kata sandi yang benar.
    res = await post('/api/otp/request', { purpose: 'login', contact: 'andi@example.com', password: 'salah' });
    assert.equal(res.status, 401);
    res = await post('/api/otp/request', { purpose: 'login', contact: 'andi@example.com', password: 'pamas123' });
    assert.equal(res.status, 200);
    const resent = (await bot(andi)).match(/\*(\d{6})\*/)[1];
    assert.notEqual(resent, first);
    assert.match(await bot(andi), /sudah dikirim/);

    // Masuk dengan kode terbaru; setelah itu PAMAS tidak dibalas kode.
    res = await post('/api/otp/verify', { phone: andi, code: resent });
    const otpProof = res.headers.get('x-otp-proof');
    res = await post('/api/auth/login', { contact: 'andi@example.com', password: 'pamas123', otpProof });
    assert.equal(res.status, 200);
    assert.match(await bot(andi), /Belum ada permintaan kode/);

    // /api/otp/request TIDAK membocorkan apakah nomor terdaftar (anti
    // enumeration): register untuk nomor yang sudah ada & reset untuk nomor
    // yang belum ada sama-sama membalas 200 generik.
    res = await post('/api/otp/request', { phone: andi, purpose: 'register' });
    assert.equal(res.status, 200);
    res = await post('/api/otp/request', { phone: '6281399998888', purpose: 'reset' });
    assert.equal(res.status, 200);
    res = await post('/api/otp/request', { phone: andi, purpose: 'apa' });
    assert.equal(res.status, 400);
  } finally {
    s.close();
  }
});

test('UserStore membersihkan dummy lama (termasuk legacy example.com) tanpa menghapus akun asli', async () => {
  const { mkdtempSync, rmSync, writeFileSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { UserStore } = await import('./user_store.mjs');

  const dir = mkdtempSync(join(tmpdir(), 'pamas-clean-users-'));
  try {
    const file = join(dir, 'pamas-users.json');
    writeFileSync(
      file,
      JSON.stringify({
        users: [
          { id: 'u-staff', name: 'Nadia Putri', email: 'nadia.staff@gmail.com', role: 'staff', status: 'active' },
          { id: 'u-rizky', name: 'Rizky', email: 'rizky@example.com', role: 'anggota', status: 'active' },
          { id: 'u-maya', name: 'Maya', email: 'maya@example.com', role: 'anggota', status: 'active' },
          { id: 'u-real-1', name: 'Budi Asli', email: 'budi@kampus.ac.id', role: 'anggota', status: 'active' },
        ],
      }),
    );
    const cleaned = new UserStore({ dataFile: file });
    assert.deepEqual(
      cleaned.users.map((u) => u.id),
      ['u-real-1'],
    );
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('sesi: web 24 jam, aplikasi sampai Keluar, tetap ada setelah restart', async () => {
  const { mkdtempSync, readFileSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { DEMO_USERS, UserStore, WEB_SESSION_MS } = await import('./user_store.mjs');
  const dataFile = join(mkdtempSync(join(tmpdir(), 'pamas-sesi-')), 'users.json');
  let t = 1_000_000;
  const now = () => t;
  let store = new UserStore({ dataFile, initialUsers: DEMO_USERS, now });

  const web = store.issueSession('u-andi', { client: 'web' });
  const app = store.issueSession('u-andi', { client: 'app' });
  const unknown = store.issueSession('u-andi', { client: 'lain' });
  assert.equal(web.expiresAt, t + WEB_SESSION_MS);
  assert.equal(app.expiresAt, null);
  assert.equal(unknown.expiresAt, t + WEB_SESSION_MS); // bawaan: aturan web
  assert.doesNotMatch(readFileSync(dataFile, 'utf8'), new RegExp(web.token)); // hanya hash

  // Server restart: sesi dimuat lagi dari file.
  store = new UserStore({ dataFile, initialUsers: DEMO_USERS, now });
  assert.equal(store.userForToken(web.token)?.id, 'u-andi');
  assert.equal(store.userForToken(app.token)?.id, 'u-andi');

  // Lewat 24 jam: sesi web habis, sesi aplikasi tetap.
  t += WEB_SESSION_MS + 1;
  assert.equal(store.userForToken(web.token), null);
  assert.equal(store.userForToken(app.token)?.id, 'u-andi');
  t += 365 * 24 * 60 * 60 * 1000;
  assert.equal(store.userForToken(app.token)?.id, 'u-andi');

  // Keluar menghapus sesi aplikasi.
  assert.equal(store.revokeSession(app.token), true);
  assert.equal(store.userForToken(app.token), null);
  store = new UserStore({ dataFile, initialUsers: DEMO_USERS, now });
  assert.equal(store.userForToken(app.token), null);
});

test('HTTP: login web/aplikasi memberi masa berlaku berbeda; logout menghapus sesi', async () => {
  const { DEMO_USERS, UserStore, WEB_SESSION_MS } = await import('./user_store.mjs');
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(CONFIG, { store: new OtpStore({ secret: SECRET, random: () => 111222 }), userStore });
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  const post = (path, body, headers = {}) =>
    fetch(`${url}${path}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', ...headers },
      body: JSON.stringify(body),
    });
  const loginAs = async (client) => {
    const otpProof = userStore.issueOtpProof('6281234567890');
    const res = await post('/api/auth/login', {
      contact: 'andi@example.com',
      password: 'pamas123',
      otpProof,
      client,
    });
    assert.equal(res.status, 200);
    return res.json();
  };
  try {
    const before = Date.now();
    const web = await loginAs('web');
    assert.ok(web.expiresAt >= before + WEB_SESSION_MS - 1000);
    const app = await loginAs('app');
    assert.equal(app.expiresAt, null);

    const me = (token) =>
      fetch(`${url}/api/auth/me`, { headers: { authorization: `Bearer ${token}` } });
    assert.equal((await me(app.token)).status, 200);
    assert.equal((await post('/api/auth/logout', {}, { authorization: `Bearer ${app.token}` })).status, 200);
    assert.equal((await me(app.token)).status, 401);
    assert.equal((await me(web.token)).status, 200); // sesi lain tidak ikut keluar
  } finally {
    s.close();
  }
});

test('keamanan akun: ganti kontak/sandi butuh OTP/sandi lama; reset menutup sesi; sandi min 8', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS });
  const andi = users.findById('u-andi');
  const s1 = users.issueSession('u-andi', { client: 'app' });
  const s2 = users.issueSession('u-andi', { client: 'web' });
  const proofs = new Set();
  const consumeProof = (proof, phone) =>
    proofs.delete(`${proof}:${phone}`);
  const update = (patch, token = s1.token) =>
    users.updateSelf(users.findById('u-andi'), patch, { consumeProof, currentToken: token });

  // Profil biasa (kontak tidak berubah) tidak butuh OTP. Data diri anggota
  // terkunci (kota tetap), data karier boleh diubah.
  const profile = update({ ...andi, city: 'Binjai', skills: 'Flutter, Figma' }).user;
  assert.equal(profile.city, andi.city);
  assert.equal(profile.skills, 'Flutter, Figma');

  // Ganti nomor WA tanpa bukti OTP nomor baru → ditolak.
  assert.equal(update({ whatsapp: '081399990000' }).error, 'otp_required');
  proofs.add('p1:6281234567890'); // bukti untuk nomor LAMA tidak cukup
  assert.equal(update({ whatsapp: '081399990000', otpProof: 'p1' }).error, 'otp_required');
  proofs.add('p2:6281399990000');
  assert.equal(update({ whatsapp: '081399990000', otpProof: 'p2' }).user.whatsapp, '6281399990000');

  // Email anggota terkunci: permintaan ganti email diabaikan.
  proofs.add('p3:6281399990000');
  assert.equal(
    update({ email: 'andi.baru@example.com', otpProof: 'p3' }).user.email,
    andi.email,
  );
  // Staff/admin tetap bisa ganti email, dengan OTP ke nomor WA akun saat ini.
  const nadia = users.findById('u-staff');
  const updateStaff = (patch) =>
    users.updateSelf(users.findById('u-staff'), patch, { consumeProof });
  assert.equal(updateStaff({ email: 'nadia.baru@example.com' }).error, 'otp_required');
  proofs.add(`p4:${nadia.whatsapp}`);
  assert.equal(
    updateStaff({ email: 'nadia.baru@example.com', otpProof: 'p4' }).user.email,
    'nadia.baru@example.com',
  );

  // Ganti sandi butuh sandi lama; sandi baru minimal 8; sesi lain ditutup.
  assert.equal(update({ password: 'SandiBaru123' }).error, 'invalid_credentials');
  assert.equal(
    update({ password: 'pendek', currentPassword: 'pamas123' }).error,
    'weak_password',
  );
  assert.ok(update({ password: 'SandiBaru123', currentPassword: 'pamas123' }).user);
  assert.equal(users.userForToken(s1.token)?.id, 'u-andi'); // sesi yang dipakai tetap
  assert.equal(users.userForToken(s2.token), null); // sesi lain keluar
  assert.equal(users.findById('u-andi').password, undefined);

  // Reset sandi lewat OTP menutup SEMUA sesi (mis. HP yang hilang).
  assert.equal(users.resetPasswordWithOtp('081399990000', 'pendek').error, 'invalid_fields');
  assert.ok(users.resetPasswordWithOtp('081399990000', 'SandiLagi123').user);
  assert.equal(users.userForToken(s1.token), null);

  // Daftar tanpa / dengan sandi pendek ditolak.
  assert.equal(
    users.registerMember({ name: 'X', email: 'x@contoh.id', whatsapp: '081311110000' }).error,
    'weak_password',
  );
});

test('file data akun hanya bisa dibaca pemiliknya (0600)', async () => {
  const { mkdtempSync, statSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const dataFile = join(mkdtempSync(join(tmpdir(), 'pamas-perm-')), 'users.json');
  const store = new UserStore({ dataFile, initialUsers: DEMO_USERS });
  store.issueSession('u-andi');
  if (process.platform !== 'win32') {
    assert.equal(statSync(dataFile).mode & 0o777, 0o600);
  }
});

test('hapus akun: butuh konfirmasi + OTP WA tanpa minta kata sandi untuk hapus sendiri maupun oleh admin', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  await withServer(async () => {
    let clock = 1_700_000_000_000;
    const store = new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock });
    const userStore = new UserStore({ initialUsers: DEMO_USERS });
    const portalStore = new PortalDataStore({ seedDemo: true });
    const s = createApp(CONFIG, { store, userStore, portalStore, now: () => clock });
    s.listen(0, '127.0.0.1');
    await once(s, 'listening');
    const url = `http://127.0.0.1:${s.address().port}`;
    try {
      const loginAndi = await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233');
      assert.equal(loginAndi.status, 200);
      const andiToken = (await loginAndi.json()).token;
      clock += 35_000;

      // Minta OTP tanpa token ditolak.
      let res = await fetch(`${url}/api/otp/request`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '6281234567890', purpose: 'delete' }),
      });
      assert.equal(res.status, 401);

      // DELETE /api/me tanpa OTP ditolak.
      res = await fetch(`${url}/api/me`, {
        method: 'DELETE',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${andiToken}`,
        },
        body: JSON.stringify({}),
      });
      assert.equal(res.status, 401);
      assert.equal((await res.json()).error, 'otp_required');

      // Minta & verifikasi OTP hapus akun tanpa kata sandi.
      res = await fetch(`${url}/api/otp/request`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${andiToken}`,
        },
        body: JSON.stringify({ phone: '6281234567890', purpose: 'delete' }),
      });
      assert.equal(res.status, 200);
      await fetch(`${url}/api/whatsapp/incoming`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
        body: JSON.stringify({ from: '6281234567890', text: 'PAMAS' }),
      });
      res = await fetch(`${url}/api/otp/verify`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '6281234567890', code: '112233' }),
      });
      const andiDeleteProof = res.headers.get('x-otp-proof');
      assert.ok(andiDeleteProof);

      res = await fetch(`${url}/api/me`, {
        method: 'DELETE',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${andiToken}`,
        },
        body: JSON.stringify({ otpProof: andiDeleteProof }),
      });
      assert.equal(res.status, 200);
      assert.equal(userStore.findById('u-andi'), null);
      assert.equal(portalStore.posts.some((p) => p.authorId === 'u-andi'), false);

      // Admin menghapus Sari wajib OTP WhatsApp admin (tanpa kata sandi).
      const loginAdmin = await loginTwoStep(url, 'admin.pamas@gmail.com', 'pamas123', '112233');
      assert.equal(loginAdmin.status, 200);
      const adminToken = (await loginAdmin.json()).token;
      clock += 35_000;

      res = await fetch(`${url}/api/users/u-sari`, {
        method: 'DELETE',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${adminToken}`,
        },
        body: JSON.stringify({}),
      });
      assert.equal(res.status, 401);
      assert.equal((await res.json()).error, 'otp_required');

      await fetch(`${url}/api/whatsapp/incoming`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
        body: JSON.stringify({ from: '6281200000001', text: 'PAMAS' }),
      });
      res = await fetch(`${url}/api/otp/verify`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phone: '6281200000001', code: '112233' }),
      });
      const adminDeleteProof = res.headers.get('x-otp-proof');
      assert.ok(adminDeleteProof);

      res = await fetch(`${url}/api/users/u-sari`, {
        method: 'DELETE',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${adminToken}`,
        },
        body: JSON.stringify({ otpProof: adminDeleteProof }),
      });
      assert.equal(res.status, 200);
      assert.equal(userStore.findById('u-sari'), null);
    } finally {
      s.close();
    }
  });
});

test('visibleUsersFor: anonim hanya kartu dasar; anggota lihat profil publik lengkap', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS });
  const anon = users.visibleUsersFor(null);
  assert.ok(anon.length > 0);
  for (const u of anon) {
    // Kartu dasar saja: tanpa CV (anti-scrape publik) dan tanpa kontak.
    assert.deepEqual(
      Object.keys(u).sort(),
      ['id', 'name', 'role', 'status', 'university', 'showInSearch'].sort(),
    );
    assert.equal(u.email, undefined);
    assert.equal(u.whatsapp, undefined);
    assert.equal(u.skills, undefined);
    assert.equal(u.experience, undefined);
  }
  // Anggota yang login melihat CV publik (tetap tanpa email/nomor).
  const asMember = users.visibleUsersFor({ id: 'x', role: 'anggota', status: 'active' });
  const withCv = asMember.find((u) => u.skills !== undefined);
  assert.ok(withCv, 'anggota melihat field skills/pengalaman');
  assert.equal(withCv.email, undefined);
  assert.equal(withCv.whatsapp, undefined);
});

test('clientIp: X-Forwarded-For palsu tidak melewati batas percobaan (pakai X-Real-IP)', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(
    { ...CONFIG, trustProxy: true },
    { store: new OtpStore({ secret: SECRET, random: () => 1 }), userStore },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  const attempt = (n) =>
    fetch(`${url}/api/auth/login`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-real-ip': '203.0.113.9', // di-set proxy tepercaya; sama tiap kali
        'x-forwarded-for': `10.0.0.${n}`, // dipalsukan penyerang, berganti-ganti
      },
      body: JSON.stringify({ contact: 'andi@example.com', password: 'salah' }),
    });
  try {
    // loginLimiter = 20 / 5 menit per IP. Meski XFF berganti tiap request,
    // IP efektif tetap X-Real-IP yang sama, jadi percobaan ke-21 diblokir.
    let sawRateLimited = false;
    for (let i = 1; i <= 21; i++) {
      const res = await attempt(i);
      if (res.status === 429) {
        sawRateLimited = true;
        break;
      }
      assert.equal(res.status, 401); // kredensial salah, tapi dihitung
    }
    assert.ok(sawRateLimited, 'rotasi X-Forwarded-For tidak boleh melewati rate limit');
  } finally {
    s.close();
  }
});

test('keamanan tambahan: header CSP/X-Frame-Options, anti-enumeration reset, batas postingan & rate-limit ganti sandi', async () => {
  const { mkdtempSync, writeFileSync, rmSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');

  const webRoot = mkdtempSync(join(tmpdir(), 'pamas-sec-web-'));
  writeFileSync(join(webRoot, 'index.html'), '<html><body>ok</body></html>');

  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const portalStore = new PortalDataStore({ seedDemo: true, now: () => clock });
  const s = createApp(
    { ...CONFIG, webRoot, trustProxy: true },
    { store: new OtpStore({ secret: SECRET, random: () => 223344, now: () => clock }), userStore, portalStore, now: () => clock },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    // 1. Header anti-clickjacking & CSP pada halaman web dan API.
    let res = await fetch(`${url}/`);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('x-frame-options'), 'DENY');
    const csp = res.headers.get('content-security-policy') || '';
    assert.match(csp, /frame-ancestors 'none'/);
    assert.match(csp, /connect-src[^;]*\bblob:/);

    res = await fetch(`${url}/api/health`);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('x-frame-options'), 'DENY');

    // 2. /api/otp/request reset memberi respons identik untuk nomor terdaftar vs tidak terdaftar.
    const rKnown = await fetch(`${url}/api/otp/request`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ phone: '081234567890', purpose: 'reset' }),
    });
    const rUnknown = await fetch(`${url}/api/otp/request`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ phone: '081999888777', purpose: 'reset' }),
    });
    assert.equal(rKnown.status, 200);
    assert.equal(rUnknown.status, 200);
    assert.deepEqual(await rKnown.json(), await rUnknown.json());

    // 3. Login Andi -> cek batas postingan, komentar, dan rate-limit ganti password.
    const loginAndi = await loginTwoStep(url, 'andi@example.com', 'pamas123', '223344');
    assert.equal(loginAndi.status, 200);
    const andiToken = (await loginAndi.json()).token;

    // Panjang postingan > 1500 karakter ditolak.
    res = await fetch(`${url}/api/posts`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${andiToken}` },
      body: JSON.stringify({ content: 'a'.repeat(1501), category: 'berbagi' }),
    });
    assert.equal(res.status, 400);
    assert.equal((await res.json()).error, 'too_long');

    // Kuota postingan per jendela (10 / 10 menit): postingan ke-11 kena 429.
    for (let i = 0; i < 10; i++) {
      res = await fetch(`${url}/api/posts`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', authorization: `Bearer ${andiToken}` },
        body: JSON.stringify({ content: `Postingan ke-${i}`, category: 'berbagi' }),
      });
      assert.equal(res.status, 201);
    }
    res = await fetch(`${url}/api/posts`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${andiToken}` },
      body: JSON.stringify({ content: 'Spam ke-11', category: 'berbagi' }),
    });
    assert.equal(res.status, 429);

    // Rate-limit pengecekan sandi lama di PATCH /api/me (ganti IP tetap terblokir per akun).
    let blockedChangePwd = false;
    for (let i = 1; i <= 12; i++) {
      res = await fetch(`${url}/api/me`, {
        method: 'PATCH',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${andiToken}`,
          'cf-connecting-ip': `198.51.100.${i}`,
        },
        body: JSON.stringify({ currentPassword: 'salah', password: 'SandiBaru123' }),
      });
      if (res.status === 429) {
        blockedChangePwd = true;
        break;
      }
      assert.equal(res.status, 403);
    }
    assert.ok(blockedChangePwd, 'ganti password lewat /api/me harus punya rate limit');
  } finally {
    s.close();
    rmSync(webRoot, { recursive: true, force: true });
  }
});

test('staff punya akses penuh setara admin kecuali terhadap akun admin', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');

  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const portalStore = new PortalDataStore({ seedDemo: true, now: () => clock });
  const s = createApp(
    CONFIG,
    {
      store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }),
      userStore,
      portalStore,
      now: () => clock,
    },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const loginStaff = await loginTwoStep(url, 'nadia.staff@gmail.com', 'pamas123', '112233');
    assert.equal(loginStaff.status, 200);
    const staffToken = (await loginStaff.json()).token;
    clock += 35_000;

    // 1. Staff melihat laporan postingan di /api/portal.
    let res = await fetch(`${url}/api/portal`, {
      headers: { authorization: `Bearer ${staffToken}` },
    });
    assert.equal(res.status, 200);
    const portalData = await res.json();
    assert.ok(portalData.reports.length > 0, 'staff harus melihat laporan postingan');

    // 2. Staff bisa membuat dan menghapus lowongan resmi.
    res = await fetch(`${url}/api/jobs`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        title: 'Analis Cabang Medan',
        company: 'PT PAMAS',
        location: 'Medan',
        employmentType: 'Full-time',
        deadline: '2026-12-31',
        description: 'Lowongan resmi yang dibuat staff.',
      }),
    });
    assert.equal(res.status, 201);
    const createdJob = (await res.json()).job;
    assert.ok(createdJob?.id);

    res = await fetch(`${url}/api/jobs/${createdJob.id}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${staffToken}` },
    });
    assert.equal(res.status, 200);

    // 3. Staff bisa membatasi akun anggota & mengangkat menjadi staff.
    res = await fetch(`${url}/api/users/u-andi`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ status: 'restricted', role: 'staff' }),
    });
    assert.equal(res.status, 200);
    assert.equal(userStore.findById('u-andi').status, 'restricted');
    assert.equal(userStore.findById('u-andi').role, 'staff');

    // 4. Staff tidak boleh mengubah/memblokir admin atau mengangkat anggota jadi admin.
    res = await fetch(`${url}/api/users/u-admin`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ status: 'banned' }),
    });
    assert.equal(res.status, 403);

    res = await fetch(`${url}/api/users/u-andi`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ role: 'admin' }),
    });
    assert.equal(res.status, 403);

    // 5. Staff bisa menghapus anggota biasa dengan OTP WhatsApp, tetap dilarang menghapus admin.
    const staffWa = userStore.findById('u-staff').whatsapp;
    res = await fetch(`${url}/api/otp/request`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ phone: staffWa, purpose: 'delete' }),
    });
    assert.equal(res.status, 200);
    await fetch(`${url}/api/whatsapp/incoming`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
      body: JSON.stringify({ from: staffWa, text: 'PAMAS' }),
    });
    res = await fetch(`${url}/api/otp/verify`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ phone: staffWa, code: '112233' }),
    });
    assert.equal(res.status, 200);
    const staffDeleteProof = res.headers.get('x-otp-proof');
    assert.ok(staffDeleteProof);

    res = await fetch(`${url}/api/users/u-sari`, {
      method: 'DELETE',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ otpProof: staffDeleteProof }),
    });
    assert.equal(res.status, 200);
    assert.equal(userStore.findById('u-sari'), null);

    // Pakai bukti OTP baru agar benar-benar menguji penolakan role terhadap admin.
    clock += 35_000;
    res = await fetch(`${url}/api/otp/request`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ phone: staffWa, purpose: 'delete' }),
    });
    assert.equal(res.status, 200);
    await fetch(`${url}/api/whatsapp/incoming`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bot-webhook-secret': SECRET },
      body: JSON.stringify({ from: staffWa, text: 'PAMAS' }),
    });
    res = await fetch(`${url}/api/otp/verify`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ phone: staffWa, code: '112233' }),
    });
    assert.equal(res.status, 200);
    const staffDeleteProof2 = res.headers.get('x-otp-proof');
    assert.ok(staffDeleteProof2);

    res = await fetch(`${url}/api/users/u-admin`, {
      method: 'DELETE',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({ otpProof: staffDeleteProof2 }),
    });
    assert.equal(res.status, 403);
    assert.ok(userStore.findById('u-admin'));
  } finally {
    s.close();
  }
});

test('toggleSave, toggleLike dapat dibatalkan (unsave/unlike) dan deleteComment tersimpan di server', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');

  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const portalStore = new PortalDataStore({ seedDemo: true, now: () => clock });
  const s = createApp(
    CONFIG,
    {
      store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }),
      userStore,
      portalStore,
      now: () => clock,
    },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const loginAndi = await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233');
    assert.equal(loginAndi.status, 200);
    const andiToken = (await loginAndi.json()).token;

    clock += 35_000;
    const loginSari = await loginTwoStep(url, 'sari.lubis@gmail.com', 'pamas123', '112233');
    assert.equal(loginSari.status, 200);
    const sariToken = (await loginSari.json()).token;

    // 1. toggleSave: job-1 sudah tersimpan untuk Andi -> klik pertama menghapus, kedua menyimpan lagi.
    let res = await fetch(`${url}/api/jobs/job-1/save`, {
      method: 'POST',
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).savedJobIds.includes('job-1'), false);

    res = await fetch(`${url}/api/jobs/job-1/save`, {
      method: 'POST',
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).savedJobIds.includes('job-1'), true);

    // 2. toggleLike: like lalu unlike pada post-2.
    res = await fetch(`${url}/api/posts/post-2/like`, {
      method: 'POST',
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).post.likedBy.includes('u-andi'), true);

    const notifAfterLike = portalStore.notifications.filter((n) => n.postId === 'post-2').length;
    res = await fetch(`${url}/api/posts/post-2/like`, {
      method: 'POST',
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).post.likedBy.includes('u-andi'), false);
    assert.equal(
      portalStore.notifications.filter((n) => n.postId === 'post-2').length,
      notifAfterLike,
      'unlike tidak boleh mengirim notifikasi like baru',
    );

    // 3. addComment lalu deleteComment: orang lain ditolak 403, penulis bisa hapus, hilang saat fetch ulang.
    res = await fetch(`${url}/api/posts/post-2/comments`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({ text: 'Komentar sementara' }),
    });
    assert.equal(res.status, 201);
    const createdComment = (await res.json()).post.comments.at(-1);
    assert.equal(createdComment.text, 'Komentar sementara');

    res = await fetch(`${url}/api/posts/post-2/comments/${createdComment.id}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${sariToken}` },
    });
    assert.equal(res.status, 403);

    res = await fetch(`${url}/api/posts/post-2/comments/${createdComment.id}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 200);
    const remaining = (await res.json()).post.comments;
    assert.equal(remaining.some((c) => c.id === createdComment.id), false);

    res = await fetch(`${url}/api/posts/post-2/comments/${createdComment.id}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 404);
  } finally {
    s.close();
  }
});

test('web statis: gzip untuk aset teks/js bila klien menerima; mentah bila tidak', async () => {
  const { mkdtempSync, writeFileSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { gzipSync } = await import('node:zlib');
  const web = mkdtempSync(join(tmpdir(), 'pamas-gz-'));
  writeFileSync(join(web, 'index.html'), '<title>PAMAS</title>');
  const bigJs = 'const x=' + JSON.stringify('a'.repeat(5000)) + ';console.log(x);';
  writeFileSync(join(web, 'main.dart.js'), bigJs);
  // PNG (biner, tidak dikompres ulang).
  writeFileSync(join(web, 'logo.png'), Buffer.alloc(4096, 7));

  const server = createApp({ ...CONFIG, webRoot: web });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    // Dengan gzip: header content-encoding gzip, Vary, dan isi (auto-unzip) utuh.
    let res = await fetch(`${base}/main.dart.js`, { headers: { 'accept-encoding': 'gzip' } });
    assert.equal(res.headers.get('content-encoding'), 'gzip');
    assert.match(res.headers.get('vary') || '', /Accept-Encoding/i);
    assert.equal(await res.text(), bigJs);

    // gzip memang jauh lebih kecil dari mentah.
    assert.ok(gzipSync(bigJs).length < Buffer.byteLength(bigJs) / 2);

    // Tanpa gzip -> mentah.
    res = await fetch(`${base}/main.dart.js`, { headers: { 'accept-encoding': 'identity' } });
    assert.equal(res.headers.get('content-encoding'), null);
    assert.equal(await res.text(), bigJs);

    // PNG tidak dikompres meski klien menerima gzip.
    res = await fetch(`${base}/logo.png`, { headers: { 'accept-encoding': 'gzip' } });
    assert.equal(res.headers.get('content-encoding'), null);
  } finally {
    server.close();
  }
});

test('realtime SSE /api/events mengirim sinyal pembaruan saat ada postingan baru', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');

  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const portalStore = new PortalDataStore({ seedDemo: true, now: () => clock });
  const s = createApp(
    CONFIG,
    {
      store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }),
      userStore,
      portalStore,
      now: () => clock,
    },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  const ac = new AbortController();
  try {
    const loginAndi = await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233');
    assert.equal(loginAndi.status, 200);
    const andiToken = (await loginAndi.json()).token;

    const sseRes = await fetch(`${url}/api/events`, { signal: ac.signal });
    assert.equal(sseRes.status, 200);
    assert.match(sseRes.headers.get('content-type') || '', /text\/event-stream/);
    assert.match(sseRes.headers.get('cache-control') || '', /no-cache/);

    const reader = sseRes.body.getReader();
    const decoder = new TextDecoder();
    // Baca salam awal `: connected`.
    const first = await reader.read();
    assert.match(decoder.decode(first.value), /: connected/);

    const v0 = await (await fetch(`${url}/api/version`)).json();

    // Buat postingan foto terkompres → stream menerima `portal` & `/api/version` naik.
    const postRes = await fetch(`${url}/api/posts`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({
        content: '',
        category: 'berbagi',
        media: [{ type: 'image', data: 'AQID' }],
      }),
    });
    assert.equal(postRes.status, 201);
    const createdPost = (await postRes.json()).post;
    assert.equal(createdPost.media[0].data, 'AQID');

    const v1 = await (await fetch(`${url}/api/version`)).json();
    assert.equal(v1.portalVersion, v0.portalVersion + 1);

    const next = await reader.read();
    assert.match(decoder.decode(next.value), /"scope":"portal"/);
  } finally {
    ac.abort();
    s.close();
  }
});

test('#1 createUserByAdmin tidak pernah membuat admin (hanya anggota/staff)', async () => {
  const { UserStore } = await import('./user_store.mjs');
  const users = new UserStore({ initialUsers: [] });
  const admin = { id: 'a', role: 'admin' };
  const base = { email: 'x@kampus.id', whatsapp: '081200000001', password: 'KataSandi123', name: 'X' };
  // Minta role admin -> turun jadi anggota.
  let r = users.createUserByAdmin(admin, { ...base, role: 'admin' });
  assert.equal(r.user.role, 'anggota');
  // Minta staff -> staff.
  r = users.createUserByAdmin(admin, { ...base, email: 'y@kampus.id', whatsapp: '081200000002', role: 'staff' });
  assert.equal(r.user.role, 'staff');
});

test('#3 sanitizeUserRecord menyimpan portofolio yang valid, membuang yang kosong', async () => {
  const { sanitizeUserRecord } = await import('./user_store.mjs');
  const rec = sanitizeUserRecord({
    name: 'A', email: 'a@b.id', whatsapp: '6281234567890',
    portfolio: [
      { title: 'Proyek X', url: 'https://x.dev' },
      { title: '', url: '' },
      { title: 'Hanya judul' },
      'bukan objek',
    ],
  });
  assert.deepEqual(rec.portfolio, [
    { title: 'Proyek X', url: 'https://x.dev' },
    { title: 'Hanya judul', url: '' },
  ]);
});

test('#4 pelamar: allApplications; tahap lamaran dikonfirmasi anggota sendiri', async () => {
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  const portal = new PortalDataStore({});
  portal.jobs = [
    { id: 'job-1', title: 'Developer', company: 'PT X' },
    { id: 'job-2', title: 'Analis', company: 'PT Y' },
  ];
  const andi = { id: 'u-andi', status: 'active', role: 'anggota' };
  portal.applyJob(andi, 'job-1');
  portal.applyJob(andi, 'job-2');

  const all = portal.allApplications();
  assert.equal(all.length, 2);
  assert.equal(all[0].userId, 'u-andi');
  assert.equal(all[0].status, 'Terkirim');

  // Staff/admin tidak lagi mengubah status (komunikasi perusahaan <-> pelamar).
  assert.equal(
    portal.setApplicationStatus({ id: 'adm', role: 'admin' }, 'u-andi', 'job-1', 'Review HR').error,
    'member_managed',
  );
  assert.equal(
    portal.setApplicationStatus({ id: 's', role: 'staff' }, 'u-andi', 'job-1', 'Review HR').error,
    'member_managed',
  );
  assert.equal(
    portal.setApplicationStatus({ id: 'u-andi', role: 'anggota' }, 'u-andi', 'job-1', 'Review HR').error,
    'forbidden',
  );
  // Staff tidak bisa memakai jalur anggota.
  assert.equal(
    portal.updateMyApplicationStatus({ id: 's', role: 'staff' }, 'job-1', 'Review HR').error,
    'forbidden',
  );

  const stage = (jobId) =>
    portal.snapshotFor({ id: 'u-andi' }).applications.find((a) => a.job.id === jobId);
  // Anggota maju tahap demi tahap; tahap boleh dilompati, tapi tidak mundur.
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-1', 'Review HR').application.stepIndex, 1);
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-1', 'Terkirim').error, 'invalid_status');
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-1', 'Review HR').error, 'invalid_status');
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-1', 'Penawaran').application.stepIndex, 3);
  assert.equal(stage('job-1').status, 'Penawaran');
  // "Diterima" baru boleh setelah wawancara/penawaran.
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-2', 'Diterima').error, 'invalid_status');
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-1', 'Diterima').application.status, 'Diterima');
  // Hasil akhir mengunci tahap.
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-1', 'Penawaran').error, 'final');
  // Tidak lolos bisa di tahap mana pun; progres berhenti di tahap terakhir.
  portal.updateMyApplicationStatus(andi, 'job-2', 'Review HR');
  const rejected = portal.updateMyApplicationStatus(andi, 'job-2', 'Tidak diterima').application;
  assert.equal(rejected.status, 'Ditolak');
  assert.equal(rejected.stepIndex, 1);
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-404', 'Review HR').error, 'not_found');
  assert.equal(portal.updateMyApplicationStatus(andi, 'job-2', 'Lolos?').error, 'final');
});

test('#4 endpoint tahap lamaran: anggota lewat PATCH /api/jobs/:id/application-status', async () => {
  const { UserStore, DEMO_USERS } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS.map((u) => ({ ...u })) });
  const portal = new PortalDataStore({});
  portal.jobs = [{ id: 'job-1', title: 'Dev', company: 'X' }];
  portal.applyJob({ id: 'u-andi', status: 'active', role: 'anggota' }, 'job-1');
  const andiToken = users.issueSession('u-andi').token;
  const adminToken = users.issueSession('u-admin').token;
  const server = createApp(CONFIG, { userStore: users, portalStore: portal });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  const patch = (token, status) =>
    fetch(`${base}/api/jobs/job-1/application-status`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        ...(token ? { authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify({ status }),
    });
  try {
    assert.equal((await patch(null, 'Wawancara')).status, 401);
    assert.equal((await patch(adminToken, 'Wawancara')).status, 403);
    const ok = await patch(andiToken, 'Wawancara');
    assert.equal(ok.status, 200);
    assert.equal((await ok.json()).application.stepIndex, 2);
    assert.equal((await patch(andiToken, 'Review HR')).status, 409);
    // Jalur staff lama ditolak.
    const staffRes = await fetch(`${base}/api/applications/status`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${adminToken}` },
      body: JSON.stringify({ userId: 'u-andi', jobId: 'job-1', status: 'Review HR' }),
    });
    assert.equal(staffRes.status, 409);
    assert.equal((await staffRes.json()).error, 'member_managed');
  } finally {
    server.close();
  }
});

test('#4 endpoint /api/applications & status butuh admin/staff (tanpa token -> 403)', async () => {
  await withServer(async (base) => {
    let res = await fetch(`${base}/api/applications`);
    assert.equal(res.status, 403);
    res = await fetch(`${base}/api/applications/status`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ userId: 'u-andi', jobId: 'job-1', status: 'Ditinjau' }),
    });
    assert.equal(res.status, 403);
  });
});

test('broadcast tidak error saat ada klien SSE & status disiarkan (now default)', async () => {
  // Meniru produksi: createApp tanpa `now`. Dulu broadcastEvent memanggil
  // now() yang undefined -> mutasi tersimpan tapi route balas 500 ("Gagal"
  // padahal tersimpan). Pastikan mutasi balas 200 dan event 'portal' terkirim.
  const { UserStore, DEMO_USERS } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS.map((u) => ({ ...u })) });
  const portal = new PortalDataStore({});
  portal.jobs = [{ id: 'job-1', title: 'Dev', company: 'X' }];
  portal.applyJob({ id: 'u-andi', status: 'active', role: 'anggota' }, 'job-1');
  const andiToken = users.issueSession('u-andi').token;

  const server = createApp(CONFIG, { userStore: users, portalStore: portal });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    const ctrl = new AbortController();
    const ev = await fetch(`${base}/api/events`, {
      headers: { accept: 'text/event-stream' },
      signal: ctrl.signal,
    });
    const reader = ev.body.getReader();
    const dec = new TextDecoder();
    let buf = '';
    const waitPortal = (async () => {
      while (!buf.includes('"scope":"portal"')) {
        const { value, done } = await reader.read();
        if (done) break;
        buf += dec.decode(value, { stream: true });
      }
    })();
    await new Promise((r) => setTimeout(r, 50));

    const res = await fetch(`${base}/api/jobs/job-1/application-status`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({ status: 'Review HR' }),
    });
    assert.equal(res.status, 200); // bukan 500
    await Promise.race([
      waitPortal,
      new Promise((_, rej) => setTimeout(() => rej(new Error('timeout SSE')), 1500)),
    ]);
    assert.match(buf, /"scope":"portal"/);
    ctrl.abort();
  } finally {
    server.close();
  }
});

test('upload CV, portofolio & sertifikat lewat /api/me dan unduh lewat /api/users/:id/documents/:docId', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(
    CONFIG,
    { store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }), userStore, now: () => clock },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const loginAndi = await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233');
    assert.equal(loginAndi.status, 200);
    const andiToken = (await loginAndi.json()).token;

    clock += 35_000;
    const loginSari = await loginTwoStep(url, 'sari.lubis@gmail.com', 'pamas123', '112233');
    assert.equal(loginSari.status, 200);
    const sariToken = (await loginSari.json()).token;

    // 1. Upload CV (PDF base64) + Portofolio (URL) + Sertifikat (gambar base64).
    let res = await fetch(`${url}/api/me`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({
        documents: [
          {
            id: 'doc-cv-1',
            kind: 'cv',
            title: 'CV Andi 2026',
            fileName: 'cv_andi.pdf',
            mimeType: 'application/pdf',
            sizeBytes: 4,
            data: 'JVBERi0=',
          },
          {
            id: 'doc-pf-1',
            kind: 'portfolio',
            title: 'Portofolio Web',
            url: 'https://example.com/portfolio',
          },
          {
            id: 'doc-cert-1',
            kind: 'certificate',
            title: 'Sertifikat Flutter',
            fileName: 'cert.jpg',
            mimeType: 'image/jpeg',
            sizeBytes: 3,
            data: 'AQID',
          },
        ],
      }),
    });
    assert.equal(res.status, 200);
    const updated = (await res.json()).user;
    assert.equal(updated.documents.length, 3);
    assert.equal(updated.documents[0].hasData, true);
    assert.equal(updated.documents[0].data, undefined, 'list metadata tidak memuat payload berat');

    // 2. Patch berikutnya tanpa mengirim ulang data tetap mempertahankan berkas lama.
    res = await fetch(`${url}/api/me`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({
        documents: [
          { id: 'doc-cv-1', kind: 'cv', title: 'CV Andi Terbaru', fileName: 'cv_andi.pdf', mimeType: 'application/pdf', hasData: true },
          { id: 'doc-pf-1', kind: 'portfolio', title: 'Portofolio Web', url: 'https://example.com/portfolio' },
        ],
      }),
    });
    assert.equal(res.status, 200);

    // 3. Tamu ditolak; anggota terautentikasi bisa mengambil isi berkas.
    res = await fetch(`${url}/api/users/u-andi/documents/doc-cv-1`);
    assert.equal(res.status, 401);

    res = await fetch(`${url}/api/users/u-andi/documents/doc-cv-1`, {
      headers: { authorization: `Bearer ${sariToken}` },
    });
    assert.equal(res.status, 200);
    const fetchedDoc = (await res.json()).document;
    assert.equal(fetchedDoc.title, 'CV Andi Terbaru');
    assert.equal(fetchedDoc.data, 'JVBERi0=');
  } finally {
    s.close();
  }
});

test('CRUD kelas pelatihan oleh admin & staff dan sinkronisasi ke /api/portal', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(
    CONFIG,
    { store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }), userStore, now: () => clock },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const loginAndi = await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233');
    const andiToken = (await loginAndi.json()).token;

    clock += 35_000;
    const loginStaff = await loginTwoStep(url, 'nadia.staff@gmail.com', 'pamas123', '112233');
    assert.equal(loginStaff.status, 200);
    const staffToken = (await loginStaff.json()).token;

    clock += 35_000;
    const loginAdmin = await loginTwoStep(url, 'admin.pamas@gmail.com', 'pamas123', '112233');
    assert.equal(loginAdmin.status, 200);
    const adminToken = (await loginAdmin.json()).token;

    // 1. Anggota biasa ditolak membuat pelatihan.
    let res = await fetch(`${url}/api/trainings`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({ title: 'Kelas Ilegal' }),
    });
    assert.equal(res.status, 403);

    // 2. Staff bisa membuat pelatihan dan muncul di /api/portal.
    res = await fetch(`${url}/api/trainings`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        title: 'Kelas Flutter Lanjutan',
        category: 'Teknologi',
        instructor: 'Nadia Putri',
        duration: '4 Modul · 3j',
        badgeLabel: 'Gratis',
        darkBanner: true,
        summary: 'Belajar state management & API.',
        syllabus: ['1. Arsitektur', '2. HTTP Client'],
      }),
    });
    assert.equal(res.status, 201);
    const created = (await res.json()).training;
    assert.equal(created.title, 'Kelas Flutter Lanjutan');
    assert.equal(created.lessonsCount, 2);

    res = await fetch(`${url}/api/portal`, { headers: { authorization: `Bearer ${andiToken}` } });
    assert.equal(res.status, 200);
    const portalAfterCreate = await res.json();
    assert.equal(portalAfterCreate.trainings.some((t) => t.id === created.id), true);

    // 3. Admin bisa mengubah dan menghapus pelatihan.
    res = await fetch(`${url}/api/trainings/${created.id}`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({ title: 'Kelas Flutter Pro', badgeLabel: 'Bersertifikat' }),
    });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).training.title, 'Kelas Flutter Pro');

    res = await fetch(`${url}/api/trainings/${created.id}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${adminToken}` },
    });
    assert.equal(res.status, 200);

    res = await fetch(`${url}/api/portal`, { headers: { authorization: `Bearer ${andiToken}` } });
    const portalAfterDelete = await res.json();
    assert.equal(portalAfterDelete.trainings.some((t) => t.id === created.id), false);
  } finally {
    s.close();
  }
});

test('modul pelatihan, submission tugas anggota, dan penilaian oleh admin/staff', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(
    CONFIG,
    { store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }), userStore, now: () => clock },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const andiToken = (await (await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233')).json()).token;
    clock += 35_000;
    const staffToken = (await (await loginTwoStep(url, 'nadia.staff@gmail.com', 'pamas123', '112233')).json()).token;

    // 1. Staff membuat kelas dengan modul materi & modul tugas submission.
    let res = await fetch(`${url}/api/trainings`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        title: 'Bootcamp Coding PAMAS',
        modules: [
          {
            id: 'm1',
            title: 'Modul 1: Variabel & Fungsi',
            description: 'Dasar logika',
            materialContent: 'Pelajari sintaks dasar.',
            hasTask: false,
          },
          {
            id: 'm2',
            title: 'Modul 2: Proyek Mini',
            hasTask: true,
            taskPrompt: 'Buat program kecil lalu unggah link/PDF.',
          },
        ],
      }),
    });
    assert.equal(res.status, 201);
    const tr = (await res.json()).training;
    assert.equal(tr.modules.length, 2);

    // 2. Anggota menandai Modul 1 selesai & mengirim submission Modul 2.
    res = await fetch(`${url}/api/trainings/${tr.id}/modules/m1/complete`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({ completed: true }),
    });
    assert.equal(res.status, 200);
    assert.deepEqual((await res.json()).completedModuleIds, ['m1']);

    res = await fetch(`${url}/api/trainings/${tr.id}/modules/m2/submissions`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({
        note: 'Sudah saya kerjakan semua.',
        linkUrl: 'https://github.com/andi/tugas',
        fileName: 'laporan.pdf',
        mimeType: 'application/pdf',
        sizeBytes: 4,
        fileData: 'JVBERi0=',
      }),
    });
    assert.equal(res.status, 201);
    const sub = (await res.json()).submission;
    assert.equal(sub.hasFile, true);
    assert.equal(sub.fileData, undefined);
    assert.equal(sub.status, 'submitted');

    // 3. Anggota tidak boleh menilai tugas; staff dapat mengambil file & menilai.
    res = await fetch(`${url}/api/trainings/${tr.id}/submissions/${sub.id}/grade`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({ status: 'passed', score: 100 }),
    });
    assert.equal(res.status, 403);

    res = await fetch(`${url}/api/trainings/${tr.id}/submissions/${sub.id}/file`, {
      headers: { authorization: `Bearer ${staffToken}` },
    });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).submission.fileData, 'JVBERi0=');

    res = await fetch(`${url}/api/trainings/${tr.id}/submissions/${sub.id}/grade`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        status: 'passed',
        score: 94,
        feedback: 'Kode rapi dan berfungsi baik.',
      }),
    });
    assert.equal(res.status, 200);
    const graded = (await res.json()).submission;
    assert.equal(graded.status, 'passed');
    assert.equal(graded.score, 94);

    // 4. Progres Andi otomatis 2 modul selesai + notifikasi penilaian terkirim.
    res = await fetch(`${url}/api/portal`, {
      headers: { authorization: `Bearer ${andiToken}` },
    });
    assert.equal(res.status, 200);
    const portalAndi = await res.json();
    assert.deepEqual(portalAndi.trainingProgress[tr.id].sort(), ['m1', 'm2']);
    assert.equal(
      portalAndi.notifications.some((n) => n.type === 'training' && n.message.includes('94')),
      true,
    );
  } finally {
    s.close();
  }
});

test('lowongan/pelatihan baru -> notifikasi prioritas ke anggota + flyer tersimpan', async () => {
  const { UserStore, DEMO_USERS } = await import('./user_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS.map((u) => ({ ...u })) });
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  const portal = new PortalDataStore({});
  const staffToken = users.issueSession('u-staff').token;

  const server = createApp(CONFIG, { userStore: users, portalStore: portal });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  const auth = { 'content-type': 'application/json', authorization: `Bearer ${staffToken}` };
  try {
    const jobRes = await fetch(`${base}/api/jobs`, {
      method: 'POST',
      headers: auth,
      body: JSON.stringify({ title: 'IT DEVELOPER', company: 'SNADIGITALTECH', flyerData: 'QUJD' }),
    });
    assert.equal(jobRes.status, 201);
    const { job } = await jobRes.json();
    assert.equal(job.flyerData, 'QUJD');

    const andi = portal.snapshotFor({ id: 'u-andi' });
    assert.ok(
      andi.notifications.some(
        (n) => n.type === 'announcement' && /IT DEVELOPER/.test(n.message),
      ),
    );

    const trRes = await fetch(`${base}/api/trainings`, {
      method: 'POST',
      headers: auth,
      body: JSON.stringify({ title: 'Flutter Dasar', flyerData: 'WFla' }),
    });
    assert.equal(trRes.status, 201);
    const sari = portal.snapshotFor({ id: 'u-sari' });
    assert.ok(
      sari.notifications.some(
        (n) => n.type === 'announcement' && /Flutter Dasar/.test(n.message),
      ),
    );
  } finally {
    server.close();
  }
});

test('CRUD perusahaan mitra (MoU) oleh admin/staff & sinkronisasi ke /api/portal serta lowongan', async () => {
  const { DEMO_USERS, UserStore } = await import('./user_store.mjs');
  let clock = 1_700_000_000_000;
  const userStore = new UserStore({ initialUsers: DEMO_USERS });
  const s = createApp(
    CONFIG,
    { store: new OtpStore({ secret: SECRET, random: () => 112233, now: () => clock }), userStore, now: () => clock },
  );
  s.listen(0, '127.0.0.1');
  await once(s, 'listening');
  const url = `http://127.0.0.1:${s.address().port}`;
  try {
    const andiToken = (await (await loginTwoStep(url, 'andi@example.com', 'pamas123', '112233')).json()).token;
    clock += 35_000;
    const staffToken = (await (await loginTwoStep(url, 'nadia.staff@gmail.com', 'pamas123', '112233')).json()).token;

    // 1. Anggota biasa ditolak membuat perusahaan mitra.
    let res = await fetch(`${url}/api/companies`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${andiToken}`,
      },
      body: JSON.stringify({ name: 'PT Ilegal' }),
    });
    assert.equal(res.status, 403);

    // 2. Staff menambah perusahaan mitra baru (MoU) -> muncul di /api/portal.
    res = await fetch(`${url}/api/companies`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        name: 'PT Sinar Sumatera Tech',
        industry: 'Teknologi Informasi',
        location: 'Medan, Sumatera Utara',
        mouNumber: 'MoU-07/PAMAS/2026',
        badgeLabel: 'Mitra Resmi MoU',
        isOfficialPartner: true,
        alumniCount: 12,
      }),
    });
    assert.equal(res.status, 201);
    const created = (await res.json()).company;
    assert.equal(created.mouNumber, 'MoU-07/PAMAS/2026');

    res = await fetch(`${url}/api/jobs`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        companyId: created.id,
        company: created.name,
        title: 'Backend Engineer',
        location: created.location,
        workType: 'Full-time',
        workMode: 'Hybrid',
        badgeLabel: created.badgeLabel,
        logoText: created.logoText,
        logoSubtext: created.logoSubtext,
        logoColor: created.logoColor,
        description: 'Membangun API.',
      }),
    });
    assert.equal(res.status, 201);

    // 3. Edit perusahaan otomatis memperbarui nama/badge/logo di lowongannya.
    res = await fetch(`${url}/api/companies/${created.id}`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${staffToken}`,
      },
      body: JSON.stringify({
        name: 'PT Sinar Digital Nusantara',
        mouNumber: 'MoU-07-REV/PAMAS/2026',
        logoImage: 'data:image/jpeg;base64,AAAA',
      }),
    });
    assert.equal(res.status, 200);
    const updated = (await res.json()).company;
    assert.equal(updated.name, 'PT Sinar Digital Nusantara');
    assert.equal(updated.logoImage, 'data:image/jpeg;base64,AAAA');

    res = await fetch(`${url}/api/portal`, { headers: { authorization: `Bearer ${andiToken}` } });
    const snap = await res.json();
    assert.equal(snap.companies.some((c) => c.id === created.id && c.mouNumber === 'MoU-07-REV/PAMAS/2026'), true);
    assert.equal(
      snap.jobs.some(
        (j) =>
          j.companyId === created.id &&
          j.company === 'PT Sinar Digital Nusantara' &&
          j.logoImage === 'data:image/jpeg;base64,AAAA',
      ),
      true,
    );

    // 4. Hapus perusahaan berhasil & hilang dari /api/portal.
    res = await fetch(`${url}/api/companies/${created.id}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${staffToken}` },
    });
    assert.equal(res.status, 200);

    res = await fetch(`${url}/api/portal`, { headers: { authorization: `Bearer ${andiToken}` } });
    const snapAfter = await res.json();
    assert.equal(snapAfter.companies.some((c) => c.id === created.id), false);
  } finally {
    s.close();
  }
});

test('deleteJob menghapus lamaran, bookmark, dan notifikasi terkait agar tidak tertinggal di Lamaran Saya', async () => {
  const { UserStore, DEMO_USERS } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS.map((u) => ({ ...u })) });
  const portal = new PortalDataStore({ seedDemo: true });
  const admin = { id: 'u-admin', role: 'admin', status: 'active' };
  const andi = { id: 'u-andi', role: 'anggota', status: 'active' };

  // Simulasikan ada lamaran + tersimpan untuk job-2, lalu job-2 dihapus oleh admin.
  assert.equal(portal.snapshotFor(andi).applications.some((a) => a.job.id === 'job-2'), true);
  assert.equal(portal.snapshotFor(andi).savedJobIds.includes('job-1'), true);

  portal.deleteJob(admin, 'job-2');
  assert.equal(portal.snapshotFor(andi).applications.some((a) => a.job.id === 'job-2'), false);
  assert.equal(portal.allApplications().some((a) => a.jobId === 'job-2'), false);

  portal.deleteJob(admin, 'job-1');
  assert.equal(portal.snapshotFor(andi).savedJobIds.includes('job-1'), false);
  assert.ok(users);
});

test('backfillLegacyTimestamps mengisi createdAtMs dari id dan komentar pada data lama', async () => {
  const { mkdtempSync, rmSync, writeFileSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { PortalDataStore } = await import('./portal_data_store.mjs');

  const dir = mkdtempSync(join(tmpdir(), 'pamas-ts-'));
  try {
    const file = join(dir, 'portal.json');
    const fourDaysMs = Date.now() - 4 * 24 * 60 * 60 * 1000;
    const commentMs = fourDaysMs + 60_000;
    writeFileSync(
      file,
      JSON.stringify({
        jobs: [{ id: `job-${fourDaysMs}-aa11`, title: 'Dev', postedAgo: 'Baru saja' }],
        companies: [],
        trainings: [],
        posts: [
          {
            id: `post-${fourDaysMs}-bb22`,
            authorId: 'u-1',
            authorName: 'Kevin',
            category: 'pengumuman',
            createdAgo: 'Baru saja',
            content: 'Halo',
            comments: [
              {
                id: `c-${commentMs}-cc33`,
                authorId: 'u-2',
                authorName: 'Sari',
                text: 'Oke',
                createdAgo: '4 hari lalu',
                createdAtMs: commentMs,
              },
            ],
          },
          {
            id: 'legacy-post-tanpa-epoch',
            authorId: 'u-1',
            authorName: 'Kevin',
            category: 'pengumuman',
            createdAgo: 'Baru saja',
            content: 'Tanpa epoch di id',
            comments: [
              {
                id: `c-${commentMs}-dd44`,
                authorId: 'u-2',
                authorName: 'Sari',
                text: 'Komentar lama',
                createdAgo: '4 hari lalu',
                createdAtMs: commentMs,
              },
            ],
          },
        ],
      }),
    );

    const portal = new PortalDataStore({ dataFile: file });
    assert.equal(portal.jobs[0].postedAtMs, fourDaysMs);
    assert.equal(portal.posts[0].createdAtMs, fourDaysMs);
    assert.equal(portal.posts[1].createdAtMs, commentMs);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('gelar akademik: diisi saat daftar, tambahan diajukan anggota & disetujui admin/staff', async () => {
  const { DEMO_USERS, UserStore, publicUserView } = await import('./user_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS });
  const reg = users.registerMember({
    name: 'Rina Siregar',
    email: 'rina@contoh.id',
    whatsapp: '081377770000',
    password: 'SandiRina123',
    degrees: ['S.Kom.', ' s.kom. ', ''],
    pendingDegrees: ['M.M.'],
  });
  assert.deepEqual(reg.user.degrees, ['S.Kom.']);
  assert.deepEqual(reg.user.pendingDegrees, []);

  const rina = () => users.findById(reg.user.id);
  // Anggota tidak bisa menambah gelar langsung, hanya mengajukan.
  let res = users.updateSelf(rina(), { degrees: ['S.Kom.', 'S.E.'], pendingDegrees: ['S.E.', 'S.Kom.'] });
  assert.deepEqual(res.user.degrees, ['S.Kom.']);
  assert.deepEqual(res.user.pendingDegrees, ['S.E.']); // gelar yang sudah sah dibuang
  assert.deepEqual(res.changes.newDegreeRequests, ['S.E.']);

  // Anggota lain tidak bisa menyetujui; staff bisa.
  const andi = users.findById('u-andi');
  assert.equal(users.updateByAdminOrStaff(andi, rina().id, { degrees: ['S.Kom.', 'S.E.'] }).error, 'forbidden');
  const staff = users.findById('u-staff');
  res = users.updateByAdminOrStaff(staff, rina().id, { degrees: ['S.Kom.', 'S.E.'], pendingDegrees: [] });
  assert.deepEqual(res.user.degrees, ['S.Kom.', 'S.E.']);
  assert.deepEqual(res.user.pendingDegrees, []);
  assert.deepEqual(publicUserView(rina()).degrees, ['S.Kom.', 'S.E.']);
});

test('pendaftar belum di-ACC: hanya layar status; staff tolak dengan alasan, pendaftar perbaiki & ajukan ulang', async () => {
  const { UserStore, DEMO_USERS } = await import('./user_store.mjs');
  const { PortalDataStore } = await import('./portal_data_store.mjs');
  const users = new UserStore({ initialUsers: DEMO_USERS.map((u) => ({ ...u })) });
  const portal = new PortalDataStore({});
  portal.jobs = [{ id: 'job-1', title: 'Dev', company: 'X' }];
  const rizkyToken = users.issueSession('u-rizky').token;
  const staffToken = users.issueSession('u-staff').token;
  const server = createApp(CONFIG, { userStore: users, portalStore: portal });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = (method, path, token, body) =>
    fetch(`${base}${path}`, {
      method,
      headers: {
        ...(body ? { 'content-type': 'application/json' } : {}),
        authorization: `Bearer ${token}`,
      },
      body: body ? JSON.stringify(body) : undefined,
    });
  try {
    // Menunggu verifikasi: portal kosong (seperti tamu), fitur lain ditolak.
    let res = await call('GET', '/api/portal', rizkyToken);
    assert.equal(res.status, 200);
    const snap = await res.json();
    assert.deepEqual(snap.jobs, []);
    assert.equal(snap.stats.jobs, 1);
    assert.deepEqual((await (await call('GET', '/api/users', rizkyToken)).json()).users, []);
    res = await call('POST', '/api/posts', rizkyToken, { content: 'Halo' });
    assert.equal(res.status, 403);
    assert.equal((await res.json()).error, 'pending_verification');
    assert.equal((await call('POST', '/api/jobs/job-1/apply', rizkyToken, {})).status, 403);
    assert.equal((await call('GET', '/api/auth/me', rizkyToken)).status, 200);

    // Tolak wajib menyebut data yang kurang/salah.
    res = await call('PATCH', '/api/users/u-rizky', staffToken, { status: 'rejected' });
    assert.equal(res.status, 400);
    assert.equal((await res.json()).error, 'review_reason_required');
    res = await call('PATCH', '/api/users/u-rizky', staffToken, {
      status: 'rejected',
      reviewIssues: ['nik', 'university', 'bukan-kunci'],
      reviewNote: 'NIK kurang 1 digit; nama kampus belum lengkap.',
    });
    assert.equal(res.status, 200);
    let me = (await (await call('GET', '/api/auth/me', rizkyToken)).json()).user;
    assert.equal(me.status, 'rejected');
    assert.deepEqual(me.reviewIssues, ['nik', 'university']);
    assert.match(me.reviewNote, /NIK kurang/);
    // Catatan penolakan tidak ikut ke tampilan publik anggota lain.
    const andiToken = users.issueSession('u-andi').token;
    const seen = (await (await call('GET', '/api/users', andiToken)).json()).users;
    assert.ok(seen.every((u) => u.reviewNote === undefined && u.reviewIssues === undefined));
    // Masih terkunci saat ditolak.
    assert.equal((await call('POST', '/api/posts', rizkyToken, { content: 'Halo' })).status, 403);

    // Pendaftar memperbaiki data terkunci & mengajukan ulang -> kembali menunggu.
    res = await call('PATCH', '/api/me', rizkyToken, {
      nik: '1271000000000001',
      university: 'Universitas Sumatera Utara',
      email: 'ganti@contoh.com',
      resubmit: true,
    });
    assert.equal(res.status, 200);
    me = (await res.json()).user;
    assert.equal(me.status, 'pending');
    assert.equal(me.nik, '1271000000000001');
    assert.equal(me.university, 'Universitas Sumatera Utara');
    assert.equal(me.email, 'rizky.ramadhan@gmail.com'); // email tetap lewat OTP
    assert.deepEqual(me.reviewIssues, []);
    // Staff diberi tahu pengajuan ulang.
    const staffSnap = await (await call('GET', '/api/portal', staffToken)).json();
    assert.ok(staffSnap.notifications.some((n) => /mengajukan ulang/.test(n.message)));

    // Saat menunggu, data terkunci lagi (tidak bisa diubah sendiri).
    me = (await (await call('PATCH', '/api/me', rizkyToken, { nik: '9999999999999999' })).json()).user;
    assert.equal(me.nik, '1271000000000001');

    // Di-ACC staff -> akses penuh.
    assert.equal((await call('PATCH', '/api/users/u-rizky', staffToken, { status: 'active' })).status, 200);
    const full = await (await call('GET', '/api/portal', rizkyToken)).json();
    assert.equal(full.jobs.length, 1);
    // Akun aktif tidak bisa "ditolak" lewat jalur verifikasi.
    res = await call('PATCH', '/api/users/u-rizky', staffToken, {
      status: 'rejected',
      reviewNote: 'x',
    });
    assert.equal(res.status, 400);
  } finally {
    server.close();
  }
});
