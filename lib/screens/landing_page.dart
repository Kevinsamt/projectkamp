import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Tab portal yang dituju dari halaman informasi.
enum PortalEntry { beranda, lowongan }

/// Halaman informasi PAMAS untuk versi **web**, sebelum masuk ke Beranda.
/// Aplikasi Android tidak menampilkan halaman ini (langsung ke Beranda).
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
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= kDesktopBreakpoint;
          final medium = constraints.maxWidth >= 640;
          final latestJobs = _LatestJobs(
            key: _lowonganKey,
            jobs: jobs,
            onOpenJobs: () => widget.onEnter(PortalEntry.lowongan),
          );
          final hero = _Hero(
            wide: wide,
            jobsCount: jobs.length,
            postsCount: posts.length,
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
                  onSignIn: _signIn,
                  onEnter: () => widget.onEnter(PortalEntry.beranda),
                ),
              ),
              SliverToBoxAdapter(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    border: Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  child: _Bounded(
                    vertical: wide ? 56 : 32,
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: hero),
                              const SizedBox(width: 48),
                              Expanded(flex: 5, child: latestJobs),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              hero,
                              const SizedBox(height: 32),
                              latestJobs,
                            ],
                          ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: AppColors.surface,
                  child: _Bounded(
                    vertical: 48,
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
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: _Bounded(
                    vertical: 48,
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _HowToJoin(
                                  key: _bergabungKey,
                                  onSignIn: _signIn,
                                ),
                              ),
                              const SizedBox(width: 48),
                              Expanded(
                                flex: 5,
                                child: _About(key: _tentangKey),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _HowToJoin(key: _bergabungKey, onSignIn: _signIn),
                              const SizedBox(height: 36),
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
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: vertical),
          child: child,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: headingStyle(22)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: bodyMutedStyle(size: 13.5)),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.wide,
    required this.links,
    required this.onSignIn,
    required this.onEnter,
  });

  final bool wide;
  final List<(String, VoidCallback)> links;
  final VoidCallback onSignIn;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.brand, width: 3),
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: _Bounded(
        vertical: 12,
        child: Row(
          children: [
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: PamasBrandMark(),
              ),
            ),
            if (wide) ...[
              for (final (label, onTap) in links)
                TextButton(
                  onPressed: onTap,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    textStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: Text(label),
                ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onSignIn,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                child: const Text('Masuk'),
              ),
              const SizedBox(width: 10),
            ],
            FilledButton(
              key: const Key('landing-enter-header'),
              onPressed: onEnter,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
              child: const Text('Buka Beranda'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.wide,
    required this.jobsCount,
    required this.postsCount,
    required this.onJobs,
    required this.onEnter,
  });

  final bool wide;
  final int jobsCount;
  final int postsCount;
  final VoidCallback onJobs;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: AppColors.brandBorder),
          ),
          child: const Text(
            'Portal Karier & Alumni · PAMAS Sofyan Tan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.brand,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Lowongan resmi dan kabar sesama anggota PAMAS',
          style: headingStyle(wide ? 40 : 28),
        ),
        const SizedBox(height: 14),
        Text(
          'Lowongan kerja diunggah langsung oleh admin dari perusahaan mitra, '
          'disertai ruang berbagi kabar sesama alumni dan mahasiswa. Semua '
          'informasi dapat dilihat tanpa login.',
          style: bodyMutedStyle(size: wide ? 16 : 14.5),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              key: const Key('landing-jobs'),
              onPressed: onJobs,
              icon: const Icon(Icons.work_outline_rounded, size: 18),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 16,
                ),
              ),
              label: const Text('Lihat lowongan'),
            ),
            OutlinedButton(
              key: const Key('landing-enter'),
              onPressed: onEnter,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                backgroundColor: AppColors.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 16,
                ),
              ),
              child: const Text('Buka Beranda'),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: portalCardDecoration(),
          child: wide
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LiveMetric(label: 'Lowongan aktif', value: '$jobsCount'),
                    Container(
                      width: 1,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      color: AppColors.divider,
                    ),
                    _LiveMetric(label: 'Kabar Pasukan', value: '$postsCount'),
                  ],
                )
              : Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    _LiveMetric(label: 'Lowongan aktif', value: '$jobsCount'),
                    _LiveMetric(label: 'Kabar Pasukan', value: '$postsCount'),
                  ],
                ),
        ),
      ],
    );
  }
}

class _LiveMetric extends StatelessWidget {
  const _LiveMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: headingStyle(18)),
        Text(label, style: bodyMutedStyle(size: 12)),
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
    return Container(
      decoration: portalCardDecoration(elevated: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text('Lowongan terbaru', style: headingStyle(16)),
                ),
                if (jobs.isNotEmpty)
                  TextButton(
                    key: const Key('landing-all-jobs'),
                    onPressed: onOpenJobs,
                    child: Text('Lihat semua (${jobs.length})'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.divider),
          if (jobs.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.work_outline_rounded,
                    size: 28,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Belum ada lowongan saat ini. Lowongan baru diunggah langsung '
                    'oleh admin PAMAS.',
                    textAlign: TextAlign.center,
                    style: bodyMutedStyle(size: 13.5),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < jobs.length && i < 4; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.divider),
              _JobRow(job: jobs[i], onTap: onOpenJobs),
            ],
        ],
      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            CompanyLogoBox(
              logoText: job.logoText,
              logoSubtext: job.logoSubtext,
              logoColor: job.logoColor,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${job.company} · ${job.location}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyMutedStyle(size: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            PortalTagChip(label: job.workMode),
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
        _SectionHeader(
          'Kabar Pasukan',
          subtitle: 'Pembaruan terbaru dari anggota dan admin PAMAS.',
          trailing: TextButton(
            key: const Key('landing-feed'),
            onPressed: onOpenFeed,
            child: const Text('Baca di Beranda'),
          ),
        ),
        const SizedBox(height: 18),
        if (cards.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: portalCardDecoration(color: AppColors.background),
            child: Text(
              'Belum ada kabar dari anggota.',
              style: bodyMutedStyle(size: 14),
            ),
          )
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
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            cards[i],
          ],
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
      padding: const EdgeInsets.all(20),
      decoration: portalCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(name: post.authorName, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.authorName,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(meta, style: bodyMutedStyle(size: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            post.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: bodyMutedStyle(size: 14, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _HowToJoin extends StatelessWidget {
  const _HowToJoin({required this.onSignIn, super.key});

  final VoidCallback onSignIn;

  static const _steps = [
    (
      '01',
      'Daftar akun anggota',
      'Isi data diri dan riwayat pendidikan dengan nomor WhatsApp atau Gmail aktif.',
    ),
    (
      '02',
      'Verifikasi oleh staff PAMAS',
      'Staff memastikan setiap pendaftar adalah bagian dari jaringan alumni & mahasiswa.',
    ),
    (
      '03',
      'Lamar kerja & berbagi kabar',
      'Kirim lamaran ke mitra resmi, simpan lowongan, dan ikuti diskusi di Beranda.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          'Cara bergabung',
          subtitle: 'Tiga langkah singkat untuk mulai berpartisipasi.',
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: AppColors.border),
                ),
                alignment: Alignment.center,
                child: Text(
                  _steps[i].$1,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_steps[i].$2, style: headingStyle(15)),
                    const SizedBox(height: 2),
                    Text(_steps[i].$3, style: bodyMutedStyle(size: 13.5)),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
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
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: portalCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tentang PAMAS', style: headingStyle(20)),
          const SizedBox(height: 10),
          Text(
            'PAMAS (Pasukan Alumni & Mahasiswa Sofyan Tan) adalah wadah bagi '
            'alumni dan mahasiswa untuk saling terhubung. Portal ini disusun '
            'agar informasi lowongan kerja dari mitra resmi sampai secara '
            'terverifikasi, serta memudahkan anggota berbagi pengalaman karier.',
            style: bodyMutedStyle(size: 14.5, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 14),
          Text(
            'Keamanan akun dilengkapi verifikasi WhatsApp OTP satu kata kunci '
            '(PAMAS) agar hanya anggota terverifikasi yang dapat melamar dan '
            'mempublikasikan kabar.',
            style: bodyMutedStyle(size: 13),
          ),
        ],
      ),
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
        vertical: 28,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 12,
          spacing: 24,
          children: [
            const PamasBrandMark(onDark: true, compact: true),
            Text(
              '© ${DateTime.now().year} PAMAS · Pasukan Alumni & Mahasiswa Sofyan Tan',
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
