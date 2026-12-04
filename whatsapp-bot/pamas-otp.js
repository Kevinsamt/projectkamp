// ============================================================================
//  Plugin bot WhatsApp (BetaBotz / Baileys) — OTP PAMAS
// ============================================================================
//  Cara kerja:
//    Pengguna cukup kirim  PAMAS  ke bot → bot balas "Kode verifikasi PAMAS kamu: 123456"
//    Satu perintah "PAMAS" dipakai untuk semua kebutuhan (masuk, daftar, ganti
//    nomor, kirim ulang) — tidak ada perintah LOGIN, RESET, atau REGISTER.
//    Nomor pengirim berformat @lid otomatis dikonversi ke JID WhatsApp
//    (@s.whatsapp.net) sebelum dikirim ke server PAMAS.
//
//  Pasang: salin file ini ke folder plugins/ bot, isi PENGATURAN di bawah,
//  lalu restart bot. (Bisa juga lewat environment bot: PAMAS_API_BASE_URL,
//  PAMAS_OTP_WEBHOOK_SECRET.)
// ============================================================================

// ---------------------------- PENGATURAN ------------------------------------

// Alamat hosting PAMAS + "/api". Contoh: 'https://pamas.stbhinneka.my.id/api'
const ALAMAT_API_PAMAS =
  process.env.PAMAS_API_BASE_URL || 'ISI_ALAMAT_HOSTING_PAMAS/api';

// Harus SAMA PERSIS dengan WHATSAPP_BOT_WEBHOOK_SECRET di file .env hosting.
const SECRET_WEBHOOK =
  process.env.PAMAS_OTP_WEBHOOK_SECRET || 'ISI_SECRET_DARI_ENV_HOSTING';

// Satu kata kunci untuk semua keperluan OTP WhatsApp.
const PERINTAH_OTP = ['PAMAS'];

// Opsional: petakan manual @lid ke nomor asli jika semua auto-lookup Baileys kosong.
// Contoh: '20590000000074': '6281234567890',
const NOMOR_PENGGANTI = {};

// ----------------------------------------------------------------------------

function configProblem() {
  if (!/^https?:\/\//.test(ALAMAT_API_PAMAS) || ALAMAT_API_PAMAS.includes('ISI_')) {
    return 'ALAMAT_API_PAMAS belum diisi';
  }
  if (SECRET_WEBHOOK.length < 32 || SECRET_WEBHOOK.includes('ISI_')) {
    return 'SECRET_WEBHOOK belum diisi (minimal 32 karakter)';
  }
  return null;
}

const processedMessages = new WeakSet();
const processedMessageIds = new Set();
const recentlyHandledCommands = new Map();

/** Hanya menerima "PAMAS" (awalan . ! # / boleh); tidak ada LOGIN/RESET/REGISTER. */
export function commandFromMessage(text) {
  const command = String(text || '')
    .trim()
    .replace(/^[!#./]+/, '')
    .replace(/[.!]+$/, '')
    .toUpperCase();
  return PERINTAH_OTP.includes(command) ? command : null;
}

export function numberFromJid(jid) {
  const value = String(jid || '').trim();
  if (!value || /@(lid|g\.us|broadcast|newsletter)$/i.test(value)) return null;
  let local = value;
  if (value.includes('@')) {
    if (!/@(s\.whatsapp\.net|c\.us)$/i.test(value)) return null;
    local = value.split('@')[0];
  }
  let digits = local.split(':')[0].replace(/\D/g, '');
  if (digits.startsWith('0')) digits = `62${digits.slice(1)}`;
  return /^\d{10,15}$/.test(digits) ? digits : null;
}

export function jidFromNumber(number) {
  const digits = numberFromJid(number);
  return digits ? `${digits}@s.whatsapp.net` : null;
}

function lidCandidates(jid) {
  const raw = String(jid || '').trim();
  if (!raw) return [];
  const bare = raw.split('@')[0].split(':')[0];
  return [...new Set([raw, `${bare}@lid`, bare].filter(Boolean))];
}

function configuredSenderNumber(jid, overrides = NOMOR_PENGGANTI) {
  for (const key of lidCandidates(jid)) {
    const num = numberFromJid(overrides?.[key]);
    if (num) return num;
  }
  return null;
}

function jidFromContactRecord(record) {
  if (!record || typeof record !== 'object') return null;
  for (const field of [record.jid, record.pn, record.phoneNumber, record.id]) {
    const jid = jidFromNumber(field);
    if (jid) return jid;
  }
  return null;
}

/**
 * Konversi otomatis @lid ke JID WhatsApp (@s.whatsapp.net) memakai metadata pesan,
 * Baileys signalRepository.lidMapping, method bantu conn, daftar kontak, atau onWhatsApp.
 */
export async function convertLidToJid(lidJid, { m, conn, overrides = NOMOR_PENGGANTI } = {}) {
  const overrideNum = configuredSenderNumber(lidJid, overrides);
  if (overrideNum) return `${overrideNum}@s.whatsapp.net`;

  for (const alt of [
    m?.key?.remoteJidAlt,
    m?.key?.participantAlt,
    m?.key?.senderPn,
    m?.key?.participantPn,
    m?.senderPn,
    m?.participantPn,
  ]) {
    const jid = jidFromNumber(alt);
    if (jid) return jid;
  }

  const keys = lidCandidates(lidJid);

  const lidMapping = conn?.signalRepository?.lidMapping;
  if (typeof lidMapping?.getPNForLID === 'function') {
    for (const key of keys) {
      try {
        const pn = await lidMapping.getPNForLID(key);
        const jid = jidFromNumber(pn);
        if (jid) return jid;
      } catch (error) {
        console.error('[PAMAS OTP] Baileys LID lookup failed:', error.message);
      }
    }
  }

  for (const fn of [conn?.lidToJid, conn?.getJidFromLid, conn?.decodeJid]) {
    if (typeof fn !== 'function') continue;
    for (const key of keys) {
      try {
        const resolved = await fn.call(conn, key);
        const jid = jidFromNumber(resolved);
        if (jid) return jid;
      } catch {
        // Lanjut ke sumber berikutnya.
      }
    }
  }

  for (const store of [conn?.contacts, conn?.store?.contacts]) {
    if (!store || typeof store !== 'object') continue;
    for (const key of keys) {
      const jid = jidFromContactRecord(store[key]);
      if (jid) return jid;
    }
  }

  if (typeof conn?.onWhatsApp === 'function') {
    for (const key of keys) {
      try {
        const result = await conn.onWhatsApp(key);
        const list = Array.isArray(result) ? result : [];
        for (const item of list) {
          const jid = jidFromNumber(item?.jid || item?.pn);
          if (jid) return jid;
        }
      } catch {
        // Abaikan jika onWhatsApp tidak mendukung @lid.
      }
    }
  }

  return null;
}

export async function resolveSenderNumber(m, conn, { overrides = NOMOR_PENGGANTI } = {}) {
  const altFields = [
    m?.key?.remoteJidAlt,
    m?.key?.participantAlt,
    m?.key?.senderPn,
    m?.key?.participantPn,
    m?.senderPn,
    m?.participantPn,
  ].filter((v) => typeof v === 'string' && v.length > 0);

  for (const alt of altFields) {
    const number = numberFromJid(alt);
    if (number) return number;
  }

  const jids = [
    m?.sender,
    m?.key?.participant,
    m?.key?.remoteJid,
    m?.chat,
  ].filter((jid) => typeof jid === 'string' && jid.length > 0);

  for (const jid of jids) {
    const override = configuredSenderNumber(jid, overrides);
    if (override) return override;
  }

  const hasLidAddress = jids.some((jid) => /@lid$/i.test(jid));
  for (const jid of jids) {
    if (!/@(s\.whatsapp\.net|c\.us)$/i.test(jid)) continue;
    const number = numberFromJid(jid);
    if (number) return number;
  }

  for (const jid of jids) {
    if (!/@lid$/i.test(jid)) continue;
    const convertedJid = await convertLidToJid(jid, { m, conn, overrides });
    const number = numberFromJid(convertedJid);
    if (number) return number;
  }

  if (!hasLidAddress) {
    for (const jid of jids) {
      const number = numberFromJid(jid);
      if (number) return number;
    }
  }

  return null;
}

function alreadyProcessed(m) {
  if (m && typeof m === 'object') {
    if (processedMessages.has(m)) return true;
    processedMessages.add(m);
  }
  const id = m?.key?.id;
  if (typeof id !== 'string' || id.length === 0) return false;
  if (processedMessageIds.has(id)) return true;
  processedMessageIds.add(id);
  if (processedMessageIds.size > 500) {
    processedMessageIds.delete(processedMessageIds.values().next().value);
  }
  return false;
}

function recentlyHandled(m) {
  const sender = String(m?.sender || m?.key?.remoteJid || m?.chat || '');
  if (!sender) return false;
  const now = Date.now();
  for (const [entry, timestamp] of recentlyHandledCommands) {
    if (now - timestamp > 3000) recentlyHandledCommands.delete(entry);
  }
  const previous = recentlyHandledCommands.get(sender);
  if (previous !== undefined && now - previous <= 1500) return true;
  recentlyHandledCommands.set(sender, now);
  return false;
}

/**
 * Balas pengguna dengan pesan gangguan + kode singkat (aman dibagikan), dan
 * catat penyebab lengkap + cara memperbaiki di console bot.
 */
async function gangguan(m, kode, detail) {
  console.error(`[PAMAS OTP] Gangguan ${kode}: ${detail}`);
  await m.reply(
    `Layanan kode PAMAS sedang gangguan (kode: ${kode}). Coba lagi beberapa saat lagi.`,
  );
  return true;
}

async function relayOtpCommand(m, conn, commandName) {
  if (m.isGroup || m.fromMe) return false;
  if (alreadyProcessed(m)) return true;
  if (recentlyHandled(m)) return true;

  const problem = configProblem();
  if (problem) {
    return gangguan(m, 'PENGATURAN', `Pengaturan plugin belum lengkap: ${problem}. ` +
      'Buka pamas-otp.js, isi bagian PENGATURAN, lalu restart bot.');
  }

  const from = await resolveSenderNumber(m, conn);
  if (!from) {
    console.error('[PAMAS OTP] Nomor pengirim tidak dapat dikenali (gagal konversi LID ke JID).');
    await m.reply(
      'Nomor WhatsApp tidak dapat dikenali. Kirim dari nomor yang kamu pakai di PAMAS.',
    );
    return true;
  }

  const url = `${ALAMAT_API_PAMAS.replace(/\/+$/, '')}/whatsapp/incoming`;
  let response;
  try {
    response = await fetch(url, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-bot-webhook-secret': SECRET_WEBHOOK,
      },
      body: JSON.stringify({ from, text: commandName }),
      signal: AbortSignal.timeout(10_000),
    });
  } catch (error) {
    const code = error.cause?.code || error.name || 'ERROR';
    return gangguan(m, `SAMBUNGAN-${code}`, `Tidak bisa menghubungi ${url} (${error.cause?.message || error.message}). ` +
      'Cek ALAMAT_API_PAMAS: alamat benar, bisa dibuka dari server bot, http/https sesuai, dan server PAMAS sudah Start.');
  }

  if (response.status === 401) {
    return gangguan(m, 'SECRET', 'Server menolak: SECRET_WEBHOOK di plugin TIDAK SAMA dengan ' +
      'WHATSAPP_BOT_WEBHOOK_SECRET di .env hosting. Samakan lalu restart bot & server.');
  }
  if (response.status === 404) {
    return gangguan(m, 'ALAMAT', `Alamat tidak ditemukan: ${url}. ` +
      'ALAMAT_API_PAMAS harus diakhiri "/api", mis. https://pamas.domain.com/api');
  }
  if (!response.ok) {
    return gangguan(m, `HTTP-${response.status}`, `Server membalas HTTP ${response.status} dari ${url}.`);
  }

  let payload;
  try {
    payload = await response.json();
  } catch {
    return gangguan(m, 'BUKAN-JSON', `Balasan dari ${url} bukan JSON — kemungkinan alamat ` +
      'mengarah ke halaman lain (bukan server PAMAS). Cek ALAMAT_API_PAMAS.');
  }
  if (typeof payload.reply !== 'string' || payload.reply.length === 0) {
    return gangguan(m, 'BALASAN-KOSONG', 'Server PAMAS tidak mengirim teks balasan.');
  }

  await m.reply(payload.reply);
  return true;
}

/** Saat plugin dimuat: cek apakah server PAMAS bisa dihubungi dari bot. */
async function cekSambungan() {
  const problem = configProblem();
  if (problem) {
    console.error(`[PAMAS OTP] Belum siap: ${problem}. Isi PENGATURAN di pamas-otp.js.`);
    return;
  }
  const url = `${ALAMAT_API_PAMAS.replace(/\/+$/, '')}/health`;
  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(10_000) });
    const body = await response.json().catch(() => null);
    if (response.ok && body?.ok === true) {
      console.log(`[PAMAS OTP] Tersambung ke ${url}. Kata kunci: PAMAS.`);
    } else {
      console.error(`[PAMAS OTP] ${url} membalas HTTP ${response.status} tapi bukan server ` +
        'PAMAS. Cek ALAMAT_API_PAMAS (harus diakhiri "/api").');
    }
  } catch (error) {
    console.error(`[PAMAS OTP] Tidak bisa menghubungi ${url}: ` +
      `${error.cause?.message || error.message}. Pastikan server PAMAS sudah Start ` +
      'dan alamatnya bisa dibuka dari server bot.');
  }
}
if (!process.env.NODE_TEST_CONTEXT) {
  setTimeout(() => cekSambungan().catch(() => {}), 3000);
}

let handler = async () => false;

handler.before = async (m, { conn }) => {
  const commandName = commandFromMessage(m.text);
  if (!commandName) return;
  return relayOtpCommand(m, conn, commandName);
};

handler.help = [];
handler.tags = ['auth'];
handler.command = false;
handler.limit = false;

export default handler;
