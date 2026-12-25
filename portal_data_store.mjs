// Penyimpanan persisten lowongan, postingan, laporan, lamaran, dan notifikasi PAMAS.
import { randomBytes } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';

/** Tahap lamaran yang dikonfirmasi pelamar, berurutan (indeks = stepIndex). */
export const APPLICATION_STAGES = ['Terkirim', 'Review HR', 'Wawancara', 'Penawaran'];
/** Hasil akhir lamaran; setelah ini tahap tidak bisa diubah lagi. */
const FINAL_APPLICATION_STATUSES = ['Diterima', 'Ditolak'];

export const DEMO_JOBS = [
  {
    id: 'job-1',
    companyId: 'pt-bank-sumut',
    title: 'Digital Marketing Specialist',
    company: 'PT Bank Sumut',
    location: 'Medan, Sumatera Utara',
    workType: 'Full-time',
    workMode: 'On-site',
    postedAgo: '2 jam lalu',
    badgeType: 'officialPartner',
    badgeLabel: 'Mitra Resmi Aspirasi',
    logoText: '»',
    logoSubtext: 'banksumut',
    logoColor: 0xFF1D4ED8,
    description:
      'Mengelola kampanye digital, media sosial korporat, serta analisis performa iklan untuk produk layanan perbankan digital di seluruh kanal resmi PT Bank Sumut.',
    requirements: [
      'Minimal S1 Pemasaran, Komunikasi, Bisnis, atau bidang relevan.',
      'Pengalaman 1–2 tahun mengelola Meta Ads, Google Ads, dan konten digital.',
      'Mampu membaca metrik CTR, ROAS, dan menyusun laporan performa mingguan.',
      'Komunikatif dan terbiasa bekerja kolaboratif bersama tim desain dan produk.',
    ],
    benefits: [
      'BPJS Kesehatan & Ketenagakerjaan lengkap',
      'Tunjangan kinerja & program pengembangan karier',
      'Program pelatihan sertifikasi perbankan',
    ],
    verified: true,
  },
  {
    id: 'job-2',
    companyId: 'pt-musim-mas',
    title: 'Staff Administrasi & Operasional',
    company: 'PT Musim Mas',
    location: 'Medan, Sumatera Utara',
    workType: 'Full-time',
    workMode: 'On-site',
    postedAgo: '5 jam lalu',
    badgeType: 'alumniReferral',
    badgeLabel: 'Alumni Referral',
    logoText: 'M',
    logoSubtext: 'MUSIM MAS',
    logoColor: 0xFF059669,
    description:
      'Menangani administrasi dokumen operasional, rekapitulasi laporan pengiriman mingguan, verifikasi faktur, serta koordinasi antar divisi logistik dan gudang.',
    requirements: [
      'Lulusan D3/S1 Administrasi Bisnis, Manajemen, atau Akuntansi.',
      'Menguasai Microsoft Excel (VLOOKUP, Pivot Table, pelaporan rutin).',
      'Teliti dalam pengelolaan arsip dokumen fisik maupun digital.',
    ],
    benefits: [
      'Jalur fast-track melalui alumni referral',
      'Makan siang & fasilitas transportasi operasional',
      'Asuransi kesehatan keluarga',
    ],
    verified: true,
  },
  {
    id: 'job-3',
    companyId: 'ruang-karya-digital',
    title: 'UI/UX Product Designer',
    company: 'Ruang Karya Digital',
    location: 'Jakarta Selatan / Remote',
    workType: 'Full-time',
    workMode: 'Hybrid',
    postedAgo: '1 hari lalu',
    badgeType: 'alumniReferral',
    badgeLabel: 'Alumni Referral',
    logoText: 'RK',
    logoSubtext: 'DIGITAL',
    logoColor: 0xFF0F766E,
    description:
      'Merancang antarmuka web dan aplikasi mobile bersama tim engineering, memelihara design system di Figma, dan memimpin sesi usability testing bersama pengguna.',
    requirements: [
      'Portofolio desain UI/UX aplikasi mobile atau web.',
      'Mahir menggunakan Figma (Auto Layout, Variants, Design Tokens).',
      'Terbiasa berkolaborasi dengan developer Flutter atau React.',
    ],
    benefits: [
      'Jam kerja fleksibel & opsi kerja remote',
      'Tunjangan perangkat & langganan tool desain',
      'Sesi mentoring mingguan dengan Lead Designer',
    ],
    verified: true,
  },
  {
    id: 'job-4',
    companyId: 'pt-pelindo',
    title: 'Junior Data Analyst',
    company: 'PT Pelindo Multi Terminal',
    location: 'Medan, Sumatera Utara',
    workType: 'Full-time',
    workMode: 'On-site',
    postedAgo: '2 hari lalu',
    badgeType: 'officialPartner',
    badgeLabel: 'Mitra Resmi Aspirasi',
    logoText: 'P',
    logoSubtext: 'PELINDO',
    logoColor: 0xFF0D253F,
    description:
      'Mengolah data operasional terminal pelabuhan, membangun dashboard KPI harian untuk manajemen, dan menyusun rekomendasi peningkatan efisiensi bongkar muat.',
    requirements: [
      'S1 Statistika, Teknik Informatika, Teknik Industri, atau Matematika.',
      'Menguasai SQL, Excel lanjutan, dan Power BI / Looker Studio.',
      'Memiliki kemampuan problem solving dan presentasi data yang baik.',
    ],
    benefits: [
      'Lingkungan kerja BUMN modern & terstruktur',
      'Kesempatan rotasi dan pengembangan karier nasional',
      'Tunjangan kesehatan & cuti tahunan kompetitif',
    ],
    verified: true,
  },
];

export const DEMO_POSTS = [
  {
    id: 'post-1',
    authorId: 'u-admin',
    authorName: 'Admin PAMAS',
    category: 'pengumuman',
    createdAgo: '1 jam lalu',
    content:
      'Halo Pasukan! Semua lowongan di tab Lowongan diunggah langsung oleh admin PAMAS, jadi dipastikan resmi. Yuk saling berbagi cerita dan semangat di Beranda.',
    likedBy: ['u-andi', 'u-sari'],
    comments: [],
    media: [],
  },
  {
    id: 'post-2',
    authorId: 'u-andi',
    authorName: 'Andi Pratama',
    category: 'pencapaian',
    createdAgo: '3 jam lalu',
    content:
      'Alhamdulillah, hari ini resmi bergabung sebagai Junior Developer. Terima kasih untuk abang-kakak alumni yang sudah membantu review CV dan simulasi wawancara. Semangat untuk teman-teman yang masih berjuang!',
    likedBy: ['u-sari', 'u-admin'],
    comments: [
      {
        id: 'c-1',
        authorId: 'u-sari',
        authorName: 'Sari Lubis',
        text: 'Selamat bang Andi! Ditunggu sharing pengalamannya 🙌',
        createdAgo: '2 jam lalu',
      },
    ],
    media: [],
  },
  {
    id: 'post-3',
    authorId: 'u-sari',
    authorName: 'Sari Lubis',
    category: 'infoKarier',
    createdAgo: '1 hari lalu',
    content:
      'Ada yang punya tips persiapan Management Trainee? Saya sedang menyiapkan diri untuk program MT tahun depan. Boleh share pengalaman psikotes dan FGD-nya 🙏',
    likedBy: [],
    comments: [],
    media: [],
  },
];

export const DEMO_REPORTS = [
  {
    id: 'r-1',
    postId: 'post-3',
    reporterId: 'u-andi',
    reporterName: 'Andi Pratama',
    reason: 'Tidak relevan dengan PAMAS',
    note: '',
    createdAgo: '30 menit lalu',
    status: 'pending',
  },
];

export const DEMO_NOTIFICATIONS = [
  {
    id: 'n-1',
    userId: 'u-andi',
    type: 'comment',
    message: 'Sari Lubis mengomentari postinganmu: "Selamat bang Andi! Ditunggu sharing pengalamannya 🙌"',
    createdAgo: '2 jam lalu',
    postId: 'post-2',
    isRead: false,
  },
  {
    id: 'n-2',
    userId: 'u-andi',
    type: 'like',
    message: 'Sari Lubis menyukai postinganmu.',
    createdAgo: '2 jam lalu',
    postId: 'post-2',
    isRead: false,
  },
];

export const DEMO_TRAININGS = [
  {
    id: 'tr-1',
    category: 'Pemasaran Digital',
    title: 'Digital Marketing: Dari Dasar hingga Siap Kerja',
    bannerHeadline: 'Think digital.\nGrow your future.',
    instructor: 'Nadia Siregar · Growth Lead',
    duration: '6 Modul · 4j 20m',
    badgeLabel: 'Gratis',
    darkBanner: true,
    progress: 0.45,
    lessonsCount: 6,
    summary:
      'Pelajari fondasi pemasaran digital mulai dari riset audiens, penyusunan funnel, hingga membaca laporan performa kampanye untuk kebutuhan industri.',
    syllabus: [
      '1. Pengenalan Digital Funnel & Customer Journey',
      '2. Copywriting yang Menggerakkan Aksi',
      '3. Struktur Kampanye Meta & Google Ads',
      '4. Membaca Metrik CTR, CPC, dan Konversi',
      '5. Studi Kasus Brand Lokal Sumatera Utara',
      '6. Proyek Akhir & Evaluasi Portofolio',
    ],
  },
  {
    id: 'tr-2',
    category: 'Produktivitas',
    title: 'Upgrade Skill Excel & Analisis Data Kantor',
    bannerHeadline: 'Upgrade skill\nExcel atau Data.',
    instructor: 'Bagus Pratama · Senior Ops',
    duration: '8 Modul · 5j 10m',
    badgeLabel: 'Gratis',
    darkBanner: false,
    progress: 0.2,
    lessonsCount: 8,
    summary:
      'Kuasai rumus wajib dunia kerja, pembersihan data cepat, Pivot Table dinamis, dan penyajian dashboard laporan siap presentasi.',
    syllabus: [
      '1. Pembersihan Data & Format Tabel Rapi',
      '2. Rumus Logika: IF, IFS, COUNTIFS, SUMIFS',
      '3. XLOOKUP & VLOOKUP untuk Rekonsiliasi Data',
      '4. Pivot Table & Slicer Interaktif',
      '5. Visualisasi Grafik Laporan Eksekutif',
      '6. Simulasi Tes Kerja Staff Admin & Analyst',
    ],
  },
  {
    id: 'tr-3',
    category: 'Persiapan Karier',
    title: 'Strategi CV ATS & Simulasi Wawancara HRD',
    bannerHeadline: 'Stand out.\nAce interviews.',
    instructor: 'Maya Nasution · HRBP',
    duration: '5 Modul · 2j 45m',
    badgeLabel: 'Bersertifikat',
    darkBanner: true,
    progress: 1.0,
    lessonsCount: 5,
    summary:
      'Susun CV yang lolos screening ATS dan latih jawaban wawancara berbasis metode STAR langsung dari praktisi HRD.',
    syllabus: [
      '1. Cara Kerja Sistem ATS di Perusahaan Besar',
      '2. Menulis Pencapaian dengan Angka & Dampak',
      '3. Teknik Menjawab Pertanyaan HRD dengan STAR',
      '4. Negosiasi Gaji untuk Fresh Graduate',
      '5. Ujian Akhir & Penerbitan Sertifikat',
    ],
  },
];

export const DEMO_COMPANIES = [
  {
    id: 'pt-bank-sumut',
    name: 'PT Bank Sumut',
    industry: 'Perbankan & Layanan Keuangan',
    location: 'Medan, Sumatera Utara',
    address: 'Jl. Imam Bonjol No. 18, Medan Kota, Sumatera Utara',
    employeeCount: '-',
    foundedYear: '1961',
    website: 'banksumut.co.id',
    about:
      'PT Bank Pembangunan Daerah Sumatera Utara (Bank Sumut) merupakan bank daerah terkemuka yang mendorong transformasi layanan perbankan digital, pembiayaan UMKM, dan pengembangan talenta muda di Sumatera Utara.',
    alumniCount: 38,
    isOfficialPartner: true,
    badgeLabel: 'Mitra Resmi Aspirasi',
    mouNumber: '',
    logoText: '»',
    logoSubtext: 'banksumut',
    logoColor: 0xff1d4ed8,
  },
  {
    id: 'pt-musim-mas',
    name: 'PT Musim Mas',
    industry: 'Agribisnis & Manufaktur Terintegrasi',
    location: 'Medan, Sumatera Utara',
    address: 'Jl. KL. Yos Sudarso Km 7.8, Tanjung Mulia, Medan',
    employeeCount: '-',
    foundedYear: '1972',
    website: 'musimmas.com',
    about:
      'PT Musim Mas adalah perusahaan agribisnis terintegrasi dengan jaringan operasional global yang berpusat di Medan, berfokus pada hilirisasi berkelanjutan, logistik, dan efisiensi rantai pasok.',
    alumniCount: 54,
    isOfficialPartner: true,
    badgeLabel: 'Alumni Referral',
    mouNumber: '',
    logoText: 'M',
    logoSubtext: 'MUSIM MAS',
    logoColor: 0xff059669,
  },
  {
    id: 'ruang-karya-digital',
    name: 'Ruang Karya Digital',
    industry: 'Teknologi & Produk Digital',
    location: 'Jakarta Selatan / Remote',
    address: 'Jl. Kemang Raya No. 42, Jakarta Selatan',
    employeeCount: '-',
    foundedYear: '2019',
    website: 'ruangkarya.id',
    about:
      'Studio dan perusahaan produk digital yang membangun solusi SaaS edukasi dan platform produktivitas bagi perusahaan serta perguruan tinggi di Indonesia.',
    alumniCount: 19,
    isOfficialPartner: false,
    badgeLabel: 'Alumni Referral',
    mouNumber: '',
    logoText: 'RK',
    logoSubtext: 'DIGITAL',
    logoColor: 0xff0f766e,
  },
  {
    id: 'pt-pelindo',
    name: 'PT Pelindo Multi Terminal',
    industry: 'Logistik & Kepelabuhanan',
    location: 'Medan, Sumatera Utara',
    address: 'Jl. Pelabuhan II No. 1, Belawan, Medan',
    employeeCount: '-',
    foundedYear: '2021',
    website: 'pelindomultiterminal.co.id',
    about:
      'Subholding BUMN kepelabuhanan yang mengelola terminal non-petikemas di seluruh Indonesia dengan fokus digitalisasi operasi pelabuhan dan analisis kinerja rantai logistik.',
    alumniCount: 27,
    isOfficialPartner: true,
    badgeLabel: 'Mitra Resmi Aspirasi',
    mouNumber: '',
    logoText: 'P',
    logoSubtext: 'PELINDO',
    logoColor: 0xff0d253f,
  },
];

export const DEFAULT_JOBS = [];
export const DEFAULT_POSTS = [];
export const DEFAULT_REPORTS = [];
export const DEFAULT_NOTIFICATIONS = [];

const DUMMY_JOB_IDS = new Map(DEMO_JOBS.map((j) => [j.id, j.title]));
const DUMMY_POST_IDS = new Map(DEMO_POSTS.map((p) => [p.id, p.authorId]));
const DUMMY_REPORT_IDS = new Set(DEMO_REPORTS.map((r) => r.id));
const DUMMY_NOTIF_IDS = new Set(DEMO_NOTIFICATIONS.map((n) => n.id));
const DUMMY_TRAINING_IDS = new Map(DEMO_TRAININGS.map((t) => [t.id, t.title]));
const DUMMY_COMPANY_IDS = new Map(DEMO_COMPANIES.map((c) => [c.id, c.name]));

export const MAX_POST_LENGTH = 1500;
export const MAX_COMMENT_LENGTH = 500;
export const MAX_POST_MEDIA = 4;
// Flyer lowongan/pelatihan: gambar base64 terkompres (~700KB biner -> ~950K char).
export const MAX_FLYER_CHARS = 1_000_000;
// Surat lamaran (PDF/gambar) base64; berkas <=1,5MB biner -> ~2,05M char.
export const MAX_COVER_LETTER_CHARS = 2_200_000;

// Batas tutup pendaftaran lowongan (epoch ms). 0 = tanpa batas/selalu buka.
function _sanitizeDeadlineMs(raw) {
  const n = Number(raw);
  return Number.isFinite(n) && n > 0 ? Math.round(n) : 0;
}

// Jenjang pendidikan, urut naik. D4 setara S1 (sarjana terapan).
export const EDUCATION_LEVELS = ['SMA/SMK', 'D3', 'D4', 'S1', 'S2', 'S3'];
const EDUCATION_RANK = { 'SMA/SMK': 0, D3: 1, D4: 2, S1: 2, S2: 3, S3: 4 };
const MAX_JOB_MAJORS = 12;

function _normMajor(raw) {
  return String(raw ?? '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

/** Bersihkan syarat utama lowongan: jenjang minimal + daftar jurusan. */
export function sanitizeJobCriteria(raw = {}) {
  const level = String(raw.minEducation ?? '').trim();
  const minEducation = EDUCATION_LEVELS.includes(level) ? level : '';
  const seen = new Set();
  const majors = [];
  for (const m of Array.isArray(raw.majors) ? raw.majors : []) {
    const label = String(m ?? '').trim().slice(0, 80);
    const key = _normMajor(label);
    // "Semua jurusan" = tanpa syarat jurusan.
    if (!key || key === 'semua jurusan' || seen.has(key)) continue;
    seen.add(key);
    majors.push(label);
    if (majors.length >= MAX_JOB_MAJORS) break;
  }
  return { minEducation, majors };
}

/**
 * Cocokkan syarat utama lowongan dengan profil anggota. `hasCriteria` false
 * bila lowongan tak punya syarat jenjang/jurusan (tidak ada label cocok).
 */
export function jobMatchesUser(job, user) {
  const { minEducation, majors } = sanitizeJobCriteria(job ?? {});
  const hasCriteria = Boolean(minEducation) || majors.length > 0;
  const missing = [];
  if (minEducation) {
    const mine = EDUCATION_RANK[String(user?.educationLevel ?? '').trim()];
    if (mine === undefined || mine < EDUCATION_RANK[minEducation]) missing.push('education');
  }
  if (majors.length > 0) {
    const mine = _normMajor(user?.major);
    const ok =
      Boolean(mine) &&
      majors.some((m) => {
        const want = _normMajor(m);
        return mine.includes(want) || want.includes(mine);
      });
    if (!ok) missing.push('major');
  }
  return { hasCriteria, match: hasCriteria && missing.length === 0, missing };
}

// Bersihkan lampiran surat lamaran: {data(base64), name, mimeType}. null bila kosong.
function _sanitizeCoverLetter(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const data = typeof raw.data === 'string' ? raw.data.slice(0, MAX_COVER_LETTER_CHARS) : '';
  if (!data) return null;
  const name = String(raw.name ?? 'surat-lamaran.pdf').trim().slice(0, 160) || 'surat-lamaran.pdf';
  const mimeType =
    String(raw.mimeType ?? 'application/pdf').trim().slice(0, 100) || 'application/pdf';
  return { data, name, mimeType };
}
export const MAX_CHAT_CHARS = 2_000;

// Bersihkan satu pesan/teks chat: buang karakter kontrol, potong panjang.
function _sanitizeChatText(raw, maxLen = MAX_CHAT_CHARS) {
  return String(raw ?? '')
    // eslint-disable-next-line no-control-regex
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, '')
    .trim()
    .slice(0, maxLen);
}

// Ekstrak stempel waktu epoch ms (12-14 digit) dari id lama bila field *AtMs
// belum sempat tersimpan (mis. postingan sebelum migrasi createdAtMs).
function _extractMsFromId(id) {
  const match = /^[a-zA-Z]+-(\d{12,14})(?:-|$)/.exec(String(id ?? ''));
  if (!match) return 0;
  const ms = Number(match[1]);
  return Number.isFinite(ms) && ms > 1_000_000_000_000 ? ms : 0;
}

export const MAX_POSTS_PER_USER = 200;
export const MAX_POSTS_PER_WINDOW = 10;
export const POST_WINDOW_MS = 10 * 60 * 1000;
export const MAX_COMMENTS_PER_WINDOW = 30;
export const COMMENT_WINDOW_MS = 5 * 60 * 1000;

export class PortalDataStore {
  constructor({ dataFile = '', seedDemo = false, now = () => Date.now() } = {}) {
    this.dataFile = dataFile;
    this.seedDemo = seedDemo;
    this.now = now;
    this.jobs = [];
    this.companies = [];
    this.trainings = [];
    this.posts = [];
    this.reports = [];
    this.notifications = [];
    // Percakapan Customer Service anggota <-> staff. Satu thread per anggota.
    this.chats = [];
    // Riwayat pembatalan lamaran (alasan dari anggota) untuk panel admin.
    this.cancellations = [];
    // Log aktivitas sistem (login, ubah sandi/WA/email, buat postingan).
    this.activityLog = [];
    this.savedByUser = {};
    this.applicationsByUser = {};
    this.trainingSubmissions = [];
    this.trainingProgressByUser = {};
    // Pendaftaran pelatihan per anggota: userId -> [trainingId, ...].
    this.trainingRegistrationsByUser = {};
    // Anggota yang pernah membuka detail lowongan: jobId -> [userId, ...].
    this.jobViewsByJob = {};
    this.postHits = new Map();
    this.commentHits = new Map();
    this._load();
  }

  _allowQuota(bucket, userId, limit, windowMs) {
    const t = this.now();
    const recent = (bucket.get(userId) ?? []).filter((ts) => t - ts < windowMs);
    if (recent.length >= limit) {
      bucket.set(userId, recent);
      return false;
    }
    recent.push(t);
    bucket.set(userId, recent);
    if (bucket.size > 10_000) bucket.clear();
    return true;
  }

  _load() {
    if (this.dataFile && existsSync(this.dataFile)) {
      try {
        const parsed = JSON.parse(readFileSync(this.dataFile, 'utf8'));
        if (Array.isArray(parsed.jobs)) {
          let changed = false;
          this.jobs = parsed.jobs.filter((j) => {
            if (!this.seedDemo && DUMMY_JOB_IDS.get(j?.id) === j?.title) {
              changed = true;
              return false;
            }
            return true;
          });
          this.companies = (Array.isArray(parsed.companies) ? parsed.companies : []).filter((c) => {
            if (!this.seedDemo && DUMMY_COMPANY_IDS.get(c?.id) === c?.name) {
              changed = true;
              return false;
            }
            return true;
          });
          this.trainings = (Array.isArray(parsed.trainings) ? parsed.trainings : []).filter((t) => {
            if (!this.seedDemo && DUMMY_TRAINING_IDS.get(t?.id) === t?.title) {
              changed = true;
              return false;
            }
            return true;
          });
          this.posts = (Array.isArray(parsed.posts) ? parsed.posts : []).filter((p) => {
            if (!this.seedDemo && DUMMY_POST_IDS.get(p?.id) === p?.authorId) {
              changed = true;
              return false;
            }
            return true;
          });
          this.reports = (Array.isArray(parsed.reports) ? parsed.reports : []).filter((r) => {
            if (!this.seedDemo && DUMMY_REPORT_IDS.has(r?.id) && r?.reporterId === 'u-andi') {
              changed = true;
              return false;
            }
            return true;
          });
          this.notifications = (
            Array.isArray(parsed.notifications) ? parsed.notifications : []
          ).filter((n) => {
            if (!this.seedDemo && DUMMY_NOTIF_IDS.has(n?.id) && n?.userId === 'u-andi') {
              changed = true;
              return false;
            }
            return true;
          });
          this.chats = Array.isArray(parsed.chats) ? parsed.chats : [];
          this.cancellations = Array.isArray(parsed.cancellations)
            ? parsed.cancellations
            : [];
          this.activityLog = Array.isArray(parsed.activityLog)
            ? parsed.activityLog
            : [];
          this.savedByUser = { ...(parsed.savedByUser ?? {}) };
          this.applicationsByUser = { ...(parsed.applicationsByUser ?? {}) };
          this.trainingSubmissions = Array.isArray(parsed.trainingSubmissions)
            ? parsed.trainingSubmissions
            : [];
          this.trainingProgressByUser =
            parsed.trainingProgressByUser &&
            typeof parsed.trainingProgressByUser === 'object'
              ? { ...parsed.trainingProgressByUser }
              : {};
          this.trainingRegistrationsByUser =
            parsed.trainingRegistrationsByUser &&
            typeof parsed.trainingRegistrationsByUser === 'object'
              ? { ...parsed.trainingRegistrationsByUser }
              : {};
          this.jobViewsByJob =
            parsed.jobViewsByJob && typeof parsed.jobViewsByJob === 'object'
              ? { ...parsed.jobViewsByJob }
              : {};
          if (!this.seedDemo) {
            if (this.savedByUser['u-andi']) {
              delete this.savedByUser['u-andi'];
              changed = true;
            }
            if (this.applicationsByUser['u-andi']) {
              delete this.applicationsByUser['u-andi'];
              changed = true;
            }
          }
          if (this._pruneOrphanedJobRefs()) changed = true;
          if (this._backfillLegacyTimestamps()) changed = true;
          if (changed) this._save();
          return;
        }
      } catch {
        // Fallback ke data awal bila file rusak.
      }
    }
    if (this.seedDemo) {
      this.jobs = structuredClone(DEMO_JOBS);
      this.companies = structuredClone(DEMO_COMPANIES);
      this.trainings = structuredClone(DEMO_TRAININGS);
      this.posts = structuredClone(DEMO_POSTS);
      this.reports = structuredClone(DEMO_REPORTS);
      this.notifications = structuredClone(DEMO_NOTIFICATIONS);
      this.savedByUser = { 'u-andi': ['job-1'] };
      this.applicationsByUser = {
        'u-andi': [
          {
            job: structuredClone(DEMO_JOBS[1]),
            status: 'Review HR',
            appliedAt: 'Dikirim 2 hari lalu',
            stepIndex: 1,
          },
        ],
      };
    } else {
      this.jobs = [];
      this.companies = [];
      this.trainings = [];
      this.posts = [];
      this.reports = [];
      this.notifications = [];
      this.savedByUser = {};
      this.applicationsByUser = {};
      this.trainingSubmissions = [];
      this.trainingProgressByUser = {};
      this.trainingRegistrationsByUser = {};
    }
    this._save();
  }

  _save() {
    if (!this.dataFile) return;
    const dir = dirname(this.dataFile);
    if (!existsSync(dir)) mkdirSync(dir, { recursive: true });
    const tmp = `${this.dataFile}.tmp`;
    writeFileSync(
      tmp,
      JSON.stringify(
        {
          jobs: this.jobs,
          companies: this.companies,
          trainings: this.trainings,
          posts: this.posts,
          reports: this.reports,
          notifications: this.notifications,
          chats: this.chats,
          cancellations: this.cancellations,
          activityLog: this.activityLog,
          savedByUser: this.savedByUser,
          applicationsByUser: this.applicationsByUser,
          trainingSubmissions: this.trainingSubmissions,
          trainingProgressByUser: this.trainingProgressByUser,
          trainingRegistrationsByUser: this.trainingRegistrationsByUser,
          jobViewsByJob: this.jobViewsByJob,
        },
        null,
        2,
      ),
      'utf8',
    );
    renameSync(tmp, this.dataFile);
  }

  _publicSubmission(s) {
    if (!s || typeof s !== 'object') return s;
    const { fileData, ...rest } = s;
    return {
      ...rest,
      hasFile: Boolean(fileData || s.hasFile),
    };
  }

  snapshotFor(actor, { allowPublicFeed = true } = {}) {
    // Pengunjung APK/web yang belum login mendapat kabar Beranda publik +
    // jumlah lowongan; lowongan/pelatihan/data anggota tetap khusus anggota.
    if (!actor) {
      return {
        jobs: [],
        companies: [],
        trainings: [],
        posts: allowPublicFeed ? this.posts : [],
        reports: [],
        notifications: [],
        savedJobIds: [],
        applications: [],
        trainingSubmissions: [],
        trainingProgress: {},
        registeredTrainingIds: [],
        cancellations: [],
        activityLog: [],
        chats: [],
        stats: { jobs: this.jobs.length, posts: this.posts.length },
      };
    }
    const uid = actor?.id;
    const isMod = actor?.role === 'admin' || actor?.role === 'staff';
    const visibleSubmissions = isMod
      ? this.trainingSubmissions.map((s) => this._publicSubmission(s))
      : uid
        ? this.trainingSubmissions
            .filter((s) => s.userId === uid)
            .map((s) => this._publicSubmission(s))
        : [];
    const liveJobIds = new Set(this.jobs.map((j) => j.id));
    return {
      jobs: this.jobs,
      companies: this.companies,
      trainings: this.trainings,
      posts: this.posts,
      reports: isMod ? this.reports : [],
      notifications: uid ? this.notifications.filter((n) => n.userId === uid) : [],
      savedJobIds: uid
        ? (this.savedByUser[uid] ?? []).filter((id) => liveJobIds.has(id))
        : [],
      applications: uid
        ? (this.applicationsByUser[uid] ?? [])
            .filter((a) => liveJobIds.has(a?.job?.id))
            .map(({ coverLetter, ...rest }) => ({
              ...rest,
              coverLetterName: coverLetter?.name ?? '',
            }))
        : [],
      trainingSubmissions: visibleSubmissions,
      trainingProgress: uid ? (this.trainingProgressByUser[uid] ?? {}) : {},
      registeredTrainingIds: uid
        ? (this.trainingRegistrationsByUser[uid] ?? []).filter((id) =>
            this.trainings.some((t) => t.id === id),
          )
        : [],
      // Pembatalan lamaran: hanya staff/admin (panel admin).
      cancellations: isMod ? this.cancellations : [],
      // Log aktivitas: hanya staff/admin.
      activityLog: isMod ? this.activityLog : [],
      // CS: staff/admin melihat semua thread; anggota hanya thread miliknya.
      chats: isMod
        ? this.chats.map((c) => this._chatView(c))
        : uid
          ? this.chats
              .filter((c) => c.userId === uid)
              .map((c) => this._chatView(c))
          : [],
    };
  }

  /// Proyeksi satu thread chat + hitung pesan belum dibaca per sisi.
  _chatView(c) {
    const msgs = Array.isArray(c.messages) ? c.messages : [];
    const lastReadUser = c.lastReadByUserMs ?? 0;
    const lastReadStaff = c.lastReadByStaffMs ?? 0;
    return {
      id: c.id,
      userId: c.userId,
      userName: c.userName || '',
      initiatedBy: c.initiatedBy || 'user',
      status: c.status || 'open',
      requestReason: c.requestReason || '',
      lastMessageMs: c.lastMessageMs ?? 0,
      messages: msgs,
      unreadForUser: msgs.filter(
        (m) => m.senderRole !== 'anggota' && (m.createdAtMs ?? 0) > lastReadUser,
      ).length,
      unreadForStaff: msgs.filter(
        (m) => m.senderRole === 'anggota' && (m.createdAtMs ?? 0) > lastReadStaff,
      ).length,
    };
  }

  _findChatByUser(userId) {
    return this.chats.find((c) => c.userId === userId) ?? null;
  }

  // ------------------------------------------------------------- Chat CS

  /// Anggota memulai / melanjutkan chat ke Customer Service. Thread baru masuk
  /// status "pending" (menunggu CS menerima). Anggota boleh terus mengirim
  /// pesan selagi menunggu; staff baru bisa membalas setelah menerima (ACC).
  sendUserMessage(actor, text, userName = '') {
    if (!actor || actor.role !== 'anggota') return { error: 'forbidden' };
    if (actor.status && actor.status !== 'active') return { error: 'forbidden' };
    const body = _sanitizeChatText(text);
    if (!body) return { error: 'empty' };
    if (!this._allowQuota(this.commentHits, `chat-${actor.id}`, 20, 60_000)) {
      return { error: 'rate_limited' };
    }
    let thread = this._findChatByUser(actor.id);
    const ts = this.now();
    if (!thread) {
      thread = {
        id: `chat-${Date.now()}-${randomBytes(2).toString('hex')}`,
        userId: actor.id,
        userName: _sanitizeChatText(userName, 120) || actor.id,
        initiatedBy: 'user',
        status: 'pending',
        requestReason: '',
        messages: [],
        createdAtMs: ts,
        lastMessageMs: ts,
        lastReadByUserMs: ts,
        lastReadByStaffMs: 0,
      };
      this.chats.unshift(thread);
    }
    // Selama CS belum menerima (atau pernah menolak), pesan anggota membuat
    // thread menunggu persetujuan CS lagi. Bila sudah open, tetap open.
    if (thread.status !== 'open') thread.status = 'pending';
    if (userName) thread.userName = _sanitizeChatText(userName, 120);
    thread.messages.push({
      id: `m-${Date.now()}-${randomBytes(2).toString('hex')}`,
      senderId: actor.id,
      senderRole: 'anggota',
      text: body,
      createdAtMs: ts,
    });
    thread.lastMessageMs = ts;
    thread.lastReadByUserMs = ts;
    this._save();
    return { chat: this._chatView(thread), thread };
  }

  /// Staff/admin mengirim pesan ke anggota. Hanya boleh bila thread sudah
  /// open (anggota memulai atau sudah menyetujui permintaan staff).
  sendStaffMessage(actor, userId, text) {
    if (!actor || (actor.role !== 'staff' && actor.role !== 'admin')) {
      return { error: 'forbidden' };
    }
    const body = _sanitizeChatText(text);
    if (!body) return { error: 'empty' };
    const thread = this._findChatByUser(userId);
    if (!thread) return { error: 'not_found' };
    if (thread.status !== 'open') return { error: 'awaiting_consent' };
    const ts = this.now();
    thread.messages.push({
      id: `m-${Date.now()}-${randomBytes(2).toString('hex')}`,
      senderId: actor.id,
      senderRole: actor.role,
      text: body,
      createdAtMs: ts,
    });
    thread.lastMessageMs = ts;
    thread.lastReadByStaffMs = ts;
    this._save();
    return { chat: this._chatView(thread), thread };
  }

  /// Cari thread + pesan untuk aksi edit/hapus, sekaligus cek izin.
  /// Pemilik pesan boleh mengelola miliknya; staff/admin boleh pesan apa pun.
  _findMessageForManage(actor, userId, messageId) {
    if (!actor) return { error: 'forbidden' };
    const isMod = actor.role === 'staff' || actor.role === 'admin';
    if (!isMod && actor.role !== 'anggota') return { error: 'forbidden' };
    const targetUserId = isMod ? userId : actor.id;
    const thread = this._findChatByUser(targetUserId);
    if (!thread) return { error: 'not_found' };
    const msg = (thread.messages || []).find((m) => m.id === messageId);
    if (!msg || msg.deletedAtMs) return { error: 'not_found' };
    if (!isMod && msg.senderId !== actor.id) return { error: 'forbidden' };
    return { thread, msg, targetUserId };
  }

  /// Edit satu pesan chat. Versi sebelum edit dicatat ke log aktivitas.
  editMessage(actor, userId, messageId, text) {
    const found = this._findMessageForManage(actor, userId, messageId);
    if (found.error) return found;
    const body = _sanitizeChatText(text);
    if (!body) return { error: 'empty' };
    const { thread, msg, targetUserId } = found;
    if (body !== msg.text) {
      const before = msg.text;
      msg.text = body;
      msg.editedAtMs = this.now();
      this.logActivity(
        'chat_edit',
        actor,
        `Edit pesan CS (sebelum: "${before}" -> "${body}")`,
      );
      this._save();
    }
    return { chat: this._chatView(thread), thread, userId: targetUserId };
  }

  /// Hapus satu pesan chat (soft-delete). Isi asli dicatat ke log aktivitas.
  deleteMessage(actor, userId, messageId) {
    const found = this._findMessageForManage(actor, userId, messageId);
    if (found.error) return found;
    const { thread, msg, targetUserId } = found;
    const before = msg.text;
    msg.deletedAtMs = this.now();
    msg.deletedByRole = actor.role || '';
    msg.text = '';
    this.logActivity('chat_delete', actor, `Hapus pesan CS (isi: "${before}")`);
    this._save();
    return { chat: this._chatView(thread), thread, userId: targetUserId };
  }

  /// Staff/admin menerima (accept) atau menolak (reject) permintaan chat dari
  /// anggota. Setelah diterima, thread menjadi open dan staff bisa membalas.
  respondChatRequest(actor, userId, accept) {
    if (!actor || (actor.role !== 'staff' && actor.role !== 'admin')) {
      return { error: 'forbidden' };
    }
    const thread = this._findChatByUser(userId);
    if (!thread || thread.status !== 'pending') return { error: 'not_found' };
    thread.status = accept ? 'open' : 'rejected';
    thread.lastMessageMs = this.now();
    this._save();
    return {
      chat: this._chatView(thread),
      thread,
      accepted: Boolean(accept),
      userId,
    };
  }

  /// Tandai pesan sudah dibaca oleh sisi yang membuka ('user' | 'staff').
  markChatRead(actor, userId) {
    if (!actor) return { error: 'forbidden' };
    const isMod = actor.role === 'staff' || actor.role === 'admin';
    const targetUserId = isMod ? userId : actor.id;
    if (!isMod && actor.role !== 'anggota') return { error: 'forbidden' };
    const thread = this._findChatByUser(targetUserId);
    if (!thread) return { error: 'not_found' };
    if (isMod) thread.lastReadByStaffMs = this.now();
    else thread.lastReadByUserMs = this.now();
    this._save();
    return { ok: true };
  }

  _notify(userId, type, message, extra = {}) {
    if (!userId) return;
    this.notifications.unshift({
      id: `n-${Date.now()}-${randomBytes(2).toString('hex')}`,
      userId,
      type,
      message,
      createdAgo: 'Baru saja',
      createdAtMs: this.now(),
      isRead: false,
      ...extra,
    });
  }

  /** Kirim satu notifikasi ke banyak anggota sekaligus (mis. lowongan baru). */
  notifyMembers(userIds, type, message, extra = {}) {
    if (!Array.isArray(userIds)) return;
    for (const uid of userIds) this._notify(uid, type, message, extra);
    if (userIds.length > 0) this._save();
  }

  addJob(actor, job) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const created = {
      ...job,
      flyerData:
        typeof job.flyerData === 'string'
          ? job.flyerData.slice(0, MAX_FLYER_CHARS)
          : '',
      deadlineMs: _sanitizeDeadlineMs(job.deadlineMs),
      ...sanitizeJobCriteria(job),
      id: job.id || `job-${Date.now()}-${randomBytes(2).toString('hex')}`,
      postedAgo: 'Baru saja',
      postedAtMs: this.now(),
    };
    this.jobs.unshift(created);
    this._save();
    return { job: created };
  }

  _sanitizeCompany(raw = {}, fallback = {}) {
    const name = String(raw.name ?? fallback.name ?? '').trim().slice(0, 120);
    const industry =
      String(raw.industry ?? fallback.industry ?? 'Umum').trim().slice(0, 100) || 'Umum';
    const location = String(raw.location ?? fallback.location ?? '').trim().slice(0, 120);
    const address = String(raw.address ?? fallback.address ?? location).trim().slice(0, 300);
    const employeeCount =
      String(raw.employeeCount ?? fallback.employeeCount ?? '-').trim().slice(0, 40) || '-';
    const foundedYear =
      String(raw.foundedYear ?? fallback.foundedYear ?? '-').trim().slice(0, 20) || '-';
    const website =
      String(raw.website ?? fallback.website ?? '-').trim().slice(0, 180) || '-';
    const about = String(raw.about ?? fallback.about ?? '').trim().slice(0, 2000);
    const alumniRaw = Number(raw.alumniCount ?? fallback.alumniCount ?? 0);
    const alumniCount = Number.isFinite(alumniRaw) ? Math.max(0, Math.round(alumniRaw)) : 0;
    const isOfficialPartner =
      typeof raw.isOfficialPartner === 'boolean'
        ? raw.isOfficialPartner
        : Boolean(fallback.isOfficialPartner ?? true);
    const badgeLabel =
      String(
        raw.badgeLabel ??
          fallback.badgeLabel ??
          (isOfficialPartner ? 'Mitra Resmi MoU' : 'Alumni Referral'),
      )
        .trim()
        .slice(0, 60) || (isOfficialPartner ? 'Mitra Resmi MoU' : 'Alumni Referral');
    const mouNumber = String(raw.mouNumber ?? fallback.mouNumber ?? '').trim().slice(0, 120);
    const words = name
      .split(/\s+/)
      .filter((w) => w && w.toUpperCase() !== 'PT' && w.toUpperCase() !== 'CV');
    const autoInitials = words
      .slice(0, 2)
      .map((w) => w[0].toUpperCase())
      .join('') || (name ? name[0].toUpperCase() : 'PT');
    const logoText = String(raw.logoText ?? fallback.logoText ?? autoInitials).trim().slice(0, 6) || autoInitials;
    const logoSubtext =
      String(raw.logoSubtext ?? fallback.logoSubtext ?? (words[0] || name).toUpperCase())
        .trim()
        .slice(0, 18);
    const colorRaw = Number(raw.logoColor ?? fallback.logoColor ?? 0xffc62828);
    const logoColor = Number.isFinite(colorRaw) ? (colorRaw >>> 0) : 0xffc62828;
    const rawLogoImg =
      typeof raw.logoImage === 'string'
        ? raw.logoImage.trim()
        : typeof fallback.logoImage === 'string'
          ? fallback.logoImage.trim()
          : '';
    const logoImage =
      rawLogoImg.startsWith('data:image/') && rawLogoImg.length <= 400_000
        ? rawLogoImg
        : '';
    return {
      name,
      industry,
      location,
      address,
      employeeCount,
      foundedYear,
      website,
      about,
      alumniCount,
      isOfficialPartner,
      badgeLabel,
      mouNumber,
      logoText,
      logoSubtext,
      logoColor,
      logoImage,
    };
  }

  addCompany(actor, company) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const clean = this._sanitizeCompany(company);
    if (!clean.name) return { error: 'invalid_company' };
    const created = {
      ...clean,
      id:
        typeof company?.id === 'string' && company.id.trim()
          ? company.id.trim()
          : `pt-${Date.now()}-${randomBytes(2).toString('hex')}`,
    };
    this.companies.unshift(created);
    this._save();
    return { company: created };
  }

  updateCompany(actor, companyId, patch) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const idx = this.companies.findIndex((c) => c.id === companyId);
    if (idx < 0) return { error: 'not_found' };
    const clean = this._sanitizeCompany(patch, this.companies[idx]);
    if (!clean.name) return { error: 'invalid_company' };
    const updated = { ...this.companies[idx], ...clean, id: companyId };
    this.companies[idx] = updated;
    this.jobs = this.jobs.map((j) =>
      j.companyId === companyId
        ? {
            ...j,
            company: updated.name,
            badgeLabel: updated.badgeLabel,
            logoText: updated.logoText,
            logoSubtext: updated.logoSubtext,
            logoColor: updated.logoColor,
            logoImage: updated.logoImage,
          }
        : j,
    );
    this._save();
    return { company: updated };
  }

  deleteCompany(actor, companyId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const before = this.companies.length;
    this.companies = this.companies.filter((c) => c.id !== companyId);
    if (this.companies.length === before) return { error: 'not_found' };
    this._save();
    return { ok: true };
  }

  updateJob(actor, jobId, patch) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const idx = this.jobs.findIndex((j) => j.id === jobId);
    if (idx < 0) return { error: 'not_found' };
    const safePatch = { ...patch };
    if ('flyerData' in safePatch) {
      safePatch.flyerData =
        typeof safePatch.flyerData === 'string'
          ? safePatch.flyerData.slice(0, MAX_FLYER_CHARS)
          : '';
    }
    if ('deadlineMs' in safePatch) {
      safePatch.deadlineMs = _sanitizeDeadlineMs(safePatch.deadlineMs);
    }
    if ('minEducation' in safePatch || 'majors' in safePatch) {
      Object.assign(
        safePatch,
        sanitizeJobCriteria({ ...this.jobs[idx], ...safePatch }),
      );
    }
    this.jobs[idx] = { ...this.jobs[idx], ...safePatch, id: jobId };
    this._save();
    return { job: this.jobs[idx] };
  }

  /// Isi stempel waktu (*AtMs) untuk data lama yang tersimpan sebelum field
  /// timestamp ditambahkan, supaya label "Baru saja" ikut menua secara nyata.
  _backfillLegacyTimestamps() {
    let changed = false;
    const backfillField = (item, field) => {
      if (!item || typeof item !== 'object') return 0;
      const existing = Number(item[field] ?? 0);
      if (Number.isFinite(existing) && existing > 0) return existing;
      const fromId = _extractMsFromId(item.id);
      if (fromId > 0) {
        item[field] = fromId;
        changed = true;
        return fromId;
      }
      return 0;
    };

    for (const job of this.jobs) backfillField(job, 'postedAtMs');
    for (const report of this.reports) backfillField(report, 'createdAtMs');
    for (const notif of this.notifications) backfillField(notif, 'createdAtMs');

    for (const post of this.posts) {
      if (!post || typeof post !== 'object') continue;
      let earliestCommentMs = 0;
      if (Array.isArray(post.comments)) {
        for (const c of post.comments) {
          const cms = backfillField(c, 'createdAtMs');
          if (cms > 0 && (earliestCommentMs === 0 || cms < earliestCommentMs)) {
            earliestCommentMs = cms;
          }
        }
      }
      const postMs = backfillField(post, 'createdAtMs');
      if (
        postMs <= 0 &&
        earliestCommentMs > 0 &&
        (!post.createdAgo || post.createdAgo === 'Baru saja')
      ) {
        post.createdAtMs = earliestCommentMs;
        changed = true;
      }
    }
    return changed;
  }

  _pruneOrphanedJobRefs() {
    const liveJobIds = new Set(this.jobs.map((j) => j.id));
    let changed = false;
    for (const [uid, apps] of Object.entries(this.applicationsByUser)) {
      const kept = (Array.isArray(apps) ? apps : []).filter((a) =>
        liveJobIds.has(a?.job?.id),
      );
      if (kept.length !== (apps?.length ?? 0)) {
        changed = true;
        if (kept.length > 0) this.applicationsByUser[uid] = kept;
        else delete this.applicationsByUser[uid];
      }
    }
    for (const [uid, saved] of Object.entries(this.savedByUser)) {
      const kept = (Array.isArray(saved) ? saved : []).filter((id) =>
        liveJobIds.has(id),
      );
      if (kept.length !== (saved?.length ?? 0)) {
        changed = true;
        if (kept.length > 0) this.savedByUser[uid] = kept;
        else delete this.savedByUser[uid];
      }
    }
    return changed;
  }

  deleteJob(actor, jobId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    this.jobs = this.jobs.filter((j) => j.id !== jobId);
    this._pruneOrphanedJobRefs();
    this.notifications = this.notifications.filter((n) => n.jobId !== jobId);
    delete this.jobViewsByJob[jobId];
    this._save();
    return { ok: true };
  }

  _sanitizeModules(rawModules, syllabusFallback = []) {
    if (Array.isArray(rawModules)) {
      return rawModules
        .filter((m) => m && typeof m === 'object' && String(m.title ?? '').trim())
        .slice(0, 50)
        .map((m, idx) => ({
          id:
            String(m.id ?? '').trim() ||
            `mod-${idx + 1}-${randomBytes(2).toString('hex')}`,
          title: String(m.title ?? '').trim().slice(0, 140),
          description: String(m.description ?? '').trim().slice(0, 800),
          materialUrl: String(m.materialUrl ?? '').trim().slice(0, 500),
          materialContent: String(m.materialContent ?? '').trim().slice(0, 8000),
          hasTask: Boolean(m.hasTask),
          taskPrompt: String(m.taskPrompt ?? '').trim().slice(0, 1200),
        }));
    }
    return syllabusFallback.slice(0, 50).map((title, idx) => ({
      id: `mod-${idx + 1}`,
      title,
      description: '',
      materialUrl: '',
      materialContent: '',
      hasTask: false,
      taskPrompt: '',
    }));
  }

  _sanitizeTraining(raw = {}, fallback = {}) {
    const title = String(raw.title ?? fallback.title ?? '').trim().slice(0, 140);
    const category =
      String(raw.category ?? fallback.category ?? 'Umum').trim().slice(0, 60) || 'Umum';
    const bannerHeadline =
      String(raw.bannerHeadline ?? fallback.bannerHeadline ?? title).trim().slice(0, 140) || title;
    const instructor = String(raw.instructor ?? fallback.instructor ?? '').trim().slice(0, 100);
    const duration = String(raw.duration ?? fallback.duration ?? '').trim().slice(0, 60);
    const badgeLabel =
      String(raw.badgeLabel ?? fallback.badgeLabel ?? 'Gratis').trim().slice(0, 40) || 'Gratis';
    const summary = String(raw.summary ?? fallback.summary ?? '').trim().slice(0, 2000);
    const syllabusRaw = Array.isArray(raw.syllabus)
      ? raw.syllabus
      : Array.isArray(fallback.syllabus)
        ? fallback.syllabus
        : [];
    const syllabusClean = syllabusRaw
      .map((s) => String(s ?? '').trim())
      .filter(Boolean)
      .slice(0, 50);
    const rawModulesInput = Array.isArray(raw.modules)
      ? raw.modules
      : Array.isArray(fallback.modules)
        ? fallback.modules
        : null;
    const modules = this._sanitizeModules(rawModulesInput, syllabusClean);
    const syllabus = modules.length > 0 ? modules.map((m) => m.title) : syllabusClean;
    const darkBanner =
      typeof raw.darkBanner === 'boolean' ? raw.darkBanner : Boolean(fallback.darkBanner ?? true);
    const parsedCount = Number(raw.lessonsCount ?? fallback.lessonsCount);
    const lessonsCount =
      modules.length > 0
        ? modules.length
        : Number.isFinite(parsedCount) && parsedCount > 0
          ? Math.min(100, Math.round(parsedCount))
          : syllabus.length;
    const progressRaw = Number(raw.progress ?? fallback.progress ?? 0);
    const progress = Number.isFinite(progressRaw) ? Math.min(1, Math.max(0, progressRaw)) : 0;
    const flyerRaw =
      typeof raw.flyerData === 'string'
        ? raw.flyerData
        : typeof fallback.flyerData === 'string'
          ? fallback.flyerData
          : '';
    const flyerData = flyerRaw.slice(0, MAX_FLYER_CHARS);
    return {
      title,
      category,
      bannerHeadline,
      instructor,
      duration,
      badgeLabel,
      darkBanner,
      progress,
      lessonsCount,
      summary,
      syllabus,
      modules,
      flyerData,
    };
  }

  addTraining(actor, training) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const clean = this._sanitizeTraining(training);
    if (!clean.title) return { error: 'invalid_training' };
    const created = {
      ...clean,
      id:
        typeof training?.id === 'string' && training.id.trim()
          ? training.id.trim()
          : `tr-${Date.now()}-${randomBytes(2).toString('hex')}`,
    };
    this.trainings.unshift(created);
    this._save();
    return { training: created };
  }

  updateTraining(actor, trainingId, patch) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const idx = this.trainings.findIndex((t) => t.id === trainingId);
    if (idx < 0) return { error: 'not_found' };
    const clean = this._sanitizeTraining(patch, this.trainings[idx]);
    if (!clean.title) return { error: 'invalid_training' };
    this.trainings[idx] = { ...this.trainings[idx], ...clean, id: trainingId };
    this._save();
    return { training: this.trainings[idx] };
  }

  deleteTraining(actor, trainingId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const before = this.trainings.length;
    this.trainings = this.trainings.filter((t) => t.id !== trainingId);
    if (this.trainings.length === before) return { error: 'not_found' };
    this.trainingSubmissions = this.trainingSubmissions.filter(
      (s) => s.trainingId !== trainingId,
    );
    for (const uid of Object.keys(this.trainingProgressByUser)) {
      if (this.trainingProgressByUser[uid]?.[trainingId]) {
        delete this.trainingProgressByUser[uid][trainingId];
      }
    }
    this._save();
    return { ok: true };
  }

  /// Anggota mendaftar ke sebuah pelatihan (#4). Idempoten: mendaftar dua kali
  /// tidak menimbulkan error, tetap satu entri.
  registerTraining(actor, trainingId) {
    if (!actor || actor.role !== 'anggota') return { error: 'forbidden' };
    if (actor.status && actor.status !== 'active') return { error: 'forbidden' };
    const training = this.trainings.find((t) => t.id === trainingId);
    if (!training) return { error: 'not_found' };
    const list = this.trainingRegistrationsByUser[actor.id] ?? [];
    if (!list.includes(trainingId)) {
      this.trainingRegistrationsByUser[actor.id] = [...list, trainingId];
      this.logActivity('training', actor, `Mendaftar pelatihan "${training.title}"`);
      this._save();
    }
    return { ok: true, registeredTrainingIds: this.trainingRegistrationsByUser[actor.id] };
  }

  /// Anggota membatalkan pendaftaran pelatihan.
  withdrawTraining(actor, trainingId, reason = '') {
    if (!actor || actor.role !== 'anggota') return { error: 'forbidden' };
    const list = this.trainingRegistrationsByUser[actor.id] ?? [];
    if (!list.includes(trainingId)) return { error: 'not_found' };
    const cleanReason = _sanitizeChatText(reason, 500);
    // Alasan wajib (aturan pembatalan 7.3 — berlaku untuk pelatihan juga).
    if (!cleanReason) return { error: 'reason_required' };
    this.trainingRegistrationsByUser[actor.id] = list.filter((id) => id !== trainingId);
    const training = this.trainings.find((t) => t.id === trainingId);
    // Catat pembatalan untuk panel admin (tanpa perlu persetujuan staff).
    this.cancellations.unshift({
      id: `cxl-${Date.now()}-${randomBytes(2).toString('hex')}`,
      type: 'pelatihan',
      userId: actor.id,
      userName: _sanitizeChatText(actor.name ?? '', 120) || actor.id,
      jobId: trainingId,
      jobTitle: _sanitizeChatText(training?.title ?? '', 160),
      company: '',
      reason: cleanReason,
      createdAtMs: this.now(),
    });
    if (this.cancellations.length > 500) this.cancellations.length = 500;
    this._save();
    this.logActivity(
      'cancel',
      actor,
      `Membatalkan pelatihan "${training?.title ?? ''}"`,
    );
    return { ok: true, registeredTrainingIds: this.trainingRegistrationsByUser[actor.id] };
  }

  completeTrainingModule(actor, trainingId, moduleId, completed = true) {
    if (!actor) return { error: 'unauthorized' };
    const training = this.trainings.find((t) => t.id === trainingId);
    if (!training) return { error: 'not_found' };
    if (!moduleId) return { error: 'invalid_module' };
    const userProg = { ...(this.trainingProgressByUser[actor.id] ?? {}) };
    const set = new Set(userProg[trainingId] ?? []);
    if (completed) set.add(moduleId);
    else set.delete(moduleId);
    userProg[trainingId] = [...set];
    this.trainingProgressByUser[actor.id] = userProg;
    this._save();
    return { completedModuleIds: userProg[trainingId] };
  }

  submitTrainingTask(actor, trainingId, moduleId, payload = {}) {
    if (!actor || actor.status !== 'active') return { error: 'forbidden' };
    const training = this.trainings.find((t) => t.id === trainingId);
    if (!training) return { error: 'not_found' };
    if (!moduleId) return { error: 'invalid_module' };

    const note = String(payload.note ?? '').trim().slice(0, 3000);
    const linkUrl = String(payload.linkUrl ?? '').trim().slice(0, 500);
    const fileName = String(payload.fileName ?? '').trim().slice(0, 140);
    const mimeType = String(payload.mimeType ?? '').trim().slice(0, 120);
    const sizeBytes = Number(payload.sizeBytes ?? 0);
    const rawFileData = typeof payload.fileData === 'string' ? payload.fileData.trim() : '';
    if (rawFileData.length > 2_200_000) return { error: 'file_too_large' };

    const existingIdx = this.trainingSubmissions.findIndex(
      (s) => s.trainingId === trainingId && s.moduleId === moduleId && s.userId === actor.id,
    );
    const prev = existingIdx >= 0 ? this.trainingSubmissions[existingIdx] : null;
    const fileData = rawFileData || (payload.keepExistingFile && prev ? prev.fileData : '');

    if (!note && !linkUrl && !fileData) {
      return { error: 'empty_submission' };
    }

    const entry = {
      id: prev?.id || `sub-${Date.now()}-${randomBytes(2).toString('hex')}`,
      trainingId,
      moduleId,
      userId: actor.id,
      userName: actor.name,
      userEmail: actor.email || '',
      note,
      linkUrl,
      fileName: fileData ? fileName || prev?.fileName || 'tugas' : '',
      mimeType: fileData ? mimeType || prev?.mimeType || 'application/octet-stream' : '',
      sizeBytes: fileData
        ? Number.isFinite(sizeBytes) && sizeBytes > 0
          ? Math.round(sizeBytes)
          : prev?.sizeBytes ?? 0
        : 0,
      fileData,
      status: 'submitted',
      score: null,
      feedback: '',
      submittedAt: new Date(this.now()).toISOString(),
      gradedAt: '',
      gradedBy: '',
    };

    if (existingIdx >= 0) {
      this.trainingSubmissions[existingIdx] = entry;
    } else {
      this.trainingSubmissions.unshift(entry);
    }
    this._save();
    return { submission: this._publicSubmission(entry) };
  }

  getSubmissionFile(actor, trainingId, submissionId) {
    if (!actor) return { error: 'unauthorized' };
    const sub = this.trainingSubmissions.find(
      (s) => s.trainingId === trainingId && s.id === submissionId,
    );
    if (!sub) return { error: 'not_found' };
    const isMod = actor.role === 'admin' || actor.role === 'staff';
    if (!isMod && sub.userId !== actor.id) return { error: 'forbidden' };
    return {
      submission: {
        ...this._publicSubmission(sub),
        fileData: sub.fileData || '',
      },
    };
  }

  gradeTrainingSubmission(actor, trainingId, submissionId, payload = {}) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const idx = this.trainingSubmissions.findIndex(
      (s) => s.trainingId === trainingId && s.id === submissionId,
    );
    if (idx < 0) return { error: 'not_found' };

    const status = ['submitted', 'revision', 'passed'].includes(payload.status)
      ? payload.status
      : 'passed';
    const rawScore = payload.score;
    const score =
      rawScore === null || rawScore === undefined || rawScore === ''
        ? null
        : Math.max(0, Math.min(100, Math.round(Number(rawScore))));
    if (score !== null && !Number.isFinite(score)) return { error: 'invalid_score' };
    const feedback = String(payload.feedback ?? '').trim().slice(0, 1500);

    const prev = this.trainingSubmissions[idx];
    const updated = {
      ...prev,
      status,
      score,
      feedback,
      gradedAt: new Date(this.now()).toISOString(),
      gradedBy: actor.name,
    };
    this.trainingSubmissions[idx] = updated;

    if (status === 'passed') {
      const userProg = { ...(this.trainingProgressByUser[prev.userId] ?? {}) };
      const set = new Set(userProg[trainingId] ?? []);
      set.add(prev.moduleId);
      userProg[trainingId] = [...set];
      this.trainingProgressByUser[prev.userId] = userProg;
    }

    const trainingTitle =
      this.trainings.find((t) => t.id === trainingId)?.title || 'kelas pelatihan';
    const statusLabel =
      status === 'passed' ? 'Lulus' : status === 'revision' ? 'Perlu revisi' : 'Dinilai';
    const scorePart = score !== null ? ` (Nilai: ${score})` : '';
    this._notify(
      prev.userId,
      'training',
      `Tugas pada "${trainingTitle}" berstatus ${statusLabel}${scorePart}.`,
      { trainingId, moduleId: prev.moduleId },
    );

    this._save();
    return { submission: this._publicSubmission(updated) };
  }

  toggleSave(actor, jobId) {
    if (!actor) return { error: 'unauthorized' };
    const list = new Set(this.savedByUser[actor.id] ?? []);
    if (list.has(jobId)) list.delete(jobId);
    else list.add(jobId);
    this.savedByUser[actor.id] = [...list];
    this._save();
    return { savedJobIds: this.savedByUser[actor.id] };
  }

  applyJob(actor, jobId, coverLetter = null) {
    if (!actor || actor.status !== 'active' || actor.role !== 'anggota') {
      return { error: 'forbidden' };
    }
    const job = this.jobs.find((j) => j.id === jobId);
    if (!job) return { error: 'not_found' };
    const deadlineMs = _sanitizeDeadlineMs(job.deadlineMs);
    if (deadlineMs && this.now() > deadlineMs) return { error: 'closed' };
    const apps = this.applicationsByUser[actor.id] ?? [];
    if (apps.some((a) => a.job?.id === jobId)) return { error: 'already_applied' };
    const cover = _sanitizeCoverLetter(coverLetter);
    const entry = {
      job,
      status: 'Terkirim',
      appliedAt: 'Baru saja',
      appliedAtMs: this.now(),
      stepIndex: 0,
      ...(cover ? { coverLetter: cover } : {}),
    };
    this.applicationsByUser[actor.id] = [entry, ...apps];
    this._save();
    this.logActivity('apply', actor, `Melamar lowongan "${job.title}"`);
    // Jangan kirim balik data base64 besar ke klien yang melamar.
    const { coverLetter: _c, ...safeEntry } = entry;
    return {
      application: { ...safeEntry, coverLetterName: cover ? cover.name : '' },
    };
  }

  /** Ambil lampiran surat lamaran seorang pelamar (khusus admin/staff). */
  applicantCoverLetter(actor, userId, jobId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const apps = this.applicationsByUser[String(userId || '')];
    if (!apps) return { error: 'not_found' };
    const app = apps.find((a) => a.job?.id === jobId);
    if (!app || !app.coverLetter?.data) return { error: 'not_found' };
    return { coverLetter: app.coverLetter };
  }

  withdrawApplication(actor, jobId, reason = '') {
    if (!actor || actor.role !== 'anggota') return { error: 'forbidden' };
    const applications = this.applicationsByUser[actor.id] ?? [];
    const index = applications.findIndex((application) => application.job?.id === jobId);
    if (index < 0) return { error: 'not_found' };
    const submittedAt = Number(applications[index].appliedAtMs ?? 0);
    if (submittedAt && this.now() - submittedAt >= 24 * 60 * 60 * 1000) {
      return { error: 'withdrawal_window_closed' };
    }
    const cleanReason = _sanitizeChatText(reason, 500);
    // Alasan wajib (sesuai aturan pembatalan).
    if (!cleanReason) return { error: 'reason_required' };
    const withdrawn = applications[index];
    applications.splice(index, 1);
    this.applicationsByUser[actor.id] = [...applications];
    // Catat pembatalan untuk panel admin (tanpa perlu persetujuan staff).
    this.cancellations.unshift({
      id: `cxl-${Date.now()}-${randomBytes(2).toString('hex')}`,
      type: 'lamaran',
      userId: actor.id,
      userName: _sanitizeChatText(actor.name ?? '', 120) || actor.id,
      jobId,
      jobTitle: _sanitizeChatText(withdrawn?.job?.title ?? '', 160),
      company: _sanitizeChatText(withdrawn?.job?.company ?? '', 160),
      reason: cleanReason,
      createdAtMs: this.now(),
    });
    if (this.cancellations.length > 500) this.cancellations.length = 500;
    this._save();
    this.logActivity(
      'cancel',
      actor,
      `Membatalkan lamaran "${withdrawn?.job?.title ?? ''}"`,
    );
    return { ok: true, cancellation: this.cancellations[0] };
  }

  /**
   * Anggota sendiri yang mengonfirmasi tahap lamarannya (Review HR ->
   * Wawancara -> Penawaran) beserta hasil akhirnya. Setelah berkas dikirim
   * staff ke perusahaan, komunikasi berlangsung antara perusahaan & pelamar,
   * jadi staff/admin tidak lagi mengubah status.
   */
  updateMyApplicationStatus(actor, jobId, status) {
    if (!actor || actor.role !== 'anggota') return { error: 'forbidden' };
    const applications = this.applicationsByUser[actor.id] ?? [];
    const index = applications.findIndex((application) => application.job?.id === jobId);
    if (index < 0) return { error: 'not_found' };
    const current = applications[index];
    if (FINAL_APPLICATION_STATUSES.includes(current.status)) {
      return { error: 'final' };
    }
    const step = Number(current.stepIndex ?? 0);
    const clean = String(status || '').trim();
    const target = APPLICATION_STAGES.indexOf(clean);
    let next;
    if (target >= 0) {
      // Hanya maju; tahap boleh dilompati (mis. langsung dipanggil wawancara).
      if (target <= step) return { error: 'invalid_status' };
      next = { ...current, status: clean, stepIndex: target };
    } else if (clean === 'Diterima') {
      if (step < 2) return { error: 'invalid_status' };
      next = { ...current, status: 'Diterima', stepIndex: 3 };
    } else if (clean === 'Tidak diterima' || clean === 'Ditolak') {
      // Bisa tidak lolos di tahap mana pun; progres berhenti di tahap terakhir.
      next = { ...current, status: 'Ditolak', stepIndex: step };
    } else {
      return { error: 'invalid_status' };
    }
    applications[index] = next;
    this.applicationsByUser[actor.id] = [...applications];
    this._save();
    return { application: next };
  }

  /** Semua lamaran lintas anggota (untuk admin/staff). */
  /** Catat anggota membuka detail lowongan (unik per anggota). */
  recordJobView(actor, jobId) {
    if (!actor || actor.role !== 'anggota') return { error: 'forbidden' };
    if (!this.jobs.some((j) => j.id === jobId)) return { error: 'not_found' };
    const viewers = this.jobViewsByJob[jobId] ?? [];
    if (viewers.includes(actor.id)) return { counted: false };
    this.jobViewsByJob[jobId] = [...viewers, actor.id];
    this._save();
    return { counted: true };
  }

  /**
   * Statistik per lowongan untuk staff/admin: dilihat, disimpan, dilamar, dan
   * sebaran tahap lamaran. `eligibleFor(job)` opsional menghitung anggota cocok.
   */
  jobStats(actor, { eligibleFor } = {}) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const stats = this.jobs.map((job) => {
      const stages = Object.fromEntries(
        [...APPLICATION_STAGES, 'Diterima', 'Ditolak'].map((s) => [s, 0]),
      );
      let applicants = 0;
      for (const apps of Object.values(this.applicationsByUser)) {
        const app = (apps ?? []).find((a) => a?.job?.id === job.id);
        if (!app) continue;
        applicants += 1;
        const status = app.status ?? 'Terkirim';
        stages[status in stages ? status : 'Terkirim'] += 1;
      }
      let saves = 0;
      for (const ids of Object.values(this.savedByUser)) {
        if (Array.isArray(ids) && ids.includes(job.id)) saves += 1;
      }
      const cancellations = this.cancellations.filter(
        (c) => c?.jobId === job.id && c?.type !== 'pelatihan',
      ).length;
      return {
        jobId: job.id,
        title: job.title ?? '',
        company: job.company ?? '',
        postedAtMs: job.postedAtMs ?? 0,
        deadlineMs: _sanitizeDeadlineMs(job.deadlineMs),
        views: (this.jobViewsByJob[job.id] ?? []).length,
        saves,
        applicants,
        cancellations,
        stages,
        ...(eligibleFor ? { eligible: eligibleFor(job) } : {}),
      };
    });
    return { stats };
  }

  allApplications() {
    const liveJobIds = new Set(this.jobs.map((j) => j.id));
    const out = [];
    for (const [userId, apps] of Object.entries(this.applicationsByUser)) {
      for (const a of apps) {
        if (!liveJobIds.has(a.job?.id)) continue;
        out.push({
          userId,
          jobId: a.job?.id ?? '',
          jobTitle: a.job?.title ?? '',
          company: a.job?.company ?? '',
          status: a.status ?? 'Terkirim',
          appliedAt: a.appliedAt ?? '',
          appliedAtMs: a.appliedAtMs ?? 0,
          stepIndex: a.stepIndex ?? 0,
          coverLetterName: a.coverLetter?.name ?? '',
        });
      }
    }
    return out;
  }

  /**
   * Dulu admin/staff mengubah status lamaran. Kini tahap lamaran dikonfirmasi
   * anggota sendiri (lihat updateMyApplicationStatus), jadi jalur ini ditolak.
   */
  setApplicationStatus(actor) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    return { error: 'member_managed' };
  }

  /// Catat satu aktivitas sistem untuk panel log admin (#7.2).
  /// `type`: login | password | whatsapp | email | post. `detail`: ringkasan.
  logActivity(type, actor, detail = '') {
    if (!actor) return;
    this.activityLog.unshift({
      id: `log-${Date.now()}-${randomBytes(2).toString('hex')}`,
      type: _sanitizeChatText(type, 20) || 'lain',
      actorId: actor.id || '',
      actorName: _sanitizeChatText(actor.name ?? '', 120) || actor.id || 'Sistem',
      actorRole: actor.role || '',
      detail: _sanitizeChatText(detail, 300),
      atMs: this.now(),
    });
    // Batasi agar file data tidak membengkak tanpa batas.
    if (this.activityLog.length > 1000) this.activityLog.length = 1000;
    this._save();
  }

  createPost(actor, { content, category, media = [] }) {
    if (!actor || actor.status !== 'active') return { error: 'forbidden' };
    const text = String(content ?? '').trim();
    const mediaList = Array.isArray(media) ? media : [];
    if (!text && mediaList.length === 0) return { error: 'invalid_fields' };
    if (text.length > MAX_POST_LENGTH) return { error: 'too_long' };
    if (mediaList.length > MAX_POST_MEDIA) return { error: 'too_many_media' };
    const safeMedia = [];
    for (const item of mediaList) {
      if (!item || typeof item !== 'object') continue;
      const type = item.type === 'video' ? 'video' : 'image';
      const entry = { type };
      if (typeof item.assetPath === 'string' && item.assetPath.length <= 200) {
        entry.assetPath = item.assetPath;
      }
      if (type === 'image' && typeof item.data === 'string' && item.data.length > 0) {
        if (item.data.length > 950_000) return { error: 'media_too_large' };
        entry.data = item.data;
      }
      if (entry.assetPath || entry.data) safeMedia.push(entry);
    }
    if (!text && safeMedia.length === 0) return { error: 'invalid_fields' };
    if (actor.role !== 'admin' && actor.role !== 'staff') {
      const ownCount = this.posts.filter((p) => p.authorId === actor.id).length;
      if (ownCount >= MAX_POSTS_PER_USER) return { error: 'quota_exceeded' };
      if (!this._allowQuota(this.postHits, actor.id, MAX_POSTS_PER_WINDOW, POST_WINDOW_MS)) {
        return { error: 'rate_limited' };
      }
    }
    const post = {
      id: `post-${Date.now()}-${randomBytes(2).toString('hex')}`,
      authorId: actor.id,
      authorName: actor.name,
      category: actor.role === 'admin' || actor.role === 'staff' ? 'pengumuman' : (category || 'berbagi'),
      createdAgo: 'Baru saja',
      createdAtMs: this.now(),
      content: text,
      likedBy: [],
      comments: [],
      media: safeMedia,
    };
    this.posts.unshift(post);
    this._save();
    this.logActivity(
      'post',
      actor,
      `Membuat ${post.category === 'pengumuman' ? 'pengumuman' : 'postingan'}`,
    );
    return { post };
  }

  deletePost(actor, postId) {
    if (!actor) return { error: 'unauthorized' };
    const post = this.posts.find((p) => p.id === postId);
    if (!post) return { error: 'not_found' };
    // Keamanan: hanya admin/staff yang boleh menghapus postingan.
    // Anggota (termasuk penulis) tidak bisa menghapus.
    const canDelete = actor.role === 'admin' || actor.role === 'staff';
    if (!canDelete) return { error: 'forbidden' };
    this.posts = this.posts.filter((p) => p.id !== postId);
    for (let i = 0; i < this.reports.length; i++) {
      if (this.reports[i].postId === postId && this.reports[i].status === 'pending') {
        this.reports[i] = { ...this.reports[i], status: 'actioned' };
      }
    }
    if (actor.id !== post.authorId && (actor.role === 'admin' || actor.role === 'staff')) {
      this._notify(
        post.authorId,
        'moderation',
        `Postinganmu dihapus oleh ${actor.role === 'admin' ? 'admin' : 'staff'} karena tidak sesuai ketentuan PAMAS.`,
        { postId },
      );
    }
    this._save();
    this.logActivity(
      'post_delete',
      actor,
      `Menghapus postingan ${post.authorName ? 'milik ' + post.authorName : ''}`.trim(),
    );
    return { ok: true };
  }

  toggleLike(actor, postId) {
    if (!actor) return { error: 'unauthorized' };
    const idx = this.posts.findIndex((p) => p.id === postId);
    if (idx < 0) return { error: 'not_found' };
    const likes = new Set(this.posts[idx].likedBy ?? []);
    const liked = !likes.has(actor.id);
    if (liked) likes.add(actor.id);
    else likes.delete(actor.id);
    this.posts[idx] = { ...this.posts[idx], likedBy: [...likes] };
    if (liked && this.posts[idx].authorId !== actor.id) {
      this._notify(this.posts[idx].authorId, 'like', `${actor.name} menyukai postinganmu.`, { postId });
    }
    this._save();
    return { post: this.posts[idx] };
  }

  addComment(actor, postId, text) {
    if (!actor || actor.status !== 'active') return { error: 'forbidden' };
    const body = String(text ?? '').trim();
    if (!body) return { error: 'invalid_fields' };
    if (body.length > MAX_COMMENT_LENGTH) return { error: 'too_long' };
    if (
      actor.role !== 'admin' &&
      actor.role !== 'staff' &&
      !this._allowQuota(this.commentHits, actor.id, MAX_COMMENTS_PER_WINDOW, COMMENT_WINDOW_MS)
    ) {
      return { error: 'rate_limited' };
    }
    const idx = this.posts.findIndex((p) => p.id === postId);
    if (idx < 0) return { error: 'not_found' };
    const comment = {
      id: `c-${Date.now()}-${randomBytes(2).toString('hex')}`,
      authorId: actor.id,
      authorName: actor.name,
      text: body,
      createdAgo: 'Baru saja',
      createdAtMs: this.now(),
    };
    const comments = [...(this.posts[idx].comments ?? []), comment];
    this.posts[idx] = { ...this.posts[idx], comments };
    if (this.posts[idx].authorId !== actor.id) {
      const preview = body.length > 60 ? `${body.slice(0, 60)}…` : body;
      this._notify(
        this.posts[idx].authorId,
        'comment',
        `${actor.name} mengomentari postinganmu: "${preview}"`,
        { postId },
      );
    }
    this._save();
    this.logActivity('comment', actor, 'Mengomentari sebuah postingan');
    return { post: this.posts[idx] };
  }

  deleteComment(actor, postId, commentId) {
    if (!actor) return { error: 'unauthorized' };
    const idx = this.posts.findIndex((p) => p.id === postId);
    if (idx < 0) return { error: 'not_found' };
    const post = this.posts[idx];
    const comments = post.comments ?? [];
    const comment = comments.find((c) => c.id === commentId);
    if (!comment) return { error: 'not_found' };
    const canDelete =
      actor.role === 'admin' ||
      actor.role === 'staff' ||
      comment.authorId === actor.id ||
      post.authorId === actor.id;
    if (!canDelete) return { error: 'forbidden' };
    this.posts[idx] = {
      ...post,
      comments: comments.filter((c) => c.id !== commentId),
    };
    this._save();
    return { post: this.posts[idx] };
  }

  reportPost(actor, postId, { reason, note = '' }) {
    if (!actor || actor.role === 'admin' || actor.role === 'staff') {
      return { error: 'forbidden' };
    }
    const post = this.posts.find((p) => p.id === postId);
    if (!post || post.authorId === actor.id) return { error: 'forbidden' };
    if (this.reports.some((r) => r.postId === postId && r.reporterId === actor.id)) {
      return { error: 'already_reported' };
    }
    const report = {
      id: `r-${Date.now()}-${randomBytes(2).toString('hex')}`,
      postId,
      reporterId: actor.id,
      reporterName: actor.name,
      reason: String(reason || '').trim(),
      note: String(note || '').trim(),
      createdAgo: 'Baru saja',
      createdAtMs: this.now(),
      status: 'pending',
    };
    this.reports.unshift(report);
    this._save();
    return { report };
  }

  dismissReports(actor, postId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    for (let i = 0; i < this.reports.length; i++) {
      if (this.reports[i].postId === postId && this.reports[i].status === 'pending') {
        this.reports[i] = { ...this.reports[i], status: 'dismissed' };
      }
    }
    this._save();
    return { ok: true };
  }

  markNotificationsRead(actor) {
    if (!actor) return { error: 'unauthorized' };
    for (let i = 0; i < this.notifications.length; i++) {
      if (this.notifications[i].userId === actor.id) {
        this.notifications[i] = { ...this.notifications[i], isRead: true };
      }
    }
    this._save();
    return { ok: true };
  }

  removeUserData(userId) {
    if (!userId) return;
    let changed = false;
    const prevPostsLen = this.posts.length;
    this.posts = this.posts
      .filter((p) => p.authorId !== userId)
      .map((p) => {
        const likedBy = (p.likedBy ?? []).filter((id) => id !== userId);
        const comments = (p.comments ?? []).filter((c) => c.authorId !== userId);
        if (likedBy.length !== (p.likedBy ?? []).length || comments.length !== (p.comments ?? []).length) {
          changed = true;
          return { ...p, likedBy, comments };
        }
        return p;
      });
    if (this.posts.length !== prevPostsLen) changed = true;

    const livePostIds = new Set(this.posts.map((p) => p.id));
    const prevReportsLen = this.reports.length;
    this.reports = this.reports.filter((r) => r.reporterId !== userId && livePostIds.has(r.postId));
    if (this.reports.length !== prevReportsLen) changed = true;

    const prevNotifLen = this.notifications.length;
    this.notifications = this.notifications.filter((n) => n.userId !== userId);
    if (this.notifications.length !== prevNotifLen) changed = true;

    if (this.savedByUser[userId]) {
      delete this.savedByUser[userId];
      changed = true;
    }
    if (this.applicationsByUser[userId]) {
      delete this.applicationsByUser[userId];
      changed = true;
    }
    const prevSubsLen = this.trainingSubmissions.length;
    this.trainingSubmissions = this.trainingSubmissions.filter((s) => s.userId !== userId);
    if (this.trainingSubmissions.length !== prevSubsLen) changed = true;
    if (this.trainingProgressByUser[userId]) {
      delete this.trainingProgressByUser[userId];
      changed = true;
    }
    if (changed) this._save();
  }
}
