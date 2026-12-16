import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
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
            jobsCount: jobs.length,
            onSignIn: _signIn,
          );
          final hero = _Hero(
            wide: wide,
            jobsCount: jobs.length,
            postsCount: posts.length,
            onSignIn: _signIn,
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
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    const Center(child: _PhoneMockup()),
                                    const SizedBox(height: 20),
                                    latestJobs,
                                  ],
                                ),
                              ),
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
              SliverToBoxAdapter(child: _FeatureGrid(wide: wide)),
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: AppColors.background,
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
              SliverToBoxAdapter(child: _Inspirasi(wide: wide)),
              SliverToBoxAdapter(
                child: _Footer(
                  links: [
                    ('Lowongan', () => _scrollTo(_lowonganKey)),
                    ('Kabar Pasukan', () => _scrollTo(_kabarKey)),
                    ('Cara bergabung', () => _scrollTo(_bergabungKey)),
                    ('Tentang', () => _scrollTo(_tentangKey)),
                  ],
                ),
              ),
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
    required this.onSignIn,
    required this.onEnter,
  });

  final bool wide;
  final int jobsCount;
  final int postsCount;
  final VoidCallback onSignIn;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MascotStatusBanner(
          action: MascotAction.selamatDatang,
          title: 'Selamat Datang di Portal Karier & Alumni PAMAS',
          subtitle: 'Portal resmi karier, pelatihan & kabar PAMAS Sofyan Tan',
          mascotSize: 52,
        ),
        const SizedBox(height: 16),
        Text(
          'Lowongan resmi dan kabar sesama anggota PAMAS',
          style: headingStyle(wide ? 40 : 28),
        ),
        const SizedBox(height: 14),
        Text(
          'Lowongan kerja diunggah langsung oleh admin dari perusahaan mitra, '
          'disertai ruang berbagi kabar sesama alumni dan mahasiswa. Daftar '
          'lowongan hanya bisa dilihat setelah masuk sebagai anggota.',
          style: bodyMutedStyle(size: wide ? 16 : 14.5),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              key: const Key('landing-jobs'),
              onPressed: onSignIn,
              icon: const Icon(Icons.lock_outline_rounded, size: 18),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 16,
                ),
              ),
              label: const Text('Masuk untuk lihat lowongan'),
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: portalCardDecoration(),
          child: Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _LiveMetric(label: 'Lowongan aktif', value: '$jobsCount'),
              Container(width: 1, height: 24, color: AppColors.divider),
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

/// Kartu terkunci — tamu tidak boleh melihat isi lowongan, hanya ajakan masuk.
class _LatestJobs extends StatelessWidget {
  const _LatestJobs({
    required this.jobsCount,
    required this.onSignIn,
    super.key,
  });

  final int jobsCount;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: portalCardDecoration(elevated: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text('Lowongan terbaru', style: headingStyle(16)),
                ),
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.brandSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.brandBorder),
                  ),
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    color: AppColors.brand,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  jobsCount > 0
                      ? 'Ada $jobsCount lowongan aktif'
                      : 'Lowongan resmi PAMAS',
                  style: headingStyle(15),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Daftar lowongan hanya bisa dilihat oleh anggota. '
                  'Masuk dulu untuk melihat detail & melamar.',
                  textAlign: TextAlign.center,
                  style: bodyMutedStyle(size: 13.5),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('landing-jobs-locked'),
                  onPressed: onSignIn,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                  label: const Text('Masuk sebagai anggota'),
                ),
              ],
            ),
          ),
        ],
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
      'Daftar akun anggota',
      'Isi data diri dan riwayat pendidikan dengan nomor WhatsApp atau Gmail aktif.',
    ),
    (
      'Verifikasi oleh staff PAMAS',
      'Staff memastikan setiap pendaftar adalah bagian dari jaringan alumni dan mahasiswa.',
    ),
    (
      'Lamar kerja dan berbagi kabar',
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
          subtitle:
              'Pendaftaran dibuka untuk alumni dan mahasiswa PAMAS, lalu '
              'diverifikasi staff sebelum bisa melamar.',
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < _steps.length; i++) ...[
          if (i == 0)
            const SizedBox(height: 14)
          else
            const Divider(height: 28, color: AppColors.divider),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_steps[i].$1, style: headingStyle(15)),
              const SizedBox(height: 3),
              Text(_steps[i].$2, style: bodyMutedStyle(size: 13.5)),
            ],
          ),
        ],
        const SizedBox(height: 22),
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

/// Susun daftar kartu menjadi grid dengan [cols] kolom per baris.
/// Memakai Row+Expanded agar tidak pernah overflow pada lebar apa pun.
Widget _cardGrid(List<Widget> items, int cols, double gap) {
  final rows = <Widget>[];
  for (var i = 0; i < items.length; i += cols) {
    final cells = <Widget>[];
    for (var c = 0; c < cols; c++) {
      if (c > 0) cells.add(SizedBox(width: gap));
      final idx = i + c;
      cells.add(
        Expanded(child: idx < items.length ? items[idx] : const SizedBox()),
      );
    }
    if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
    rows.add(
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: cells,
        ),
      ),
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: rows,
  );
}

int _gridCols(double width) =>
    width >= 820 ? 4 : (width >= 520 ? 2 : 1);

/// Pratinjau aplikasi dalam bingkai ponsel (hiasan hero versi web lebar).
class _PhoneMockup extends StatelessWidget {
  const _PhoneMockup();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 272,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(34),
        boxShadow: const [
          BoxShadow(color: Color(0x1F000000), blurRadius: 28, offset: Offset(0, 14)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: ColoredBox(
          color: AppColors.background,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const PamasLogoEmblem(size: 18, animate: false),
                    const SizedBox(width: 6),
                    Text('PAMAS', style: headingStyle(12)),
                    const Spacer(),
                    const Icon(Icons.chat_bubble_outline_rounded,
                        size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 8),
                    const Icon(Icons.notifications_none_rounded,
                        size: 13, color: AppColors.textMuted),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Mau cari kerja apa hari ini?', style: headingStyle(13)),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Cari posisi, perusahaan…',
                            style: bodyMutedStyle(size: 10.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: const [
                    _MiniTile(Icons.work_outline_rounded, 'Lowongan',
                        AppColors.brand, AppColors.brandSoft),
                    SizedBox(width: 8),
                    _MiniTile(Icons.school_outlined, 'Pelatihan',
                        AppColors.teal, AppColors.tealSoft),
                    SizedBox(width: 8),
                    _MiniTile(Icons.storefront_outlined, 'UMKM',
                        AppColors.amber, AppColors.amberSoft),
                    SizedBox(width: 8),
                    _MiniTile(Icons.support_agent_rounded, 'Chat CS',
                        AppColors.blue, AppColors.blueSoft),
                  ],
                ),
                const SizedBox(height: 14),
                Text('Lowongan untukmu', style: headingStyle(11)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: portalCardDecoration(),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.brandSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('SB',
                            style: headingStyle(9, color: AppColors.brand)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Staf Administrasi',
                                style: headingStyle(10),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            Text('CV Sinar Bersama · Medan',
                                style: bodyMutedStyle(size: 9),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('Lamar',
                            style: headingStyle(9, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text('Kabar komunitas', style: headingStyle(11)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceMuted,
                        shape: BoxShape.circle,
                      ),
                      child: Text('RS',
                          style:
                              headingStyle(8, color: AppColors.textSecondary)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Rina Siregar', style: headingStyle(9.5)),
                          Text('Kantor kami buka posisi admin…',
                              style: bodyMutedStyle(size: 9),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniTile extends StatelessWidget {
  const _MiniTile(this.icon, this.label, this.fg, this.bg);

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: fg),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: bodyMutedStyle(size: 8.5),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Section "Semua yang anggota butuhkan, di satu tempat" — 4 kartu fitur.
class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid({required this.wide});

  final bool wide;

  static const _items = [
    (
      Icons.work_outline_rounded,
      AppColors.brand,
      AppColors.brandSoft,
      'Lowongan resmi',
      'Diunggah langsung oleh admin dari perusahaan mitra, lalu bisa dilamar dari satu tempat.',
    ),
    (
      Icons.forum_outlined,
      AppColors.teal,
      AppColors.tealSoft,
      'Kabar Pasukan',
      'Ruang berbagi info dan peluang antara alumni, mahasiswa, dan admin PAMAS.',
    ),
    (
      Icons.school_outlined,
      AppColors.purple,
      Color(0xFFF3E8FF),
      'Pelatihan',
      'Ikut pelatihan untuk menambah keterampilan dan naik kelas di dunia kerja.',
    ),
    (
      Icons.storefront_outlined,
      AppColors.amber,
      AppColors.amberSoft,
      'UMKM anggota',
      'Kenalkan usaha milik anggota supaya didukung sesama alumni.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: _Bounded(
        vertical: 56,
        child: LayoutBuilder(
          builder: (context, c) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KENAPA PAMAS CONNECT',
                  style: headingStyle(12, color: AppColors.brand)
                      .copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 10),
                Text(
                  'Semua yang anggota butuhkan, di satu tempat',
                  style: headingStyle(wide ? 28 : 22),
                ),
                const SizedBox(height: 24),
                _cardGrid(
                  [
                    for (final it in _items)
                      _FeatureCard(
                        icon: it.$1,
                        fg: it.$2,
                        bg: it.$3,
                        title: it.$4,
                        desc: it.$5,
                      ),
                  ],
                  _gridCols(c.maxWidth),
                  16,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.fg,
    required this.bg,
    required this.title,
    required this.desc,
  });

  final IconData icon;
  final Color fg;
  final Color bg;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: portalCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(height: 14),
          Text(title, style: headingStyle(15.5)),
          const SizedBox(height: 6),
          Text(desc, style: bodyMutedStyle(size: 13.5)),
        ],
      ),
    );
  }
}

/// Section maroon bertema pembauran dr. Sofyan Tan + 4 kartu nilai.
class _Inspirasi extends StatelessWidget {
  const _Inspirasi({required this.wide});

  final bool wide;

  static const _values = [
    ('Kebinekaan', 'Berbeda latar belakang, satu tujuan.'),
    ('Gotong royong', 'Yang sudah bekerja membantu yang sedang mencari.'),
    ('Saling menyambungkan', 'Info peluang dibagikan, tidak disimpan sendiri.'),
    ('Tumbuh bersama', 'Belajar lewat pelatihan, berkembang lewat usaha.'),
  ];

  @override
  Widget build(BuildContext context) {
    const white70 = Color(0xB3FFFFFF);
    return ColoredBox(
      color: AppColors.brand,
      child: _Bounded(
        vertical: 56,
        child: LayoutBuilder(
          builder: (context, c) {
            return Stack(
              children: [
                Positioned(
                  right: -40,
                  top: -12,
                  child: Opacity(
                    opacity: 0.10,
                    child: PamasLogoEmblem(
                        size: 200, onDark: true, animate: false),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SEMANGAT PEMBAURAN',
                      style: headingStyle(12, color: white70)
                          .copyWith(letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Text(
                        'Terinspirasi dari dr. Sofyan Tan, yang pada 1987 '
                        'mendirikan Sekolah Sultan Iskandar Muda di Medan '
                        'dengan asas pembauran: anak dari berbagai suku dan '
                        'agama belajar bersama.',
                        style: headingStyle(wide ? 25 : 20, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 28),
                    _cardGrid(
                      [
                        for (final v in _values)
                          _ValueCard(title: v.$1, desc: v.$2),
                      ],
                      _gridCols(c.maxWidth),
                      16,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ValueCard extends StatelessWidget {
  const _ValueCard({required this.title, required this.desc});

  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: headingStyle(15, color: Colors.white)),
          const SizedBox(height: 6),
          Text(
            desc,
            style: const TextStyle(
                color: Color(0xCCFFFFFF), fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.links});

  final List<(String, VoidCallback)> links;

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xFF94A3B8);

    final menu = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Menu', style: headingStyle(13, color: Colors.white)),
        const SizedBox(height: 12),
        for (final (label, onTap) in links)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: onTap,
              child: Text(label,
                  style: const TextStyle(color: muted, fontSize: 13)),
            ),
          ),
      ],
    );

    const kontak = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kontak',
            style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800)),
        SizedBox(height: 12),
        Text('Sekretariat PAMAS · Medan',
            style: TextStyle(color: muted, fontSize: 13, height: 1.6)),
        Text('Kontak resmi menyusul',
            style: TextStyle(color: muted, fontSize: 13, height: 1.6)),
      ],
    );

    final brand = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PamasBrandMark(onDark: true),
          const SizedBox(height: 12),
          Text(
            'Portal karier dan komunitas Persatuan Alumni dan Mahasiswa '
            'Aspirasi.',
            style: const TextStyle(color: muted, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );

    return ColoredBox(
      color: AppColors.textPrimary,
      child: _Bounded(
        vertical: 36,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth >= 720) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: brand),
                      const SizedBox(width: 32),
                      Expanded(flex: 3, child: menu),
                      const SizedBox(width: 24),
                      const Expanded(flex: 4, child: kontak),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    brand,
                    const SizedBox(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: menu),
                        const Expanded(child: kontak),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 28),
            const Divider(height: 1, color: Color(0x1AFFFFFF)),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              spacing: 16,
              children: [
                Text(
                  '© ${DateTime.now().year} PAMAS · Career Connect',
                  style: const TextStyle(color: muted, fontSize: 12.5),
                ),
                const Text(
                  'Syarat & Ketentuan · Kebijakan Privasi',
                  style: TextStyle(color: muted, fontSize: 12.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
