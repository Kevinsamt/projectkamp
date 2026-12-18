// Penyimpanan persisten akun, sesi, dan role PAMAS berbasis file JSON.
// Tanpa dependency eksternal; menulis secara atomik ke disk saat ada perubahan.

import { createHash, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { normalizePhone } from './otp_core.mjs';

export const VALID_ROLES = new Set(['anggota', 'staff', 'admin']);
export const VALID_STATUSES = new Set(['pending', 'rejected', 'active', 'restricted', 'banned']);

/**
 * Bagian data pendaftaran yang bisa ditandai staff "kurang / salah" saat
 * menolak pendaftaran. Pendaftar melihat daftarnya, memperbaiki, lalu
 * mengajukan ulang.
 */
export const REVIEW_ISSUE_KEYS = [
  'name',
  'gender',
  'birth',
  'nik',
  'city',
  'university',
  'educationLevel',
  'major',
  'graduationYear',
  'degrees',
];

export function sanitizeReviewIssues(raw) {
  if (!Array.isArray(raw)) return [];
  return [...new Set(raw.map((k) => String(k)).filter((k) => REVIEW_ISSUE_KEYS.includes(k)))];
}

/** Anggota yang belum di-ACC staff (menunggu / ditolak) belum boleh masuk portal. */
export function isAwaitingVerification(user) {
  return Boolean(
    user && user.role === 'anggota' && (user.status === 'pending' || user.status === 'rejected'),
  );
}
export const DEFAULT_DEMO_PASSWORD = 'pamas123';

/**
 * Masa berlaku sesi login. Web: 24 jam, lalu wajib login ulang (keamanan).
 * Aplikasi HP: tidak kedaluwarsa sampai pengguna menekan Keluar, supaya
 * notifikasi push tetap sampai.
 */
export const WEB_SESSION_MS = 24 * 60 * 60 * 1000;

/** Panjang minimal kata sandi akun (daftar, reset, ganti, dibuat admin). */
export const MIN_PASSWORD_LENGTH = 8;

function validPassword(password) {
  return (
    typeof password === 'string' &&
    password.length >= MIN_PASSWORD_LENGTH &&
    password.length <= 256
  );
}

/** Token sesi hanya disimpan sebagai hash di disk. */
function hashToken(token) {
  return createHash('sha256').update(String(token)).digest('hex');
}

export function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const hash = scryptSync(String(password), salt, 64).toString('hex');
  return `scrypt:${salt}:${hash}`;
}

export function verifyPassword(password, storedHash) {
  if (typeof storedHash !== 'string' || !storedHash.startsWith('scrypt:')) return false;
  const parts = storedHash.split(':');
  if (parts.length !== 3) return false;
  const [, salt, hexHash] = parts;
  if (!salt || !hexHash) return false;
  try {
    const expected = Buffer.from(hexHash, 'hex');
    const actual = scryptSync(String(password), salt, 64);
    return expected.length === actual.length && timingSafeEqual(expected, actual);
  } catch {
    return false;
  }
}

const VALID_DOC_KINDS = new Set(['cv', 'portfolio', 'certificate']);
const MAX_DOCS_PER_USER = 10;
const MAX_DOC_DATA_CHARS = 2_100_000;

function sanitizeDocuments(rawList, previousList = []) {
  if (!Array.isArray(rawList)) return [];
  const prevById = new Map(
    (Array.isArray(previousList) ? previousList : [])
      .filter((d) => d && typeof d.id === 'string')
      .map((d) => [d.id, d]),
  );
  const out = [];
  for (const item of rawList.slice(0, MAX_DOCS_PER_USER)) {
    if (!item || typeof item !== 'object') continue;
    const id = sanitizeString(item.id, 80) || `doc-${Date.now()}-${randomBytes(2).toString('hex')}`;
    const kind = VALID_DOC_KINDS.has(item.kind) ? item.kind : 'cv';
    const title = sanitizeString(item.title, 120);
    const fileName = sanitizeString(item.fileName, 140);
    const mimeType = sanitizeString(item.mimeType, 100);
    const rawUrl = sanitizeString(item.url, 400);
    const url = /^https?:\/\//i.test(rawUrl) ? rawUrl : '';
    const uploadedAt = sanitizeString(item.uploadedAt, 40);
    let data = typeof item.data === 'string' ? item.data.trim() : '';
    if (!data && item.hasData !== false) {
      const prev = prevById.get(id);
      if (prev && typeof prev.data === 'string') data = prev.data;
    }
    if (data.length > MAX_DOC_DATA_CHARS) {
      data = '';
    }
    const rawSize = Number(item.sizeBytes);
    const sizeBytes = Number.isFinite(rawSize) && rawSize > 0
      ? Math.min(Math.trunc(rawSize), 1_600_000)
      : (data ? Math.trunc((data.length * 3) / 4) : 0);
    if (!title && !fileName && !url) continue;
    if (!url && !data && !fileName) continue;
    out.push({
      id,
      kind,
      title: title || fileName || 'Dokumen',
      ...(fileName ? { fileName } : {}),
      ...(mimeType ? { mimeType } : {}),
      ...(sizeBytes > 0 ? { sizeBytes } : {}),
      ...(url ? { url } : {}),
      ...(uploadedAt ? { uploadedAt } : {}),
      ...(data ? { data } : {}),
    });
  }
  return out;
}

function documentMetaList(docs) {
  if (!Array.isArray(docs) || docs.length === 0) return undefined;
  return docs.map((d) => ({
    id: d.id,
    kind: d.kind,
    title: d.title,
    ...(d.fileName ? { fileName: d.fileName } : {}),
    ...(d.mimeType ? { mimeType: d.mimeType } : {}),
    ...(d.sizeBytes ? { sizeBytes: d.sizeBytes } : {}),
    ...(d.url ? { url: d.url } : {}),
    ...(d.uploadedAt ? { uploadedAt: d.uploadedAt } : {}),
    ...(d.data ? { hasData: true } : {}),
  }));
}

export function safeUserView(user) {
  if (!user) return null;
  const copy = { ...user };
  delete copy.passwordHash;
  const docs = documentMetaList(user.documents);
  if (docs) copy.documents = docs;
  else delete copy.documents;
  return copy;
}

export const DEMO_USERS = [
  {
    id: 'u-admin',
    name: 'Admin PAMAS',
    email: 'admin.pamas@gmail.com',
    whatsapp: '6281200000001',
    role: 'admin',
    status: 'active',
    university: '',
    city: '',
    educationLevel: '',
    major: '',
    graduationYear: '',
    experience: '',
    skills: '',
    workPreference: '',
    summary: '',
    notifyLikes: true,
    notifyComments: true,
    showInSearch: true,
  },
  {
    id: 'u-staff',
    name: 'Nadia Putri',
    email: 'nadia.staff@gmail.com',
    whatsapp: '6281200000002',
    role: 'staff',
    status: 'active',
    university: '',
    city: '',
    educationLevel: '',
    major: '',
    graduationYear: '',
    experience: '',
    skills: '',
    workPreference: '',
    summary: '',
    notifyLikes: true,
    notifyComments: true,
    showInSearch: true,
  },
  {
    id: 'u-andi',
    name: 'Andi Pratama',
    email: 'andi@example.com',
    whatsapp: '6281234567890',
    role: 'anggota',
    status: 'active',
    university: 'Universitas Sumatera Utara',
    gender: 'lakiLaki',
    birthPlace: 'Medan',
    birthDate: '2002-05-14T00:00:00.000',
    city: 'Medan',
    educationLevel: 'S1',
    major: 'Teknik Informatika',
    studyStatus: 'sudahTamat',
    graduationYear: '2024',
    experience: '',
    skills: 'Flutter, Digital marketing, Meta Ads, analisis data',
    workPreference: 'Medan / Remote · Full-time',
    summary: 'Developer junior yang tertarik pada produk digital.',
    notifyLikes: true,
    notifyComments: true,
    showInSearch: true,
  },
  {
    id: 'u-sari',
    name: 'Sari Lubis',
    email: 'sari.lubis@gmail.com',
    whatsapp: '6281298765432',
    role: 'anggota',
    status: 'active',
    university: 'Universitas Negeri Medan',
    gender: 'perempuan',
    city: 'Medan',
    educationLevel: 'S1',
    major: 'Manajemen',
    graduationYear: '',
    experience: '',
    skills: 'Microsoft Excel, administrasi, arsip digital',
    workPreference: 'Medan · Management Trainee',
    summary: '',
    notifyLikes: true,
    notifyComments: true,
    showInSearch: true,
  },
  {
    id: 'u-rizky',
    name: 'Rizky Ramadhan',
    email: 'rizky.ramadhan@gmail.com',
    whatsapp: '6281377788899',
    role: 'anggota',
    status: 'pending',
    university: 'Universitas HKBP Nommensen',
    gender: 'lakiLaki',
    birthPlace: 'Deli Serdang',
    birthDate: '2003-08-20T00:00:00.000',
    city: 'Deli Serdang',
    educationLevel: 'D3',
    major: 'Akuntansi',
    studyStatus: 'sudahTamat',
    graduationYear: '2025',
    experience: '',
    skills: 'Pembukuan, Microsoft Excel',
    workPreference: 'Deli Serdang, Sumatera Utara',
    summary: 'Baru lulus, mencari posisi staff keuangan.',
    notifyLikes: true,
    notifyComments: true,
    showInSearch: true,
  },
];

// Produksi mulai bersih tanpa akun dummy; demo hanya dipakai oleh unit test.
export const DEFAULT_USERS = [];

const LEGACY_DUMMY_USERS = [
  ['u-rizky', 'rizky@example.com'],
  ['u-maya', 'maya@example.com'],
  ['u-dinda', 'dinda@example.com'],
  ['u-putra', 'putra@example.com'],
];

const DUMMY_USER_EMAILS = new Map();
for (const u of DEMO_USERS) {
  const email = String(u.email || '').toLowerCase();
  if (!DUMMY_USER_EMAILS.has(u.id)) DUMMY_USER_EMAILS.set(u.id, new Set());
  if (email) DUMMY_USER_EMAILS.get(u.id).add(email);
}
for (const [id, email] of LEGACY_DUMMY_USERS) {
  if (!DUMMY_USER_EMAILS.has(id)) DUMMY_USER_EMAILS.set(id, new Set());
  DUMMY_USER_EMAILS.get(id).add(email);
}

function isDummyDemoUser(user) {
  const expectedEmails = DUMMY_USER_EMAILS.get(user?.id);
  const actualEmail = String(user?.email || '').toLowerCase();
  return Boolean(expectedEmails && expectedEmails.has(actualEmail));
}

function sanitizeString(value, maxLen = 400) {
  return String(value ?? '').trim().slice(0, maxLen);
}

/** Daftar gelar akademik: teks pendek, unik (abaikan huruf besar/kecil). */
export function sanitizeDegrees(raw, limit = 8) {
  if (!Array.isArray(raw)) return [];
  const out = [];
  for (const item of raw) {
    const degree = sanitizeString(item, 30).replace(/\s+/g, ' ');
    if (!degree) continue;
    if (out.some((d) => d.toLowerCase() === degree.toLowerCase())) continue;
    out.push(degree);
    if (out.length >= limit) break;
  }
  return out;
}

function normalizeStudyStatus(raw) {
  const s = sanitizeString(raw, 30);
  if (s === 'sedangKuliah' || s === 'sedang_kuliah') return 'sedangKuliah';
  if (s === 'sudahTamat' || s === 'sudah_tamat') return 'sudahTamat';
  return '';
}

/**
 * Cek kelengkapan identitas & pendidikan anggota: selama belum lengkap,
 * anggota boleh melengkapinya lewat profil. Setelah lengkap, dikunci agar
 * hanya staff/admin yang dapat mengubahnya.
 */
export function isProfileComplete(user) {
  if (!user) return false;
  const hasIdentity =
    Boolean(sanitizeString(user.name, 120)) &&
    Boolean(sanitizeString(user.email, 160)) &&
    (user.gender === 'lakiLaki' || user.gender === 'perempuan') &&
    Boolean(sanitizeString(user.birthPlace, 100)) &&
    Boolean(sanitizeString(user.birthDate, 40)) &&
    Boolean(sanitizeString(user.city, 100));
  const hasEducation =
    Boolean(sanitizeString(user.educationLevel, 30)) &&
    Boolean(sanitizeString(user.university, 140)) &&
    Boolean(sanitizeString(user.major, 120));
  const gradYear = sanitizeString(user.graduationYear, 10);
  const status = normalizeStudyStatus(user.studyStatus) || (gradYear ? 'sudahTamat' : '');
  const hasStudyInfo = status === 'sedangKuliah' || (status === 'sudahTamat' && Boolean(gradYear));
  return hasIdentity && hasEducation && hasStudyInfo;
}

/**
 * Data profil yang terkunci bagi anggota setelah profil lengkap: hanya
 * staff/admin yang boleh mengubahnya. Anggota sendiri cuma bisa ganti kata
 * sandi & nomor WhatsApp (plus foto dan data karier untuk CV), serta
 * mengajukan gelar baru.
 */
const MEMBER_LOCKED_FIELDS = [
  'name',
  'email',
  'gender',
  'birthPlace',
  'birthDate',
  'city',
  'nik',
  'university',
  'educationLevel',
  'major',
  'studyStatus',
  'graduationYear',
  'degrees',
];

export function sanitizeUserRecord(raw, fallbackRole = 'anggota', fallbackStatus = 'pending') {
  const role = VALID_ROLES.has(raw.role) ? raw.role : fallbackRole;
  const status = VALID_STATUSES.has(raw.status) ? raw.status : fallbackStatus;
  const phone = normalizePhone(raw.whatsapp) ?? sanitizeString(raw.whatsapp, 30);
  const record = {
    id: sanitizeString(raw.id, 80) || `u-${Date.now()}-${randomBytes(3).toString('hex')}`,
    name: sanitizeString(raw.name, 120),
    email: sanitizeString(raw.email, 160).toLowerCase(),
    whatsapp: phone,
    role,
    status,
    university: sanitizeString(raw.university, 140),
    city: sanitizeString(raw.city, 100),
    // NIK (KTP): hanya angka, maksimal 16 digit. Dipakai staff untuk
    // memverifikasi keanggotaan PAMAS; tidak pernah ikut di publicUserView /
    // anonymousUserView sehingga tak bocor ke anggota lain / publik.
    nik: String(raw.nik ?? '').replace(/\D/g, '').slice(0, 16),
    // Foto profil (base64 terkompres di klien). Dibatasi ~300KB.
    avatarData:
      typeof raw.avatarData === 'string' ? raw.avatarData.slice(0, 400_000) : '',
    educationLevel: sanitizeString(raw.educationLevel, 30),
    major: sanitizeString(raw.major, 120),
    ...(normalizeStudyStatus(raw.studyStatus)
      ? { studyStatus: normalizeStudyStatus(raw.studyStatus) }
      : {}),
    graduationYear: sanitizeString(raw.graduationYear, 10),
    experience: sanitizeString(raw.experience, 600),
    skills: sanitizeString(raw.skills, 250),
    workPreference: sanitizeString(raw.workPreference, 120),
    summary: sanitizeString(raw.summary, 400),
    notifyLikes: raw.notifyLikes !== false,
    notifyComments: raw.notifyComments !== false,
    showInSearch: raw.showInSearch !== false,
    degrees: sanitizeDegrees(raw.degrees),
    pendingDegrees: [],
    // Catatan staff saat menolak pendaftaran (hanya terlihat pemilik & staff).
    reviewIssues: status === 'rejected' ? sanitizeReviewIssues(raw.reviewIssues) : [],
    reviewNote: status === 'rejected' ? sanitizeString(raw.reviewNote, 600) : '',
  };
  // Pengajuan gelar: maksimal 5 dan tidak boleh sama dengan gelar yang sah.
  record.pendingDegrees = sanitizeDegrees(raw.pendingDegrees, 5).filter(
    (d) => !record.degrees.some((x) => x.toLowerCase() === d.toLowerCase()),
  );
  if (raw.gender === 'lakiLaki' || raw.gender === 'perempuan') {
    record.gender = raw.gender;
  }
  if (raw.birthPlace) record.birthPlace = sanitizeString(raw.birthPlace, 100);
  if (raw.birthDate) record.birthDate = sanitizeString(raw.birthDate, 40);
  if (Array.isArray(raw.portfolio)) {
    record.portfolio = raw.portfolio
      .filter((it) => it && typeof it === 'object')
      .slice(0, 20)
      .map((it) => ({
        title: sanitizeString(it.title, 120),
        url: sanitizeString(it.url, 300),
      }))
      .filter((it) => it.title || it.url);
  }
  if (Array.isArray(raw.experiences)) {
    record.experiences = raw.experiences
      .filter((it) => it && typeof it === 'object')
      .slice(0, 20)
      .map((it) => ({
        category: sanitizeString(it.category || 'Kerja', 40) || 'Kerja',
        role: sanitizeString(it.role, 120),
        organization: sanitizeString(it.organization, 140),
        period: sanitizeString(it.period, 80),
        description: sanitizeString(it.description, 1200),
      }))
      .filter((it) => it.role || it.organization || it.description);
  }
  if (Array.isArray(raw.documents) && raw.documents.length > 0) {
    const docs = sanitizeDocuments(raw.documents);
    if (docs.length > 0) record.documents = docs;
  }
  if (typeof raw.passwordHash === 'string' && raw.passwordHash.startsWith('scrypt:')) {
    record.passwordHash = raw.passwordHash;
  }
  return record;
}

/**
 * Tampilan untuk pengunjung yang BELUM login: hanya kartu dasar, agar nama
 * penulis postingan tetap tampil tanpa membocorkan CV lengkap anggota ke
 * publik (bisa di-scrape tanpa akun). CV lengkap butuh login.
 */
export function anonymousUserView(user) {
  return {
    id: user.id,
    name: user.name,
    role: user.role,
    status: user.status,
    university: user.university || '',
    showInSearch: user.showInSearch !== false,
  };
}

export function publicUserView(user) {
  const view = {
    id: user.id,
    name: user.name,
    role: user.role,
    status: user.status,
    university: user.university || '',
    avatarData: user.avatarData || '',
    city: user.city || '',
    educationLevel: user.educationLevel || '',
    major: user.major || '',
    ...(user.studyStatus ? { studyStatus: user.studyStatus } : {}),
    graduationYear: user.graduationYear || '',
    experience: user.experience || '',
    experiences: Array.isArray(user.experiences) ? user.experiences : [],
    skills: user.skills || '',
    workPreference: user.workPreference || '',
    summary: user.summary || '',
    portfolio: Array.isArray(user.portfolio) ? user.portfolio : [],
    showInSearch: user.showInSearch !== false,
    degrees: Array.isArray(user.degrees) ? user.degrees : [],
  };
  const docs = documentMetaList(user.documents);
  if (docs) view.documents = docs;
  return view;
}

export class UserStore {
  constructor({
    dataFile = '',
    initialUsers = DEFAULT_USERS,
    env = null,
    now = () => Date.now(),
  } = {}) {
    this.dataFile = dataFile;
    this.now = now;
    this.users = [];
    // hash token -> { userId, client: 'web' | 'app', expiresAt: ms | null }
    this.sessions = new Map();
    this.otpProofs = new Map(); // proof -> { phone, expiresAt }
    this._loadSessions();
    this._load(initialUsers);
    if (env) this.syncEnvAccounts(env);
  }

  /** Sinkronkan akun ADMIN_1..ADMIN_6 dari .env ke portal satu pintu (role admin). */
  syncEnvAccounts(env = process.env) {
    let changed = false;
    for (let i = 1; i <= 6; i += 1) {
      const email = sanitizeString(env[`ADMIN_${i}_EMAIL`], 160).toLowerCase();
      const password = typeof env[`ADMIN_${i}_PASSWORD`] === 'string' ? env[`ADMIN_${i}_PASSWORD`] : '';
      if (!email || !password) continue;
      const phone = normalizePhone(env[`ADMIN_${i}_WHATSAPP`]) ?? '';
      const rawName = sanitizeString(env[`ADMIN_${i}_NAME`], 120);
      const displayName = rawName || email.split('@')[0] || `Admin ${i}`;

      const idx = this.users.findIndex((u) => u.email.toLowerCase() === email);
      if (idx >= 0) {
        const cur = this.users[idx];
        // Jangan timpa passwordHash atau nomor WA yang sudah ada bila admin
        // sudah mengganti/mereset kata sandinya lewat aplikasi; hanya isi saat kosong.
        const hasValidHash =
          typeof cur.passwordHash === 'string' && cur.passwordHash.startsWith('scrypt:');
        const needsHash = !hasValidHash;
        const nextWa = cur.whatsapp || phone;
        if (cur.role !== 'admin' || cur.status !== 'active' || needsHash || nextWa !== cur.whatsapp) {
          this.users[idx] = {
            ...cur,
            role: 'admin',
            status: 'active',
            whatsapp: nextWa,
            passwordHash: needsHash ? hashPassword(password) : cur.passwordHash,
          };
          changed = true;
        }
      } else {
        this.users.push(
          sanitizeUserRecord(
            {
              id: `u-env-admin-${i}`,
              name: displayName,
              email,
              whatsapp: phone,
              role: 'admin',
              status: 'active',
              passwordHash: hashPassword(password),
            },
            'admin',
            'active',
          ),
        );
        changed = true;
      }
    }
    if (changed) this._save();
  }

  _load(initialUsers) {
    const demoIds = new Set(DEMO_USERS.map((u) => u.id));
    const stripDummy = initialUsers.length === 0;
    if (this.dataFile && existsSync(this.dataFile)) {
      try {
        const parsed = JSON.parse(readFileSync(this.dataFile, 'utf8'));
        if (Array.isArray(parsed.users)) {
          let changed = false;
          const loaded = [];
          for (const raw of parsed.users) {
            const record = sanitizeUserRecord(raw, 'anggota', 'active');
            if (stripDummy && isDummyDemoUser(record)) {
              changed = true;
              continue;
            }
            if (!record.passwordHash && demoIds.has(record.id)) {
              record.passwordHash = hashPassword(DEFAULT_DEMO_PASSWORD);
              changed = true;
            }
            loaded.push(record);
          }
          if (loaded.length > 0 || stripDummy) {
            this.users = loaded;
            if (changed) this._save();
            return;
          }
        }
      } catch {
        // Jika file rusak, fallback ke seed default.
      }
    }
    this.users = initialUsers.map((u) => {
      const record = sanitizeUserRecord(u, u.role, u.status);
      if (!record.passwordHash && demoIds.has(record.id)) {
        record.passwordHash = hashPassword(DEFAULT_DEMO_PASSWORD);
      }
      return record;
    });
    this._save();
  }

  /** Sesi tersimpan di file yang sama dengan akun, agar tetap ada setelah restart. */
  _loadSessions() {
    if (!this.dataFile || !existsSync(this.dataFile)) return;
    try {
      const parsed = JSON.parse(readFileSync(this.dataFile, 'utf8'));
      for (const raw of Array.isArray(parsed.sessions) ? parsed.sessions : []) {
        if (typeof raw?.tokenHash !== 'string' || typeof raw.userId !== 'string') continue;
        const expiresAt = typeof raw.expiresAt === 'number' ? raw.expiresAt : null;
        if (expiresAt !== null && expiresAt <= this.now()) continue;
        this.sessions.set(raw.tokenHash, {
          userId: raw.userId,
          client: raw.client === 'app' ? 'app' : 'web',
          expiresAt,
        });
      }
    } catch {
      // File rusak: mulai tanpa sesi (pengguna login ulang).
    }
  }

  _save() {
    if (!this.dataFile) return;
    const dir = dirname(this.dataFile);
    if (!existsSync(dir)) mkdirSync(dir, { recursive: true });
    const tmp = `${this.dataFile}.tmp`;
    const sessions = [...this.sessions.entries()].map(([tokenHash, s]) => ({
      tokenHash,
      ...s,
    }));
    // 0600: berisi hash kata sandi & sesi, hanya bisa dibaca pemilik proses.
    writeFileSync(tmp, JSON.stringify({ users: this.users, sessions }, null, 2), {
      encoding: 'utf8',
      mode: 0o600,
    });
    renameSync(tmp, this.dataFile);
  }

  issueOtpProof(phone, ttlMs = 10 * 60 * 1000) {
    const normalized = normalizePhone(phone);
    if (!normalized) return null;
    const proof = randomBytes(24).toString('hex');
    this.otpProofs.set(proof, { phone: normalized, expiresAt: Date.now() + ttlMs });
    return proof;
  }

  consumeOtpProof(proof, phone) {
    if (!proof || typeof proof !== 'string') return false;
    const entry = this.otpProofs.get(proof);
    if (!entry) return false;
    this.otpProofs.delete(proof);
    if (Date.now() > entry.expiresAt) return false;
    const normalized = normalizePhone(phone);
    return Boolean(normalized && entry.phone === normalized);
  }

  /**
   * Buat sesi baru. [client] 'app' = aplikasi HP (berlaku sampai Keluar),
   * selain itu web (berlaku [WEB_SESSION_MS]).
   */
  issueSession(userId, { client = 'web' } = {}) {
    const token = randomBytes(24).toString('hex');
    const kind = client === 'app' ? 'app' : 'web';
    const expiresAt = kind === 'app' ? null : this.now() + WEB_SESSION_MS;
    this.sessions.set(hashToken(token), { userId, client: kind, expiresAt });
    this._save();
    return { token, expiresAt };
  }

  sessionForToken(token) {
    if (!token || typeof token !== 'string') return null;
    const key = hashToken(token);
    const session = this.sessions.get(key);
    if (!session) return null;
    if (session.expiresAt !== null && session.expiresAt <= this.now()) {
      this.sessions.delete(key);
      this._save();
      return null;
    }
    return session;
  }

  userForToken(token) {
    const session = this.sessionForToken(token);
    if (!session) return null;
    const user = this.findById(session.userId);
    // Akun yang diblokir atau dihapus tidak bisa memakai sesi lamanya.
    if (!user || user.status === 'banned') return null;
    return user;
  }

  /** Tutup semua sesi milik [userId] (mis. setelah kata sandi diganti). */
  revokeUserSessions(userId, { exceptToken = null } = {}) {
    const keep = exceptToken ? hashToken(exceptToken) : null;
    let removed = 0;
    for (const [key, session] of this.sessions.entries()) {
      if (session.userId === userId && key !== keep) {
        this.sessions.delete(key);
        removed += 1;
      }
    }
    if (removed > 0) this._save();
    return removed;
  }

  /** Keluar: hapus sesi ini dari server. */
  revokeSession(token) {
    if (!token || typeof token !== 'string') return false;
    const removed = this.sessions.delete(hashToken(token));
    if (removed) this._save();
    return removed;
  }

  findById(id) {
    return this.users.find((u) => u.id === id) ?? null;
  }

  /** ID semua anggota aktif (penerima notifikasi pengumuman). */
  activeMemberIds() {
    return this.users
      .filter((u) => u.role === 'anggota' && u.status === 'active')
      .map((u) => u.id);
  }

  /// Id staff & admin aktif (penerima pesan Customer Service).
  staffIds() {
    return this.users
      .filter(
        (u) => (u.role === 'staff' || u.role === 'admin') && u.status !== 'banned',
      )
      .map((u) => u.id);
  }

  findByContact(channel, contact) {
    const raw = sanitizeString(contact, 160);
    if (!raw) return null;
    if (channel === 'email') {
      const lower = raw.toLowerCase();
      return this.users.find((u) => u.email.toLowerCase() === lower) ?? null;
    }
    const phone = normalizePhone(raw);
    if (!phone) return null;
    return this.users.find((u) => normalizePhone(u.whatsapp) === phone) ?? null;
  }

  findByIdentifier(identifier) {
    const raw = sanitizeString(identifier, 160);
    if (!raw) return null;
    if (raw.includes('@')) return this.findByContact('email', raw);
    return this.findByContact('whatsapp', raw) ?? this.findByContact('email', raw);
  }

  verifyLoginWithPassword(identifier, password) {
    if (typeof password !== 'string' || password.length === 0) {
      return { error: 'invalid_credentials' };
    }
    const user = this.findByIdentifier(identifier);
    if (!user || !verifyPassword(password, user.passwordHash)) {
      return { error: 'invalid_credentials' };
    }
    if (user.status === 'banned') return { error: 'banned' };
    return { user: safeUserView(user) };
  }

  resetPasswordWithOtp(rawPhone, newPassword) {
    const phone = normalizePhone(rawPhone);
    if (!phone || !validPassword(newPassword)) {
      return { error: 'invalid_fields' };
    }
    const idx = this.users.findIndex((u) => normalizePhone(u.whatsapp) === phone);
    if (idx < 0) return { error: 'user_not_found' };
    const cur = this.users[idx];
    if (cur.status === 'banned') return { error: 'banned' };
    this.users[idx] = { ...cur, passwordHash: hashPassword(newPassword) };
    // Sesi lama (mis. dari HP yang hilang) ikut ditutup.
    this.revokeUserSessions(cur.id);
    this._save();
    return { user: safeUserView(this.users[idx]) };
  }

  visibleUsersFor(actor) {
    if (actor && (actor.role === 'admin' || actor.role === 'staff')) {
      return this.users.filter((u) => u.role !== 'admin').map(safeUserView);
    }
    const visible = this.users.filter(
      (u) =>
        u.role === 'anggota' &&
        (u.status === 'active' || u.status === 'restricted'),
    );
    // Anggota yang sudah login melihat profil publik lengkap; pengunjung
    // anonim hanya kartu dasar (lihat anonymousUserView).
    return actor ? visible.map(publicUserView) : visible.map(anonymousUserView);
  }

  registerMember(draft) {
    const email = sanitizeString(draft.email, 160).toLowerCase();
    const phone = normalizePhone(draft.whatsapp);
    if (!sanitizeString(draft.name, 120) || !email || !phone) {
      return { error: 'invalid_fields' };
    }
    if (this.findByContact('email', email) || this.findByContact('whatsapp', phone)) {
      return { error: 'contact_taken' };
    }
    if (!validPassword(draft.password)) return { error: 'weak_password' };
    const passwordHash = hashPassword(draft.password);
    const user = sanitizeUserRecord(
      {
        ...draft,
        passwordHash,
        id: `u-${Date.now()}-${randomBytes(3).toString('hex')}`,
        role: 'anggota',
        status: 'pending',
        // Gelar awal ikut dicek staff saat verifikasi akun; pengajuan gelar
        // tambahan baru bisa dibuat setelah akun ada.
        pendingDegrees: [],
      },
      'anggota',
      'pending',
    );
    this.users.push(user);
    this._save();
    return { user: safeUserView(user) };
  }

  /**
   * Pemilik akun mengubah profilnya. Data login dijaga ketat, karena token
   * sesi saja tidak cukup untuk mengambil alih akun:
   * - ganti nomor WhatsApp: wajib bukti OTP untuk nomor BARU;
   * - ganti email: wajib bukti OTP untuk nomor WhatsApp akun saat ini;
   * - ganti kata sandi: wajib kata sandi lama (`currentPassword`), lalu
   *   sesi lain ditutup.
   * [consumeProof] (proof, phone) → boolean memeriksa bukti OTP.
   */
  updateSelf(actor, rawPatch, { consumeProof = () => false, currentToken = null } = {}) {
    if (!actor) return { error: 'unauthorized' };
    const idx = this.users.findIndex((u) => u.id === actor.id);
    if (idx < 0) return { error: 'not_found' };
    // Anggota: bila profil identitas & pendidikan sudah lengkap, semua kolom
    // terkunci (nilai lama dipertahankan meski klien mengirim nilai lain).
    // Bila profil belum lengkap, hanya kolom yang belum terisi yang boleh
    // dilengkapi sendiri oleh anggota; kolom yang sudah terisi, peran, status,
    // dan gelar sah tetap terkunci.
    const patch = { ...rawPatch };
    // Pendaftar yang ditolak boleh memperbaiki data pendaftarannya (kecuali
    // email, yang tetap lewat OTP), lalu mengajukan ulang.
    const fixingRegistration = actor.role === 'anggota' && actor.status === 'rejected';
    if (fixingRegistration) {
      delete patch.email;
    } else if (actor.role === 'anggota' && isProfileComplete(actor)) {
      for (const field of MEMBER_LOCKED_FIELDS) delete patch[field];
    } else if (actor.role === 'anggota') {
      const hasField = (field) => {
        if (field === 'studyStatus') return Boolean(normalizeStudyStatus(actor.studyStatus));
        if (field === 'degrees') return true;
        const val = actor[field];
        if (Array.isArray(val)) return val.length > 0;
        return Boolean(sanitizeString(val, 400));
      };
      for (const field of MEMBER_LOCKED_FIELDS) {
        if (hasField(field)) delete patch[field];
      }
    }
    const resubmit = fixingRegistration && rawPatch.resubmit === true;
    delete patch.resubmit;
    delete patch.reviewIssues;
    delete patch.reviewNote;
    const nextEmail = patch.email !== undefined ? sanitizeString(patch.email, 160).toLowerCase() : actor.email;
    const nextWa = patch.whatsapp !== undefined ? (normalizePhone(patch.whatsapp) ?? actor.whatsapp) : actor.whatsapp;
    const emailChanged = nextEmail !== String(actor.email || '').toLowerCase();
    const waChanged = normalizePhone(nextWa) !== normalizePhone(actor.whatsapp);
    if (!nextEmail || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(nextEmail)) {
      return { error: 'invalid_fields' };
    }
    const emailConflict = this.users.find((u) => u.id !== actor.id && u.email.toLowerCase() === nextEmail);
    const waConflict = this.users.find((u) => u.id !== actor.id && normalizePhone(u.whatsapp) === nextWa);
    if (emailConflict || waConflict) return { error: 'contact_taken' };
    if (waChanged && !consumeProof(patch.otpProof, nextWa)) {
      return { error: 'otp_required' };
    }
    if (emailChanged && !waChanged && !consumeProof(patch.otpProof, actor.whatsapp)) {
      return { error: 'otp_required' };
    }

    const wantsNewPassword = typeof patch.password === 'string' && patch.password !== '';
    if (wantsNewPassword) {
      if (!verifyPassword(String(patch.currentPassword ?? ''), actor.passwordHash)) {
        return { error: 'invalid_credentials' };
      }
      if (!validPassword(patch.password)) return { error: 'weak_password' };
    }
    const nextPasswordHash = wantsNewPassword ? hashPassword(patch.password) : actor.passwordHash;

    const merged = sanitizeUserRecord(
      {
        ...actor,
        ...patch,
        ...(patch.documents !== undefined
          ? { documents: sanitizeDocuments(patch.documents, actor.documents) }
          : {}),
        password: undefined,
        currentPassword: undefined,
        otpProof: undefined,
        id: actor.id,
        email: nextEmail,
        whatsapp: nextWa,
        passwordHash: nextPasswordHash,
        // Peran dan status tidak pernah bisa diubah oleh pemilik akun sendiri,
        // kecuali pendaftar yang ditolak mengajukan ulang (kembali menunggu).
        role: actor.role,
        status: resubmit ? 'pending' : actor.status,
        reviewIssues: actor.reviewIssues,
        reviewNote: actor.reviewNote,
      },
      actor.role,
      actor.status,
    );
    this.users[idx] = merged;
    if (wantsNewPassword) this.revokeUserSessions(actor.id, { exceptToken: currentToken });
    this._save();
    return {
      user: safeUserView(merged),
      changes: {
        email: emailChanged,
        whatsapp: waChanged,
        password: wantsNewPassword,
        newDegreeRequests: (merged.pendingDegrees ?? []).filter(
          (d) => !(actor.pendingDegrees ?? []).includes(d),
        ),
        resubmitted: resubmit,
      },
    };
  }

  getDocumentFor(actor, targetUserId, docId) {
    if (!actor) return { error: 'unauthorized' };
    const target = this.findById(targetUserId);
    if (!target) return { error: 'not_found' };
    const isSelf = actor.id === target.id;
    const isMod = actor.role === 'admin' || actor.role === 'staff';
    const isPublicMember =
      target.role === 'anggota' && target.status !== 'banned' && target.showInSearch !== false;
    if (!isSelf && !isMod && !isPublicMember) return { error: 'forbidden' };
    const doc = (target.documents ?? []).find((d) => d.id === docId);
    if (!doc) return { error: 'not_found' };
    return { document: doc };
  }

  deleteSelf(actor) {
    if (!actor) return { error: 'unauthorized' };
    if (actor.role === 'admin') return { error: 'forbidden' };
    this.users = this.users.filter((u) => u.id !== actor.id);
    this.revokeUserSessions(actor.id);
    this._save();
    return { ok: true };
  }

  deleteByAdmin(actor, targetId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const target = this.findById(targetId);
    if (!target) return { error: 'not_found' };
    if (target.id === actor.id || target.role === 'admin') {
      return { error: 'forbidden' };
    }
    this.users = this.users.filter((u) => u.id !== target.id);
    this.revokeUserSessions(target.id);
    this._save();
    return { ok: true };
  }

  updateByAdminOrStaff(actor, targetId, patch) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const idx = this.users.findIndex((u) => u.id === targetId);
    if (idx < 0) return { error: 'not_found' };
    const target = this.users[idx];

    if (target.role === 'admin' && actor.role !== 'admin') {
      return { error: 'forbidden' };
    }
    if (patch.role === 'admin' && actor.role !== 'admin') {
      return { error: 'forbidden' };
    }

    // Staff & Admin: boleh ubah role (anggota/staff), status, dan biodata,
    // kecuali mengubah peran/status dirinya sendiri atau akun admin lain.
    if (target.id === actor.id) {
      if (patch.role !== undefined && patch.role !== target.role) {
        return { error: 'forbidden' };
      }
      if (patch.status !== undefined && patch.status !== target.status) {
        return { error: 'forbidden' };
      }
    }

    const nextEmail = patch.email !== undefined
      ? sanitizeString(patch.email, 160).toLowerCase()
      : String(target.email || '').toLowerCase();
    const nextWa = patch.whatsapp !== undefined
      ? (normalizePhone(patch.whatsapp) ?? target.whatsapp)
      : target.whatsapp;
    const emailConflict = nextEmail &&
      this.users.find((u) => u.id !== target.id && String(u.email || '').toLowerCase() === nextEmail);
    const waConflict = nextWa &&
      this.users.find((u) => u.id !== target.id && normalizePhone(u.whatsapp) === nextWa);
    if (emailConflict || waConflict) return { error: 'contact_taken' };

    const nextRole = patch.role !== undefined && VALID_ROLES.has(patch.role) ? patch.role : target.role;
    const nextStatus = patch.status !== undefined && VALID_STATUSES.has(patch.status) ? patch.status : target.status;
    if (nextStatus === 'rejected' && target.status !== 'rejected') {
      // Tolak hanya untuk pendaftar yang belum di-ACC, dan wajib menyebut
      // data mana yang kurang / salah agar pendaftar bisa memperbaikinya.
      if (target.role !== 'anggota' || target.status !== 'pending') {
        return { error: 'invalid_status' };
      }
      if (
        sanitizeReviewIssues(patch.reviewIssues).length === 0 &&
        !sanitizeString(patch.reviewNote, 600)
      ) {
        return { error: 'review_reason_required' };
      }
    }

    const merged = sanitizeUserRecord(
      {
        ...target,
        ...patch,
        ...(patch.documents !== undefined
          ? { documents: sanitizeDocuments(patch.documents, target.documents) }
          : {}),
        id: target.id,
        email: nextEmail,
        whatsapp: nextWa,
        passwordHash: target.passwordHash,
        role: nextRole,
        status: nextStatus,
      },
      target.role,
      target.status,
    );
    this.users[idx] = merged;
    this._save();
    return { user: safeUserView(merged) };
  }

  importMembers(actor, items) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    if (!Array.isArray(items)) return { error: 'invalid_fields' };
    const added = [];
    for (const raw of items) {
      const email = sanitizeString(raw.email, 160).toLowerCase();
      const phone = normalizePhone(raw.whatsapp);
      if (!sanitizeString(raw.name, 120) || !email || !phone) continue;
      if (this.findByContact('email', email) || this.findByContact('whatsapp', phone)) continue;
      const user = sanitizeUserRecord(
        {
          ...raw,
          id: `u-${Date.now()}-${randomBytes(3).toString('hex')}`,
          role: 'anggota',
          status: 'active',
        },
        'anggota',
        'active',
      );
      this.users.push(user);
      added.push(safeUserView(user));
    }
    if (added.length > 0) this._save();
    return { added };
  }

  createUserByAdmin(actor, draft) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const email = sanitizeString(draft.email, 160).toLowerCase();
    const phone = normalizePhone(draft.whatsapp);
    const password = typeof draft.password === 'string' ? draft.password : '';
    if (!sanitizeString(draft.name, 120) || !email || !phone || !validPassword(password)) {
      return { error: 'invalid_fields' };
    }
    if (this.findByContact('email', email) || this.findByContact('whatsapp', phone)) {
      return { error: 'contact_taken' };
    }
    // Admin tidak dibuat lewat jalur ini (admin diatur di .env); hanya
    // anggota atau staff.
    const role = draft.role === 'staff' ? 'staff' : 'anggota';
    const user = sanitizeUserRecord(
      {
        ...draft,
        id: `u-${Date.now()}-${randomBytes(3).toString('hex')}`,
        email,
        whatsapp: phone,
        role,
        status: 'active',
        passwordHash: hashPassword(password),
      },
      role,
      'active',
    );
    this.users.push(user);
    this._save();
    return { user: safeUserView(user) };
  }
}
