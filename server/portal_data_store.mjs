// Penyimpanan persisten lowongan, postingan, laporan, lamaran, dan notifikasi PAMAS.
import { randomBytes } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';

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

export const DEFAULT_JOBS = [];
export const DEFAULT_POSTS = [];
export const DEFAULT_REPORTS = [];
export const DEFAULT_NOTIFICATIONS = [];

const DUMMY_JOB_IDS = new Map(DEMO_JOBS.map((j) => [j.id, j.title]));
const DUMMY_POST_IDS = new Map(DEMO_POSTS.map((p) => [p.id, p.authorId]));
const DUMMY_REPORT_IDS = new Set(DEMO_REPORTS.map((r) => r.id));
const DUMMY_NOTIF_IDS = new Set(DEMO_NOTIFICATIONS.map((n) => n.id));

export const MAX_POST_LENGTH = 1500;
export const MAX_COMMENT_LENGTH = 500;
export const MAX_POST_MEDIA = 4;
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
    this.posts = [];
    this.reports = [];
    this.notifications = [];
    this.savedByUser = {};
    this.applicationsByUser = {};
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
          this.savedByUser = { ...(parsed.savedByUser ?? {}) };
          this.applicationsByUser = { ...(parsed.applicationsByUser ?? {}) };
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
          if (changed) this._save();
          return;
        }
      } catch {
        // Fallback ke data awal bila file rusak.
      }
    }
    if (this.seedDemo) {
      this.jobs = structuredClone(DEMO_JOBS);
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
      this.posts = [];
      this.reports = [];
      this.notifications = [];
      this.savedByUser = {};
      this.applicationsByUser = {};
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
          posts: this.posts,
          reports: this.reports,
          notifications: this.notifications,
          savedByUser: this.savedByUser,
          applicationsByUser: this.applicationsByUser,
        },
        null,
        2,
      ),
      'utf8',
    );
    renameSync(tmp, this.dataFile);
  }

  snapshotFor(actor) {
    const uid = actor?.id;
    const isMod = actor?.role === 'admin' || actor?.role === 'staff';
    return {
      jobs: this.jobs,
      posts: this.posts,
      reports: isMod ? this.reports : [],
      notifications: uid ? this.notifications.filter((n) => n.userId === uid) : [],
      savedJobIds: uid ? (this.savedByUser[uid] ?? []) : [],
      applications: uid ? (this.applicationsByUser[uid] ?? []) : [],
    };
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

  addJob(actor, job) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const created = {
      ...job,
      id: job.id || `job-${Date.now()}-${randomBytes(2).toString('hex')}`,
      postedAgo: 'Baru saja',
      postedAtMs: this.now(),
    };
    this.jobs.unshift(created);
    this._save();
    return { job: created };
  }

  updateJob(actor, jobId, patch) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const idx = this.jobs.findIndex((j) => j.id === jobId);
    if (idx < 0) return { error: 'not_found' };
    this.jobs[idx] = { ...this.jobs[idx], ...patch, id: jobId };
    this._save();
    return { job: this.jobs[idx] };
  }

  deleteJob(actor, jobId) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    this.jobs = this.jobs.filter((j) => j.id !== jobId);
    this._save();
    return { ok: true };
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

  applyJob(actor, jobId) {
    if (!actor || actor.status !== 'active' || actor.role !== 'anggota') {
      return { error: 'forbidden' };
    }
    const job = this.jobs.find((j) => j.id === jobId);
    if (!job) return { error: 'not_found' };
    const apps = this.applicationsByUser[actor.id] ?? [];
    if (apps.some((a) => a.job?.id === jobId)) return { error: 'already_applied' };
    const entry = {
      job,
      status: 'Terkirim',
      appliedAt: 'Baru saja',
      appliedAtMs: this.now(),
      stepIndex: 0,
    };
    this.applicationsByUser[actor.id] = [entry, ...apps];
    this._save();
    return { application: entry };
  }

  /** Semua lamaran lintas anggota (untuk admin/staff). */
  allApplications() {
    const out = [];
    for (const [userId, apps] of Object.entries(this.applicationsByUser)) {
      for (const a of apps) {
        out.push({
          userId,
          jobId: a.job?.id ?? '',
          jobTitle: a.job?.title ?? '',
          company: a.job?.company ?? '',
          status: a.status ?? 'Terkirim',
          appliedAt: a.appliedAt ?? '',
          appliedAtMs: a.appliedAtMs ?? 0,
        });
      }
    }
    return out;
  }

  /** Admin/staff mengubah status lamaran seorang anggota; anggota diberi tahu. */
  setApplicationStatus(actor, userId, jobId, status) {
    if (!actor || (actor.role !== 'admin' && actor.role !== 'staff')) {
      return { error: 'forbidden' };
    }
    const clean = String(status || '').trim().slice(0, 40);
    if (!clean) return { error: 'invalid_fields' };
    const apps = this.applicationsByUser[String(userId || '')];
    if (!apps) return { error: 'not_found' };
    const idx = apps.findIndex((a) => a.job?.id === jobId);
    if (idx < 0) return { error: 'not_found' };
    if (apps[idx].status !== clean) {
      apps[idx] = { ...apps[idx], status: clean };
      this._notify(
        String(userId),
        'moderation',
        `Status lamaranmu untuk "${apps[idx].job?.title ?? 'lowongan'}" ` +
          `diperbarui: ${clean}.`,
        { jobId },
      );
      this._save();
    }
    return { ok: true, application: apps[idx] };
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
    return { post };
  }

  deletePost(actor, postId) {
    if (!actor) return { error: 'unauthorized' };
    const post = this.posts.find((p) => p.id === postId);
    if (!post) return { error: 'not_found' };
    const canDelete = actor.role === 'admin' || actor.role === 'staff' || post.authorId === actor.id;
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
    if (changed) this._save();
  }
}
