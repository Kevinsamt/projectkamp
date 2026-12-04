// ============================================================================
//  Plugin bot WhatsApp (BetaBotz / Baileys) — OTP PAMAS
// ============================================================================
//  Cara kerja:
//    Pengguna kirim  PAMAS  ke bot  → bot balas "Kode verifikasi PAMAS kamu: 123456"
//    Sama untuk daftar, masuk, ganti nomor, dan kirim ulang kode.
//    Kode itu lalu diketik di aplikasi PAMAS.
//
//  Pasang: salin file ini ke folder plugins/ bot, isi PENGATURAN di bawah,
//  lalu restart bot. (Bisa juga lewat environment bot: PAMAS_API_BASE_URL,
//  PAMAS_OTP_WEBHOOK_SECRET, PAMAS_OTP_COMMANDS.)
//
//  Cek sambungan: saat bot start, console menampilkan "[PAMAS OTP] Tersambung"
//  atau penyebab gagalnya. Bila pengguna dibalas "sedang gangguan (kode: X)",
//  lihat console bot untuk penjelasan kode X.
// ============================================================================

// ---------------------------- PENGATURAN ------------------------------------

// Alamat hosting PAMAS + "/api". Contoh: 'https://pamas.btzcloud.my.id/api'
const ALAMAT_API_PAMAS =
  process.env.PAMAS_API_BASE_URL || 'ISI_ALAMAT_HOSTING_PAMAS/api';

// Harus SAMA PERSIS dengan WHATSAPP_BOT_WEBHOOK_SECRET di file .env hosting.
const SECRET_WEBHOOK =
  process.env.PAMAS_OTP_WEBHOOK_SECRET || 'ISI_SECRET_DARI_ENV_HOSTING';

// Kata yang dikirim pengguna (huruf besar/kecil bebas). Harus sama dengan
// OTP_KEYWORDS di .env hosting.
const PERINTAH_OTP = listFrom(process.env.PAMAS_OTP_COMMANDS, ['PAMAS']);

// Opsional: petakan nomor "From" BetaBotz / JID @lid ke nomor asli pengguna.
// Contoh: '20590000000074': '6281234567890',
const NOMOR_PENGGANTI = {};

// ----------------------------------------------------------------------------

function listFrom(envValue, fallback) {
  const words = String(envValue || '')
    .split(',')
    .map((w) => w.trim().toUpperCase())
    .filter(Boolean);
  return words.length > 0 ? words : fallback;
}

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

/**
 * Perintah PAMAS bila SELURUH pesan hanya kata kunci (awalan . ! # / boleh),
 * agar obrolan biasa seperti "pamas itu apa?" tidak memicu kode.
 */
function commandFromMessage(text) {
  const command = String(text || '')
    .trim()
    .replace(/^[!#./]+/, '')
    .replace(/[.!]+$/, '')
    .toUpperCase();
  return PERINTAH_OTP.includes(command) ? command : null;
}

function numberFromJid(jid) {
  const value = String(jid || '');
  if (/^\d{9,15}$/.test(value)) return value;
  if (!value.endsWith('@s.whatsapp.net')) return null;
  const number = value.split('@')[0].split(':')[0];
  return /^\d{9,15}$/.test(number) ? number : null;
}

function configuredSenderNumber(jid) {
  const overrides = NOMOR_PENGGANTI;
  const value = String(jid || '');
  const bareId = value.split('@')[0].split(':')[0].replace(/\D/g, '');
  return numberFromJid(overrides[value] || overrides[bareId]);
}

async function resolveSenderNumber(m, conn) {
  const jids = [
    m.key?.remoteJidAlt,
    m.key?.participantAlt,
    m.sender,
    m.key?.participant,
    m.key?.remoteJid,
    m.chat,
  ].filter((jid) => typeof jid === 'string' && jid.length > 0);

  for (const jid of jids) {
    const override = configuredSenderNumber(jid);
    if (override) return override;
  }

  const hasLidAddress = jids.some((jid) => jid.endsWith('@lid'));
  for (const jid of jids) {
    if (!jid.endsWith('@s.whatsapp.net')) continue;
    const number = numberFromJid(jid);
    if (number) return number;
  }

  if (!hasLidAddress) {
    for (const jid of jids) {
      const number = numberFromJid(jid);
      if (number) return number;
    }
  }

  const lidMapping = conn?.signalRepository?.lidMapping;
  if (typeof lidMapping?.getPNForLID !== 'function') return null;
  for (const jid of jids) {
    if (!jid.endsWith('@lid')) continue;
    try {
      const number = numberFromJid(await lidMapping.getPNForLID(jid));
      if (number) return number;
    } catch (error) {
      console.error('[PAMAS OTP] Baileys LID lookup failed:', error.message);
    }
  }
  return null;
}

function alreadyProcessed(m) {
  if (m && typeof m === 'object') {
    if (processedMessages.has(m)) return true;
    processedMessages.add(m);
  }
  const id = m.key?.id;
  if (typeof id !== 'string' || id.length === 0) return false;
  if (processedMessageIds.has(id)) return true;
  processedMessageIds.add(id);
  if (processedMessageIds.size > 500) {
    processedMessageIds.delete(processedMessageIds.values().next().value);
  }
  return false;
}

function recentlyHandled(m) {
  const sender = String(m.sender || m.key?.remoteJid || m.chat || '');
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
    console.error('[PAMAS OTP] Nomor pengirim tidak dapat dikenali.');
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
      console.log(`[PAMAS OTP] Tersambung ke ${url}. Kata kunci: ${PERINTAH_OTP.join('/')}.`);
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
setTimeout(() => cekSambungan().catch(() => {}), 3000);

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
