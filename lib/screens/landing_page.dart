import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Tab portal yang dituju dari halaman informasi.
enum PortalEntry { beranda, lowongan }

/// Halaman informasi PAMAS untuk versi **web**: pengenalan, fitur, cara kerja,
/// lowongan terbaru, dan tentang PAMAS sebelum masuk ke Beranda.
/// Aplikasi Android tidak menampilkan halaman ini (langsung ke Beranda).
class LandingPage extends StatefulWidget {
  const LandingPage({required this.onEnter, super.key});

  /// Masuk ke portal pada tab tertentu.
  final ValueChanged<PortalEntry> onEnter;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _fiturKey = GlobalKey();
  final _caraKey = GlobalKey();
  final _lowonganKey = GlobalKey();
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

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final wide = width >= 900;
          final medium = width >= 600;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  wide: wide,
                  onFitur: () => _scrollTo(_fiturKey),
                  onCara: () => _scrollTo(_caraKey),
                  onLowongan: () => _scrollTo(_lowonganKey),
                  onTentang: () => _scrollTo(_tentangKey),
                  onEnter: () => widget.onEnter(PortalEntry.beranda),
                ),
              ),
              SliverToBoxAdapter(
                child: _Hero(
                  wide: wide,
                  jobCount: jobs.length,
                  companyCount: sampleCompanies.length,
                  trainingCount: sampleTrainings.length,
                  onEnter: () => widget.onEnter(PortalEntry.beranda),
                  onJobs: () => widget.onEnter(PortalEntry.lowongan),
                ),
              ),
              SliverToBoxAdapter(
                child: _Section(
                  key: _fiturKey,
                  background: AppColors.background,
                  eyebrow: 'Fitur',
                  title: 'Yang bisa kamu lakukan di PAMAS',
                  child: _FeatureGrid(columns: wide ? 3 : (medium ? 2 : 1)),
                ),
              ),
              SliverToBoxAdapter(
                child: _Section(
                  key: _caraKey,
                  eyebrow: 'Cara kerja',
                  title: 'Mulai dalam tiga langkah',
                  child: _Steps(horizontal: wide),
                ),
              ),
              SliverToBoxAdapter(
                child: _Section(
                  key: _lowonganKey,
                  background: AppColors.background,
                  eyebrow: 'Lowongan terbaru',
                  title: 'Lowongan resmi dari admin PAMAS',
                  trailing: TextButton(
                    key: const Key('landing-all-jobs'),
                    onPressed: () => widget.onEnter(PortalEntry.lowongan),
                    child: Text('Lihat semua (${jobs.length})'),
                  ),
                  child: _LatestJobs(
                    jobs: jobs.take(3).toList(),
                    columns: wide ? 3 : 1,
                    onTap: () => widget.onEnter(PortalEntry.lowongan),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _Section(
                  key: _tentangKey,
                  eyebrow: 'Tentang',
                  title: 'Tentang PAMAS',
                  child: const _About(),
                ),
              ),
              SliverToBoxAdapter(
                child: _CallToAction(
                  wide: medium,
                  onEnter: () => widget.onEnter(PortalEntry.beranda),
                  onSignIn: _signIn,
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
              TextSpan(
                text: 'alumni',
                style: TextStyle(color: Color(0xD9FFFFFF)),
              ),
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
    required this.onFitur,
    required this.onCara,
    required this.onLowongan,
    required this.onTentang,
    required this.onEnter,
  });

  final bool wide;
  final VoidCallback onFitur;
  final VoidCallback onCara;
  final VoidCallback onLowongan;
  final VoidCallback onTentang;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    Widget link(String label, VoidCallback onTap) => TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(foregroundColor: Colors.white),
      child: Text(label),
    );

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
              link('Fitur', onFitur),
              link('Cara kerja', onCara),
              link('Lowongan', onLowongan),
              link('Tentang', onTentang),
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

class _Hero extends StatelessWidget {
  const _Hero({
    required this.wide,
    required this.jobCount,
    required this.companyCount,
    required this.trainingCount,
    required this.onEnter,
    required this.onJobs,
  });

  final bool wide;
  final int jobCount;
  final int companyCount;
  final int trainingCount;
  final VoidCallback onEnter;
  final VoidCallback onJobs;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PASUKAN ALUMNI & MAHASISWA SOFYAN TAN',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppColors.brand,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Portal karier dan komunitas PAMAS',
          style: headingStyle(wide ? 44 : 32),
        ),
        const SizedBox(height: 14),
        Text(
          'Lowongan resmi yang diunggah admin PAMAS, kabar dari sesama '
          'anggota, dan kelas kompetensi dalam satu tempat. Bisa dilihat '
          'tanpa akun; masuk cukup dengan kode OTP WhatsApp.',
          style: bodyMutedStyle(size: wide ? 17 : 15),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              key: const Key('landing-enter'),
              onPressed: onEnter,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
              ),
              child: const Text('Masuk ke Beranda'),
            ),
            OutlinedButton(
              key: const Key('landing-jobs'),
              onPressed: onJobs,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
              ),
              child: const Text('Lihat lowongan'),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 28,
          runSpacing: 12,
          children: [
            _Stat(value: '$jobCount', label: 'lowongan resmi'),
            _Stat(value: '$companyCount', label: 'mitra perusahaan'),
            _Stat(value: '$trainingCount', label: 'kelas pelatihan'),
          ],
        ),
      ],
    );

    return _Bounded(
      vertical: wide ? 64 : 36,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 6, child: text),
                const SizedBox(width: 48),
                Expanded(
                  flex: 5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ColoredBox(
                      color: AppColors.brandSoft,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Image.asset(
                          'assets/images/hero_alumni.png',
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : text,
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: headingStyle(26, color: AppColors.brand)),
        Text(label, style: bodyMutedStyle(size: 13)),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.eyebrow,
    required this.title,
    required this.child,
    this.trailing,
    this.background = AppColors.surface,
    super.key,
  });

  final String eyebrow;
  final String title;
  final Widget child;
  final Widget? trailing;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: background,
      child: _Bounded(
        vertical: 48,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Text(title, style: headingStyle(26))),
                ?trailing,
              ],
            ),
            const SizedBox(height: 24),
            child,
          ],
        ),
      ),
    );
  }
}

/// Grid sederhana dengan jumlah kolom tetap (tanpa tinggi tetap).
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = children.skip(i).take(columns).toList();
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: 16),
                Expanded(child: c < cells.length ? cells[c] : const SizedBox()),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 16),
          rows[r],
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ Isi

class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid({required this.columns});

  final int columns;

  static const _features = [
    (
      Icons.work_outline_rounded,
      'Lowongan resmi',
      'Semua lowongan diunggah langsung oleh admin PAMAS dan dikelompokkan '
          'per perusahaan, tanpa menampilkan gaji.',
    ),
    (
      Icons.forum_outlined,
      'Kabar Pasukan',
      'Bagikan cerita, pencapaian, dan info karier lengkap dengan foto atau '
          'video, lalu saling berkomentar.',
    ),
    (
      Icons.chat_outlined,
      'Masuk dengan OTP WhatsApp',
      'Tanpa password. Kirim PAMAS ke bot WhatsApp PAMAS, lalu ketik kode '
          'yang dibalas bot.',
    ),
    (
      Icons.badge_outlined,
      'Profil lengkap',
      'Universitas, pendidikan, keahlian, pengalaman, dan preferensi kerja '
          'dalam satu profil.',
    ),
    (
      Icons.menu_book_outlined,
      'Pelatihan kompetensi',
      'Kelas untuk menyiapkan diri ke dunia kerja, dari digital marketing '
          'sampai simulasi wawancara.',
    ),
    (
      Icons.verified_user_outlined,
      'Komunitas terverifikasi',
      'Akun baru diverifikasi staff, dan postingan yang tidak relevan bisa '
          'dilaporkan ke admin.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return _Grid(
      columns: columns,
      children: [
        for (final (icon, title, body) in _features)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.brand, size: 26),
                const SizedBox(height: 14),
                Text(title, style: headingStyle(17)),
                const SizedBox(height: 6),
                Text(body, style: bodyMutedStyle(size: 14)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.horizontal});

  final bool horizontal;

  static const _steps = [
    (
      'Lihat-lihat dulu',
      'Buka Beranda dan Lowongan tanpa akun untuk melihat kabar dan peluang.',
    ),
    (
      'Daftar dengan OTP',
      'Isi data diri, pendidikan, dan keahlian, lalu verifikasi nomor lewat '
          'WhatsApp. Staff PAMAS memverifikasi akunmu.',
    ),
    (
      'Lamar & berbagi',
      'Kirim lamaran, simpan lowongan, dan ikut berbagi di Kabar Pasukan.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final items = [
      for (var i = 0; i < _steps.length; i++)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.brand,
              child: Text(
                '${i + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_steps[i].$1, style: headingStyle(17)),
                  const SizedBox(height: 4),
                  Text(_steps[i].$2, style: bodyMutedStyle(size: 14)),
                ],
              ),
            ),
          ],
        ),
    ];
    return horizontal
        ? _Grid(columns: 3, children: items)
        : Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: 20),
                items[i],
              ],
            ],
          );
  }
}

class _LatestJobs extends StatelessWidget {
  const _LatestJobs({
    required this.jobs,
    required this.columns,
    required this.onTap,
  });

  final List<JobItem> jobs;
  final int columns;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) {
      return Text(
        'Belum ada lowongan. Pantau terus, admin PAMAS akan segera '
        'mengunggah lowongan baru.',
        style: bodyMutedStyle(size: 14),
      );
    }
    return _Grid(
      columns: columns,
      children: [
        for (final job in jobs)
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.border),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.title, style: headingStyle(16)),
                    const SizedBox(height: 4),
                    Text(job.company, style: bodyMutedStyle(size: 14)),
                    const SizedBox(height: 10),
                    Text(
                      '${job.location} · ${job.workType} · ${job.workMode}',
                      style: bodyMutedStyle(
                        size: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _About extends StatelessWidget {
  const _About();

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Text(
        'PAMAS (Pasukan Alumni & Mahasiswa Sofyan Tan) adalah wadah bagi '
        'alumni dan mahasiswa untuk saling terhubung. Portal ini dibuat agar '
        'informasi lowongan kerja tersampaikan secara resmi lewat admin, '
        'anggota bisa berbagi kabar dan pengalaman, dan setiap anggota punya '
        'akses ke kelas pengembangan diri.',
        style: bodyMutedStyle(size: 16, color: AppColors.textPrimary),
      ),
    );
  }
}

class _CallToAction extends StatelessWidget {
  const _CallToAction({
    required this.wide,
    required this.onEnter,
    required this.onSignIn,
  });

  final bool wide;
  final VoidCallback onEnter;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final buttons = Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        FilledButton(
          onPressed: onEnter,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.brand,
          ),
          child: const Text('Masuk ke Beranda'),
        ),
        OutlinedButton(
          key: const Key('landing-sign-in'),
          onPressed: onSignIn,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white),
          ),
          child: const Text('Masuk / Daftar'),
        ),
      ],
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Siap bergabung?', style: headingStyle(24, color: Colors.white)),
        const SizedBox(height: 6),
        const Text(
          'Daftar cukup dengan nomor WhatsApp, atau lihat-lihat dulu tanpa akun.',
          style: TextStyle(color: Color(0xD9FFFFFF), fontSize: 15),
        ),
      ],
    );
    return ColoredBox(
      color: AppColors.brand,
      child: _Bounded(
        vertical: 40,
        child: wide
            ? Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 24),
                  buttons,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 18), buttons],
              ),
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
        vertical: 24,
        child: Text(
          '© ${DateTime.now().year} PAMAS · Portal Karier & Komunitas Pasukan '
          'Alumni & Mahasiswa Sofyan Tan',
          style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 13),
        ),
      ),
    );
  }
}
