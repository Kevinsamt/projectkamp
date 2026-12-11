// Logika OTP PAMAS (tanpa I/O jaringan) agar mudah dites.
//
// Alur "OTP terbalik" lewat bot WhatsApp:
//   1. Pengguna mengirim PAMAS ke bot (sama untuk daftar, masuk, ganti nomor).
//   2. Plugin bot meneruskan { from, text } ke /api/whatsapp/incoming.
//   3. Server membuat kode untuk nomor pengirim dan membalas teks berisi kode.
//   4. Aplikasi memverifikasi { phone, code } ke /api/otp/verify.
//
// Karena kode dikirim ke nomor pengirim pesan, verifikasi membuktikan
// pengguna benar-benar memegang nomor WhatsApp tersebut.

import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';

export const DEFAULTS = {
  codeLength: 6,
  ttlMs: 5 * 60 * 1000,
  maxAttempts: 5,
  // Batas permintaan kode per nomor.
  issueCooldownMs: 30 * 1000,
  issueWindowMs: 15 * 60 * 1000,
  maxIssuesPerWindow: 5,
};

/**
 * 08xx / +628xx / 628xx / 628xx:device@s.whatsapp.net → 628xx.
 * Menolak @lid, @g.us, @broadcast, @newsletter dan mengembalikan null bila tidak valid.
 */
export function normalizePhone(input) {
  const raw = String(input ?? '').trim();
  if (!raw || /@(lid|g\.us|broadcast|newsletter)$/i.test(raw)) return null;
  let local = raw;
  if (raw.includes('@')) {
    if (!/@(s\.whatsapp\.net|c\.us)$/i.test(raw)) return null;
    local = raw.split('@')[0];
  }
  let digits = local.split(':')[0].replace(/\D/g, '');
  if (digits.startsWith('0')) digits = `62${digits.slice(1)}`;
  return /^\d{10,15}$/.test(digits) ? digits : null;
}

export function maskPhone(phone) {
  if (phone.length <= 6) return phone;
  return `${phone.slice(0, 4)}${'•'.repeat(phone.length - 7)}${phone.slice(-3)}`;
}

export class OtpStore {
  /**
   * @param {{ secret: string, now?: () => number, random?: (max: number) => number }} options
   *   `secret` dipakai untuk HMAC kode; kode tidak pernah disimpan polos.
   */
  constructor({ secret, now = () => Date.now(), random, config = {} }) {
    if (!secret || secret.length < 16) {
      throw new Error('OtpStore membutuhkan secret minimal 16 karakter');
    }
    this.secret = secret;
    this.now = now;
    this.random = random ?? ((max) => randomInt(max));
    this.config = { ...DEFAULTS, ...config };
    /** @type {Map<string, {hash: Buffer, expiresAt: number, attempts: number}>} */
    this.pending = new Map();
    /** @type {Map<string, number[]>} */
    this.issued = new Map();
  }

  #hash(phone, code) {
    return createHmac('sha256', this.secret).update(`${phone}:${code}`).digest();
  }

  #cleanup() {
    const now = this.now();
    for (const [phone, entry] of this.pending) {
      if (entry.expiresAt <= now) this.pending.delete(phone);
    }
    for (const [phone, times] of this.issued) {
      const recent = times.filter((t) => now - t < this.config.issueWindowMs);
      if (recent.length === 0) this.issued.delete(phone);
      else this.issued.set(phone, recent);
    }
  }

  /**
   * Buat kode baru untuk nomor. Kode lama untuk nomor yang sama gugur.
   * @returns {{ ok: true, code: string, expiresAt: number }
   *   | { ok: false, reason: 'invalid_phone' | 'cooldown' | 'rate_limited', retryAfterMs?: number }}
   */
  issue(rawPhone) {
    const phone = normalizePhone(rawPhone);
    if (!phone) return { ok: false, reason: 'invalid_phone' };
    this.#cleanup();
    const now = this.now();
    const times = this.issued.get(phone) ?? [];
    const last = times.at(-1);
    if (last !== undefined && now - last < this.config.issueCooldownMs) {
      return {
        ok: false,
        reason: 'cooldown',
        retryAfterMs: this.config.issueCooldownMs - (now - last),
      };
    }
    if (times.length >= this.config.maxIssuesPerWindow) {
      return {
        ok: false,
        reason: 'rate_limited',
        retryAfterMs: this.config.issueWindowMs - (now - times[0]),
      };
    }
    const code = String(this.random(10 ** this.config.codeLength)).padStart(
      this.config.codeLength,
      '0',
    );
    const expiresAt = now + this.config.ttlMs;
    this.pending.set(phone, {
      hash: this.#hash(phone, code),
      expiresAt,
      attempts: 0,
    });
    this.issued.set(phone, [...times, now]);
    return { ok: true, phone, code, expiresAt };
  }

  /**
   * @returns {'success' | 'invalid' | 'expired' | 'too_many_attempts' | 'invalid_phone'}
   *   'expired' juga dipakai bila tidak ada kode aktif untuk nomor tsb.
   */
  verify(rawPhone, rawCode) {
    const phone = normalizePhone(rawPhone);
    if (!phone) return 'invalid_phone';
    const entry = this.pending.get(phone);
    if (!entry) return 'expired';
    if (entry.expiresAt <= this.now()) {
      this.pending.delete(phone);
      return 'expired';
    }
    if (entry.attempts >= this.config.maxAttempts) {
      this.pending.delete(phone);
      return 'too_many_attempts';
    }
    entry.attempts += 1;
    const code = String(rawCode ?? '').trim();
    if (!/^\d+$/.test(code)) return 'invalid';
    const ok = timingSafeEqual(entry.hash, this.#hash(phone, code));
    if (!ok) return 'invalid';
    this.pending.delete(phone); // sekali pakai
    return 'success';
  }
}

/** Bandingkan secret tanpa membocorkan panjang/isi lewat waktu respons. */
export function secretsMatch(provided, expected) {
  const a = createHmac('sha256', 'pamas').update(String(provided ?? '')).digest();
  const b = createHmac('sha256', 'pamas').update(String(expected ?? '')).digest();
  return timingSafeEqual(a, b);
}

/** Ambil kata pertama pesan sebagai perintah: ".pamas" → "PAMAS". */
export function commandOf(text) {
  return String(text ?? '')
    .trim()
    .replace(/^[!#./]+/, '')
    .split(/\s+/, 1)[0]
    .toUpperCase();
}

/**
 * Teks balasan bot untuk pesan masuk. Satu kata kunci (bawaan "PAMAS")
 * dipakai untuk daftar, masuk, maupun ganti nomor: kodenya terikat ke nomor
 * pengirim, jadi aplikasi tidak perlu tahu tujuannya.
 */
export function botReply(store, { from, text }, { keywords, ttlMinutes }) {
  if (!keywords.includes(commandOf(text))) {
    return `Kirim *${keywords[0]}* untuk mendapatkan kode verifikasi PAMAS.`;
  }
  const result = store.issue(from);
  if (!result.ok) {
    if (result.reason === 'invalid_phone') {
      return 'Nomor WhatsApp tidak dapat dikenali. Coba lagi dari nomor yang kamu pakai di PAMAS.';
    }
    const seconds = Math.ceil((result.retryAfterMs ?? 0) / 1000);
    return result.reason === 'cooldown'
      ? `Tunggu ${seconds} detik sebelum meminta kode baru.`
      : `Terlalu banyak permintaan kode. Coba lagi dalam ${Math.ceil(seconds / 60)} menit.`;
  }
  return (
    `Kode verifikasi PAMAS kamu: *${result.code}*\n` +
    `Masukkan kode ini di aplikasi PAMAS. Berlaku ${ttlMinutes} menit.\n` +
    'Jangan berikan kode ini kepada siapa pun, termasuk yang mengaku dari PAMAS.'
  );
}
