import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Tab portal yang dituju dari halaman informasi.
enum PortalEntry { beranda, lowongan }

/// Halaman informasi PAMAS untuk versi **web**, sebelum masuk ke Beranda.
/// Aplikasi Android tidak menampilkan halaman ini (langsung ke Beranda).
///
/// Disusun mengikuti isi, bukan template: lowongan dan kabar yang tampil
/// adalah data asli dari portal, tanpa angka, foto, atau testimoni karangan.
/// Motif identitas: garis merah pendek di depan setiap judul bagian.
class LandingPage extends StatefulWidget {
  const LandingPage({required this.onEnter, super.key});

  /// Masuk ke portal pada tab tertentu.
  final ValueChanged<PortalEntry> onEnter;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _lowonganKey = GlobalKey();
  final _kabarKey = GlobalKey();
  final _bergabungKey = GlobalKey();
  final _tentangKey = GlobalKey();

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _signIn() async {
    final store = PortalScope.read(context);
    await openLoginScreen(context);
    // Anggota yang berhasil masuk langsung dibawa ke Beranda. (Admin/staff
    // otomatis dialihkan ke panel oleh aplikasi.)
    if (mounted && store.currentUser != null) {
      widget.onEnter(PortalEntry.beranda);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final jobs = store.jobs;
    final posts = store.posts;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final medium = constraints.maxWidth >= 640;
          final latestJobs = _LatestJobs(
            key: _lowonganKey,
            jobs: jobs,
            onOpenJobs: () => widget.onEnter(PortalEntry.lowongan),
          );
          final hero = _Hero(
            wide: wide,
            onJobs: () => widget.onEnter(PortalEntry.lowongan),
            onEnter: () => widget.onEnter(PortalEntry.beranda),
          );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  wide: wide,
                  links: [
                    ('Lowongan', () => _scrollTo(_lowonganKey)),
                    ('Kabar Pasukan', () => _scrollTo(_kabarKey)),
                    ('Cara bergabung', () => _scrollTo(_bergabungKey)),
                    ('Tentang', () => _scrollTo(_tentangKey)),
                  ],
                  onEnter: () => widget.onEnter(PortalEntry.beranda),
                ),
              ),
              SliverToBoxAdapter(
                child: _Bounded(
                  vertical: wide ? 56 : 32,
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: hero),
                            const SizedBox(width: 56),
                            Expanded(flex: 5, child: latestJobs),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            hero,
                            const SizedBox(height: 36),
                            latestJobs,
                          ],
                        ),
                ),
              ),
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: AppColors.background,
                  child: _Bounded(
                    vertical: 44,
                    child: _LatestPosts(
                      key: _kabarKey,
                      posts: posts.take(medium ? 2 : 1).toList(),
                      twoColumns: medium,
                      onOpenFeed: () => widget.onEnter(PortalEntry.beranda),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _Bounded(
                  vertical: 44,
                  child: _OtherFeatures(twoColumns: medium),
                ),
              ),
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: AppColors.background,
                  child: _Bounded(
                    vertical: 44,
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _HowToJoin(
                                  key: _bergabungKey,
                                  onSignIn: _signIn,
                                ),
                              ),
                              const SizedBox(width: 56),
                              Expanded(child: _About(key: _tentangKey)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _HowToJoin(key: _bergabungKey, onSignIn: _signIn),
                              const SizedBox(height: 40),
                              _About(key: _tentangKey),
                            ],
                          ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: _Footer()),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------ Layout

/// Batasi lebar konten di layar besar dan beri jarak tepi di HP.
class _Bounded extends StatelessWidget {
  const _Bounded({required this.child, this.vertical = 0});

  final Widget child;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: vertical),
          child: child,
        ),
      ),
    );
  }
}

/// Judul bagian dengan motif garis merah, dipakai di semua bagian.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.brand,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: headingStyle(21))),
        ?trailing,
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.school_rounded, color: Colors.white, size: 26),
        const SizedBox(width: 8),
        RichText(
          text: const TextSpan(
            style: TextStyle(fontSize: 19, color: Colors.white),
            children: [
              TextSpan(
                text: 'pasukan',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              TextSpan(text: 'alumni'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.wide,
    required this.links,
    required this.onEnter,
  });

  final bool wide;
  final List<(String, VoidCallback)> links;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.brand,
      child: _Bounded(
        vertical: 10,
        child: Row(
          children: [
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(fit: BoxFit.scaleDown, child: _Logo()),
              ),
            ),
            if (wide) ...[
              for (final (label, onTap) in links)
                TextButton(
                  onPressed: onTap,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(label),
                ),
              const SizedBox(width: 12),
            ],
            FilledButton(
              key: const Key('landing-enter-header'),
              onPressed: onEnter,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.brand,
              ),
              child: const Text('Buka Beranda'),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ Isi

class _Hero extends StatelessWidget {
  const _Hero({
    required this.wide,
    required this.onJobs,
    required this.onEnter,
  });

  final bool wide;
  final VoidCallback onJobs;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pasukan Alumni & Mahasiswa Sofyan Tan',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.brand,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Lowongan resmi dan kabar sesama anggota PAMAS',
          style: headingStyle(wide ? 42 : 30),
        ),
        const SizedBox(height: 14),
        Text(
          'Admin PAMAS mengunggah lowongan dari perusahaan mitra, dan anggota '
          'berbagi kabar di Beranda. Semuanya bisa dilihat tanpa akun; akun '
          'baru diperlukan untuk melamar dan menulis.',
          style: bodyMutedStyle(size: wide ? 17 : 15),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              key: const Key('landing-jobs'),
              onPressed: onJobs,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
              ),
              child: const Text('Lihat lowongan'),
            ),
            OutlinedButton(
              key: const Key('landing-enter'),
              onPressed: onEnter,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
              ),
              child: const Text('Buka Beranda'),
            ),
          ],
        ),
      ],
    );
  }
}

class _LatestJobs extends StatelessWidget {
  const _LatestJobs({required this.jobs, required this.onOpenJobs, super.key});

  final List<JobItem> jobs;
  final VoidCallback onOpenJobs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          'Lowongan terbaru',
          trailing: jobs.isEmpty
              ? null
              : TextButton(
                  key: const Key('landing-all-jobs'),
                  onPressed: onOpenJobs,
                  child: Text('Lihat semua (${jobs.length})'),
                ),
        ),
        const SizedBox(height: 14),
        if (jobs.isEmpty)
          Text(
            'Belum ada lowongan saat ini. Lowongan baru diunggah langsung '
            'oleh admin PAMAS.',
            style: bodyMutedStyle(size: 14),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Column(
              children: [
                for (var i = 0; i < jobs.length && i < 4; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  _JobRow(job: jobs[i], onTap: onOpenJobs),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _JobRow extends StatelessWidget {
  const _JobRow({required this.job, required this.onTap});

  final JobItem job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.title, style: headingStyle(15.5)),
                  const SizedBox(height: 3),
                  Text(
                    '${job.company} · ${job.location}',
                    style: bodyMutedStyle(size: 13.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(job.workMode, style: bodyMutedStyle(size: 12.5)),
          ],
        ),
      ),
    );
  }
}

class _LatestPosts extends StatelessWidget {
  const _LatestPosts({
    required this.posts,
    required this.twoColumns,
    required this.onOpenFeed,
    super.key,
  });

  final List<FeedPost> posts;
  final bool twoColumns;
  final VoidCallback onOpenFeed;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final cards = [
      for (final post in posts)
        _PostPreview(
          post: post,
          university: store.userById(post.authorId)?.university ?? '',
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          'Kabar Pasukan',
          trailing: TextButton(
            key: const Key('landing-feed'),
            onPressed: onOpenFeed,
            child: const Text('Baca di Beranda'),
          ),
        ),
        const SizedBox(height: 14),
        if (cards.isEmpty)
          Text('Belum ada kabar dari anggota.', style: bodyMutedStyle(size: 14))
        else if (twoColumns)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 16),
                  Expanded(child: cards[i]),
                ],
              ],
            ),
          )
        else
          ...cards,
      ],
    );
  }
}

class _PostPreview extends StatelessWidget {
  const _PostPreview({required this.post, required this.university});

  final FeedPost post;
  final String university;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (university.isNotEmpty) university,
      post.createdAgo,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(post.authorName, style: headingStyle(15)),
          const SizedBox(height: 2),
          Text(meta, style: bodyMutedStyle(size: 12.5)),
          const SizedBox(height: 10),
          Text(
            post.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: bodyMutedStyle(size: 14.5, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// Fitur pendukung sebagai daftar ringkas, bukan deretan kartu identik:
/// lowongan dan Kabar Pasukan sudah diperlihatkan lewat cuplikan di atas.
class _OtherFeatures extends StatelessWidget {
  const _OtherFeatures({required this.twoColumns});

  final bool twoColumns;

  static const _items = [
    (
      Icons.description_outlined,
      'Lamaran tercatat',
      'Setiap lamaran yang kamu kirim tersimpan di tab Lamaran beserta '
          'statusnya.',
    ),
    (
      Icons.badge_outlined,
      'Profil anggota',
      'Universitas, jurusan, keahlian, dan pengalaman kerja dalam satu profil.',
    ),
    (
      Icons.menu_book_outlined,
      'Pelatihan',
      'Kelas persiapan kerja yang diadakan PAMAS untuk anggota.',
    ),
    (
      Icons.verified_user_outlined,
      'Akun diverifikasi staff',
      'Pendaftar baru diperiksa staff PAMAS sebelum bisa melamar dan menulis.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final (icon, title, body) in _items)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.brand, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: headingStyle(15.5)),
                  const SizedBox(height: 3),
                  Text(body, style: bodyMutedStyle(size: 14)),
                ],
              ),
            ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Juga ada di PAMAS'),
        const SizedBox(height: 20),
        if (twoColumns)
          for (var i = 0; i < rows.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: rows[i]),
                const SizedBox(width: 32),
                Expanded(
                  child: i + 1 < rows.length ? rows[i + 1] : const SizedBox(),
                ),
              ],
            ),
          ]
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 18),
            rows[i],
          ],
      ],
    );
  }
}

class _HowToJoin extends StatelessWidget {
  const _HowToJoin({required this.onSignIn, super.key});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Cara bergabung'),
        const SizedBox(height: 14),
        Text(
          'Daftar dengan nomor WhatsApp atau Gmail, isi data diri dan '
          'pendidikan, lalu tunggu verifikasi dari staff PAMAS. Setelah '
          'aktif, kamu bisa melamar lowongan dan menulis di Kabar Pasukan.',
          style: bodyMutedStyle(size: 15, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('landing-sign-in'),
          onPressed: onSignIn,
          child: const Text('Masuk / Daftar'),
        ),
      ],
    );
  }
}

class _About extends StatelessWidget {
  const _About({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Tentang PAMAS'),
        const SizedBox(height: 14),
        Text(
          'PAMAS (Pasukan Alumni & Mahasiswa Sofyan Tan) adalah wadah bagi '
          'alumni dan mahasiswa untuk saling terhubung. Portal ini dibuat agar '
          'informasi lowongan sampai lewat admin secara resmi, anggota bisa '
          'berbagi kabar dan pengalaman, dan kelas pengembangan diri mudah '
          'ditemukan.',
          style: bodyMutedStyle(size: 15, color: AppColors.textPrimary),
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.textPrimary,
      child: _Bounded(
        vertical: 22,
        child: Text(
          '© ${DateTime.now().year} PAMAS · Pasukan Alumni & Mahasiswa '
          'Sofyan Tan',
          style: const TextStyle(color: Color(0xFFD4D4D8), fontSize: 13),
        ),
      ),
    );
  }
}
