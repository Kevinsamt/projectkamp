// Plugin bot WhatsApp (BetaBotz / Baileys) untuk OTP PAMAS.
// Diadaptasi dari plugin marketingstb-otp.js — strukturnya sama, tapi
// memakai kata kunci sendiri ("PAMAS") agar tidak bentrok bila satu bot juga
// menjalankan plugin MarketingSTB (yang memakai LOGIN/RESET).
//
// Pasang: salin file ini ke folder plugins/ bot, lalu set environment bot:
//   PAMAS_API_BASE_URL=https://domain-pamas.kamu/api
//   PAMAS_OTP_WEBHOOK_SECRET=<sama persis dengan WHATSAPP_BOT_WEBHOOK_SECRET di server>
//   PAMAS_OTP_KEYWORD=PAMAS   (opsional, harus sama dengan OTP_KEYWORD server)

const pamasOtpConfig = {
  apiBaseUrl: process.env.PAMAS_API_BASE_URL || '',
  webhookSecret: process.env.PAMAS_OTP_WEBHOOK_SECRET || '',
  keyword: String(process.env.PAMAS_OTP_KEYWORD || 'PAMAS').toUpperCase(),
  senderPhoneOverrides: {
    // Petakan nomor "From" BetaBotz / JID @lid ke nomor terdaftar.
    // Contoh: '20590000000074': '6281234567890',
  },
};

const processedMessages = new WeakSet();
const processedMessageIds = new Set();
const recentlyHandledCommands = new Map();

function commandFromMessage(text) {
  const command = String(text || '')
    .trim()
    .replace(/^[!#./]+/, '')
    .split(/\s+/, 1)[0]
    .toUpperCase();
  return command === pamasOtpConfig.keyword ? command : null;
}

function numberFromJid(jid) {
  const value = String(jid || '');
  if (/^\d{9,15}$/.test(value)) return value;
  if (!value.endsWith('@s.whatsapp.net')) return null;
  const number = value.split('@')[0].split(':')[0];
  return /^\d{9,15}$/.test(number) ? number : null;
}

function configuredSenderNumber(jid) {
  const overrides = pamasOtpConfig.senderPhoneOverrides;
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

async function relayOtpCommand(m, conn, commandName) {
  if (m.isGroup || m.fromMe) return false;
  if (alreadyProcessed(m)) return true;
  if (recentlyHandled(m)) return true;

  const { apiBaseUrl, webhookSecret } = pamasOtpConfig;
  if (!apiBaseUrl || webhookSecret.length < 32) {
    console.error('[PAMAS OTP] Konfigurasi plugin belum lengkap.');
    await m.reply('Maaf, layanan kode PAMAS sedang tidak tersedia. Coba lagi nanti.');
    return true;
  }

  const from = await resolveSenderNumber(m, conn);
  if (!from) {
    console.error('[PAMAS OTP] Nomor pengirim tidak dapat dikenali.');
    await m.reply(
      'Nomor WhatsApp tidak dapat dikenali. Kirim dari nomor yang kamu pakai di PAMAS.',
    );
    return true;
  }

  let response;
  try {
    response = await fetch(`${apiBaseUrl.replace(/\/+$/, '')}/whatsapp/incoming`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-bot-webhook-secret': webhookSecret,
      },
      body: JSON.stringify({ from, text: commandName }),
    });
  } catch (error) {
    console.error('[PAMAS OTP] Gagal terhubung ke server:', error.message);
    await m.reply('Layanan kode PAMAS sedang gangguan. Coba lagi beberapa saat lagi.');
    return true;
  }

  if (!response.ok) {
    console.error(`[PAMAS OTP] Server membalas HTTP ${response.status}.`);
    await m.reply('Layanan kode PAMAS sedang gangguan. Coba lagi beberapa saat lagi.');
    return true;
  }

  let payload;
  try {
    payload = await response.json();
  } catch {
    console.error('[PAMAS OTP] Respons server bukan JSON.');
    await m.reply('Layanan kode PAMAS belum bisa memproses permintaanmu. Coba lagi nanti.');
    return true;
  }
  if (typeof payload.reply !== 'string' || payload.reply.length === 0) {
    throw new Error('Respons server PAMAS tidak berisi reply');
  }

  await m.reply(payload.reply);
  return true;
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
