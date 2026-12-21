import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/about_pamas_page.dart';
import 'package:sambung_app/screens/admin/admin_shell.dart';
import 'package:sambung_app/screens/applications_tab.dart';
import 'package:sambung_app/screens/home_tab.dart';
import 'package:sambung_app/screens/jobs_tab.dart';
import 'package:sambung_app/screens/landing_page.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/notifications_page.dart';
import 'package:sambung_app/screens/profile_tab.dart';
import 'package:sambung_app/screens/training_tab.dart';
import 'package:sambung_app/screens/umkm_tab.dart';
import 'package:sambung_app/screens/verification_gate_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_navigation.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  // Batasi cache dekode gambar agar tab browser/HP tidak boros RAM.
  PaintingBinding.instance.imageCache
    ..maximumSize = 100
    ..maximumSizeBytes = 32 * 1024 * 1024;
  runApp(const SambungApp());
}

class SambungApp extends StatefulWidget {
  const SambungApp({this.store, this.showLanding = kIsWeb, super.key});

  /// Opsional, untuk test. Default: store in-memory dengan OTP demo.
  final PortalStore? store;

  /// Tampilkan halaman informasi bagi pengunjung yang belum login. Default
  /// hanya di versi web; aplikasi Android/iOS langsung masuk ke Beranda.
  final bool showLanding;

  @override
  State<SambungApp> createState() => _SambungAppState();
}

class _SambungAppState extends State<SambungApp> {
  static final ThemeData _appTheme = _buildTheme();
  late final PortalStore _store = widget.store ?? PortalStore();

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PortalScope(
      store: _store,
      child: MaterialApp(
        title: 'Pasukan Alumni · Career Connect',
        debugShowCheckedModeBanner: false,
        theme: _appTheme,
        home: _RootView(store: _store, showLanding: widget.showLanding),
      ),
    );
  }
}

/// Hanya membangun ulang root saat hak pengelola (Admin/Staff) atau
/// halaman awal vs portal berubah, sehingga notifyListeners() biasa tidak
/// membangun ulang [MaterialApp].
class _RootView extends StatefulWidget {
  const _RootView({required this.store, required this.showLanding});

  final PortalStore store;
  final bool showLanding;

  @override
  State<_RootView> createState() => _RootViewState();
}

class _RootViewState extends State<_RootView> {
  /// Tab portal yang dipilih dari halaman informasi sebelum login.
  PortalEntry _entry = PortalEntry.beranda;
  bool _guestEntered = false;
  late String? _moderatorId = _currentModeratorId();
  late bool _signedIn = widget.store.currentUser != null;
  late bool _loadingData = widget.store.isLoadingSessionData;
  late bool _awaiting = _currentAwaiting();

  bool _currentAwaiting() =>
      widget.store.currentUser?.isAwaitingVerification ?? false;

  String? _currentModeratorId() {
    final user = widget.store.currentUser;
    return (user?.canModerate ?? false) ? user!.id : null;
  }

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_handleStoreChange);
  }

  @override
  void didUpdateWidget(covariant _RootView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_handleStoreChange);
      widget.store.addListener(_handleStoreChange);
      _moderatorId = _currentModeratorId();
      _signedIn = widget.store.currentUser != null;
      _loadingData = widget.store.isLoadingSessionData;
      _awaiting = _currentAwaiting();
    }
  }

  void _handleStoreChange() {
    if (!mounted) return;
    final nextId = _currentModeratorId();
    final signedIn = widget.store.currentUser != null;
    final loadingData = widget.store.isLoadingSessionData;
    final awaiting = _currentAwaiting();
    if (nextId != _moderatorId ||
        signedIn != _signedIn ||
        loadingData != _loadingData ||
        awaiting != _awaiting) {
      final rootChanged = nextId != _moderatorId || signedIn != _signedIn;
      setState(() {
        _moderatorId = nextId;
        _signedIn = signedIn;
        _loadingData = loadingData;
        _awaiting = awaiting;
        if (!signedIn) {
          _entry = PortalEntry.beranda;
          _guestEntered = false;
        }
      });
      if (rootChanged) {
        Navigator.maybeOf(context)?.popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_handleStoreChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Isi portal baru diunduh setelah login: tahan di layar memuat supaya
    // Beranda/panel admin tidak sempat tampil kosong seolah data hilang.
    // Pendaftar yang belum di-ACC staff hanya melihat status pendaftarannya
    // (menunggu / ditolak + data yang perlu diperbaiki).
    if (_signedIn && _awaiting) {
      return VerificationGatePage(
        key: const ValueKey('verification-gate-root'),
        onLogout: widget.store.signOut,
      );
    }
    if (_signedIn && _loadingData) {
      return const _SessionLoadingView(key: ValueKey('session-loading'));
    }
    final modId = _moderatorId;
    if (modId != null) {
      return AdminShell(key: ValueKey(modId), onLogout: widget.store.signOut);
    }
    // Web menampilkan halaman informasi sebelum login; pengunjung dapat membuka
    // Beranda & UMKM, sementara fitur lain tetap terkunci hingga masuk.
    if (!_signedIn && widget.showLanding && !_guestEntered) {
      return LandingPage(
        key: const ValueKey('landing'),
        onEnter: (entry) => setState(() {
          _entry = entry;
          _guestEntered = true;
        }),
      );
    }
    return PortalShell(
      key: const ValueKey('portal'),
      initialIndex: _entry == PortalEntry.lowongan ? 1 : 0,
      onLogout: widget.store.signOut,
      onShowInfo: widget.showLanding
          ? () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const AboutPamasPage()))
          : null,
    );
  }
}

/// Layar singkat setelah login sementara data anggota diunduh dari server.
class _SessionLoadingView extends StatelessWidget {
  const _SessionLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: PamasConvergingLoader(message: 'Memuat data PAMAS…'),
        ),
      ),
    );
  }
}

const _controlShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
);

/// Tema merah PAMAS: komponen bawaan (tombol, chip, input, progress, switch)
/// otomatis memakai warna merek tanpa perlu diatur satu per satu.
ThemeData _buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    primary: AppColors.brand,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    tertiary: AppColors.teal,
    onTertiary: Colors.white,
    error: AppColors.danger,
    surface: AppColors.surface,
  );
  // Tipografi Crimson Glass: judul Mulish (lewat headingStyle), isi Instrument
  // Sans sebagai font dasar. Dari google_fonts, tanpa aset font lokal.
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: GoogleFonts.instrumentSans().fontFamily,
    fontFamilyFallback: const ['Inter', 'Segoe UI', 'Roboto', 'sans-serif'],
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textPrimary,
      iconTheme: IconThemeData(color: AppColors.brand),
    ),
    // Tombol memakai sudut kontrol (8), bukan kapsul bawaan Material 3.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        shape: _controlShape,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(shape: _controlShape),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        shape: _controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.brand,
        side: const BorderSide(color: AppColors.brandBorder),
        shape: _controlShape,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: _controlShape,
      selectedColor: AppColors.brand,
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.border),
      secondaryLabelStyle: const TextStyle(color: Colors.white),
      checkmarkColor: Colors.white,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.accent,
      selectionColor: AppColors.brandBorder,
      selectionHandleColor: AppColors.accent,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 66,
      indicatorColor: AppColors.brandSoft,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? AppColors.brand : AppColors.textSecondary,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppColors.brand : AppColors.textSecondary,
        );
      }),
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: AppColors.accent),
  );
}

class PortalShell extends StatefulWidget {
  const PortalShell({
    required this.onLogout,
    this.initialIndex = 0,
    this.onShowInfo,
    super.key,
  });

  final VoidCallback onLogout;
  final int initialIndex;

  /// Kembali ke halaman informasi (hanya web).
  final VoidCallback? onShowInfo;

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  late int _currentIndex = widget.initialIndex;
  late final Set<int> _visitedTabs = {widget.initialIndex};

  void _selectTab(int index) {
    if (_currentIndex == index && _visitedTabs.contains(index)) return;
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  Future<void> _toggleSave(String jobId) async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Masuk untuk menyimpan lowongan.',
    );
    if (!ok || !mounted) return;
    PortalScope.read(context).toggleSave(jobId);
  }

  Future<void> _applyJob(JobItem job) async {
    final ok = await ensureCanParticipate(
      context,
      reason: 'Masuk dulu untuk mengirim lamaran ke ${job.company}.',
    );
    if (!ok || !mounted) return;
    if (job.isClosed) {
      showPortalSnackBar(
        context,
        'Maaf, masa pendaftaran "${job.title}" sudah ditutup.',
      );
      return;
    }
    final confirmed = await showMascotTwoStepConfirm(
      context: context,
      title: 'Kirim lamaran?',
      message:
          'Posisi "${job.title}" di ${job.company}.\n'
          'Data profilmu akan dikirim sebagai CV lamaran.',
      confirmQuestion: 'Yakin nih mau melamar?',
      checkLabel: 'Saya yakin ingin melamar posisi ini.',
      confirmLabel: 'Ya, Kirim Lamaran',
      step1Key: const Key('apply-step1-next'),
      checkKey: const Key('apply-confirm-check'),
      confirmKey: const Key('apply-confirm-submit'),
    );
    if (!confirmed || !mounted) return;
    final store = PortalScope.read(context);
    final res = await store.applyJob(job);
    if (!mounted) return;
    if (res.ok) {
      showPortalSnackBar(
        context,
        'Lamaran untuk ${job.title} berhasil dikirim.',
      );
    } else {
      showPortalSnackBar(context, switch (res.error) {
        'closed' => 'Masa pendaftaran sudah ditutup.',
        'already_applied' => 'Kamu sudah pernah melamar lowongan ini.',
        'forbidden' => 'Akun belum bisa melamar. Lengkapi verifikasi dulu.',
        _ => 'Gagal mengirim lamaran. Coba lagi.',
      });
    }
  }

  void _logout() {
    _selectTab(0);
    widget.onLogout();
  }

  static const _navTabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Beranda'),
    (Icons.work_outline_rounded, Icons.work_rounded, 'Lowongan'),
    (Icons.description_outlined, Icons.description_rounded, 'Lamaran'),
    (Icons.menu_book_outlined, Icons.menu_book_rounded, 'Pelatihan'),
    (Icons.storefront_outlined, Icons.storefront_rounded, 'UMKM'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
  ];

  void _openSubpage({
    required String title,
    required Widget Function(BuildContext, PortalStore, PortalUser?) builder,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Builder(
          builder: (innerCtx) {
            final store = PortalScope.of(innerCtx);
            return Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.surface,
                surfaceTintColor: Colors.transparent,
                title: Text(title, style: headingStyle(18)),
                bottom: const PreferredSize(
                  preferredSize: Size.fromHeight(1),
                  child: Divider(height: 1, color: AppColors.divider),
                ),
              ),
              body: builder(innerCtx, store, store.currentUser),
            );
          },
        ),
      ),
    );
  }

  void _openLamaran() => _openSubpage(
    title: 'Lamaran Saya',
    builder: (ctx, store, user) => user == null
        ? const GuestPrompt(
            title: 'Lamaran Saya',
            message:
                'Masuk untuk mengirim lamaran dan memantau progres seleksi.',
            icon: Icons.description_outlined,
          )
        : ApplicationsTab(
            applications: store.applications,
            onBrowseJobs: () {
              Navigator.of(ctx).pop();
              _selectTab(1);
            },
            onOpenJob: (job) => openJobDetailPage(
              context: ctx,
              job: job,
              savedJobIds: store.savedJobIds,
              appliedJobIds: store.appliedJobIds,
              onToggleSave: _toggleSave,
              onApplyJob: _applyJob,
            ),
          ),
  );

  void _openPelatihan() => _openSubpage(
    title: 'Pelatihan',
    builder: (ctx, store, user) => user == null
        ? const GuestPrompt(
            title: 'Pelatihan',
            message:
                'Masuk sebagai anggota PAMAS untuk melihat pelatihan & '
                'kelas yang tersedia.',
            icon: Icons.menu_book_outlined,
          )
        : TrainingTab(trainings: store.trainings),
  );

  void _openUmkm() =>
      _openSubpage(title: 'UMKM PAMAS', builder: (_, _, _) => const UmkmTab());

  void _openTabOrSubpage(int index, {required bool isDesktop}) {
    if (!isDesktop) {
      if (index == 2) return _openLamaran();
      if (index == 3) return _openPelatihan();
      if (index == 4) return _openUmkm();
    }
    _selectTab(index);
  }

  Widget _buildTab(
    int index, {
    required PortalStore store,
    required PortalUser? user,
    required List<JobItem> jobs,
    required Set<String> savedIds,
    required Set<String> appliedIds,
    required bool isDesktop,
  }) => switch (index) {
    0 => HomeTab(
      showTopBar: !isDesktop,
      onNavigateTab: (i) => _openTabOrSubpage(i, isDesktop: isDesktop),
      onOpenLamaran: _openLamaran,
      onOpenPelatihan: _openPelatihan,
      onOpenUmkm: _openUmkm,
    ),
    1 =>
      user == null
          ? const GuestPrompt(
              title: 'Lowongan',
              message:
                  'Masuk sebagai anggota PAMAS untuk melihat dan melamar '
                  'lowongan kerja dari perusahaan mitra.',
              icon: Icons.work_outline_rounded,
            )
          : JobsTab(
              jobs: jobs,
              savedJobIds: savedIds,
              appliedJobIds: appliedIds,
              initialQuery: '',
              onToggleSave: _toggleSave,
              onApplyJob: _applyJob,
            ),
    2 =>
      user == null
          ? const GuestPrompt(
              title: 'Lamaran Saya',
              message:
                  'Masuk untuk mengirim lamaran dan memantau progres seleksi.',
              icon: Icons.description_outlined,
            )
          : ApplicationsTab(
              applications: store.applications,
              onBrowseJobs: () => _selectTab(1),
              onOpenJob: (job) => openJobDetailPage(
                context: context,
                job: job,
                savedJobIds: store.savedJobIds,
                appliedJobIds: store.appliedJobIds,
                onToggleSave: _toggleSave,
                onApplyJob: _applyJob,
              ),
            ),
    3 =>
      user == null
          ? const GuestPrompt(
              title: 'Pelatihan',
              message:
                  'Masuk sebagai anggota PAMAS untuk melihat pelatihan & '
                  'kelas yang tersedia.',
              icon: Icons.menu_book_outlined,
            )
          : TrainingTab(trainings: store.trainings),
    4 => const UmkmTab(),
    _ =>
      user == null
          ? const GuestPrompt(
              title: 'Profil',
              message:
                  'Masuk sebagai anggota PAMAS untuk melamar, menyimpan '
                  'lowongan, dan berbagi di Beranda.',
              icon: Icons.person_outline_rounded,
            )
          : ProfileTab(
              user: user,
              savedCount: savedIds.length,
              appliedCount: store.applications.length,
              onLogout: _logout,
            ),
  };

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    final jobs = store.jobs;
    final savedIds = store.savedJobIds;
    final appliedIds = store.appliedJobIds;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    final content = Column(
      children: [
        if (isDesktop)
          PortalTopBar(
            onNotificationsTap: () => openNotificationsPage(
              context,
              onOpenProfile: () => _selectTab(5),
              onOpenTab: _selectTab,
            ),
            center: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 2,
              children: [
                for (var i = 0; i < _navTabs.length; i++)
                  _DesktopTopNavItem(
                    icon: _currentIndex == i ? _navTabs[i].$2 : _navTabs[i].$1,
                    label: _navTabs[i].$3,
                    selected: _currentIndex == i,
                    onTap: () => _selectTab(i),
                  ),
              ],
            ),
            extraActions: [
              if (user == null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: FilledButton(
                    onPressed: () => openLoginScreen(context),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Masuk'),
                  ),
                ),
            ],
          ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < _navTabs.length; i++)
                if (_visitedTabs.contains(i))
                  Offstage(
                    offstage: _currentIndex != i,
                    child: TickerMode(
                      enabled: _currentIndex == i,
                      child: _buildTab(
                        i,
                        store: store,
                        user: user,
                        jobs: jobs,
                        savedIds: savedIds,
                        appliedIds: appliedIds,
                        isDesktop: isDesktop,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
    final body = SafeArea(
      top: !isDesktop && _currentIndex != 0,
      bottom: false,
      child: content,
    );
    return Scaffold(
      body: widget.onShowInfo == null
          ? body
          : PortalInfoLink(onTap: widget.onShowInfo!, child: body),
      bottomNavigationBar: isDesktop
          ? null
          : _PortalBottomNavBar(currentIndex: _currentIndex, onTap: _selectTab),
    );
  }
}

class _DesktopTopNavItem extends StatelessWidget {
  const _DesktopTopNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brand : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.brandSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.brandBorder : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PortalBottomNavBar extends StatelessWidget {
  const _PortalBottomNavBar({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  // Mobile bottom navbar hanya 3 menu utama agar lega dan tidak menabrak
  // sudut layar / home indicator; Lamaran, Pelatihan & UMKM ada di pintasan Beranda.
  static const _mobileItems = [
    (
      index: 0,
      icon: Icons.home_outlined,
      active: Icons.home_rounded,
      label: 'Beranda',
    ),
    (
      index: 1,
      icon: Icons.work_outline_rounded,
      active: Icons.work_rounded,
      label: 'Lowongan',
    ),
    (
      index: 5,
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                for (final item in _mobileItems)
                  Expanded(
                    child: InkWell(
                      onTap: () => onTap(item.index),
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: currentIndex == item.index
                                  ? AppColors.brandSoft
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Icon(
                              currentIndex == item.index
                                  ? item.active
                                  : item.icon,
                              size: 22,
                              color: currentIndex == item.index
                                  ? AppColors.brand
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: currentIndex == item.index
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: currentIndex == item.index
                                  ? AppColors.brand
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
