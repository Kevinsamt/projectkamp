import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_shell.dart';
import 'package:sambung_app/screens/applications_tab.dart';
import 'package:sambung_app/screens/home_tab.dart';
import 'package:sambung_app/screens/jobs_tab.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/profile_tab.dart';
import 'package:sambung_app/screens/training_tab.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_navigation.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

void main() {
  runApp(const SambungApp());
}

class SambungApp extends StatefulWidget {
  const SambungApp({this.store, super.key});

  /// Opsional, untuk test. Default: store in-memory dengan OTP demo.
  final PortalStore? store;

  @override
  State<SambungApp> createState() => _SambungAppState();
}

class _SambungAppState extends State<SambungApp> {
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
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => _buildApp(_store.currentUser),
      ),
    );
  }

  Widget _buildApp(PortalUser? user) {
    return MaterialApp(
      title: 'Pasukan Alumni · Career Connect',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      // Tanpa login langsung ke Beranda (mode tamu). Login hanya diminta
      // saat melamar / aksi pribadi lain, lihat [ensureSignedIn].
      home: user?.isAdmin ?? false
          ? AdminShell(key: ValueKey(user!.id), onLogout: _store.signOut)
          : PortalShell(
              key: const ValueKey('portal'),
              onLogout: _store.signOut,
            ),
    );
  }
}

/// Tema merah PAMAS: komponen bawaan (tombol, chip, input, progress, switch)
/// otomatis memakai warna merek tanpa perlu diatur satu per satu.
ThemeData _buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    primary: AppColors.brand,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    error: AppColors.danger,
    surface: AppColors.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      foregroundColor: AppColors.textPrimary,
      iconTheme: IconThemeData(color: AppColors.brand),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.brand,
        side: const BorderSide(color: AppColors.brandBorder),
      ),
    ),
    chipTheme: ChipThemeData(
      selectedColor: AppColors.brand,
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.border),
      secondaryLabelStyle: const TextStyle(color: Colors.white),
      checkmarkColor: Colors.white,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.accent, width: 1.6),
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
    navigationBarTheme: const NavigationBarThemeData(
      indicatorColor: AppColors.brandSoft,
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: AppColors.accent),
  );
}

class PortalShell extends StatefulWidget {
  const PortalShell({required this.onLogout, super.key});

  final VoidCallback onLogout;

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  int _currentIndex = 0;

  Future<void> _toggleSave(String jobId) async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Masuk untuk menyimpan lowongan.',
    );
    if (!ok || !mounted) return;
    PortalScope.read(context).toggleSave(jobId);
  }

  Future<void> _applyJob(JobItem job) async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Masuk dulu untuk mengirim lamaran ke ${job.company}.',
    );
    if (!ok || !mounted) return;
    if (PortalScope.read(context).applyJob(job)) {
      showPortalSnackBar(
        context,
        'Lamaran untuk ${job.title} berhasil dikirim.',
      );
    }
  }

  void _logout() {
    setState(() => _currentIndex = 0);
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    final jobs = store.approvedJobs;
    final savedIds = store.savedJobIds;
    final appliedIds = store.appliedJobIds;
    final pages = <Widget>[
      HomeTab(onNavigateTab: (index) => setState(() => _currentIndex = index)),
      JobsTab(
        jobs: jobs,
        savedJobIds: savedIds,
        appliedJobIds: appliedIds,
        initialQuery: '',
        onToggleSave: _toggleSave,
        onApplyJob: _applyJob,
      ),
      user == null
          ? const GuestPrompt(
              title: 'Lamaran Saya',
              message:
                  'Masuk untuk mengirim lamaran dan memantau progres seleksi.',
              icon: Icons.description_outlined,
            )
          : ApplicationsTab(
              applications: store.applications,
              onBrowseJobs: () => setState(() => _currentIndex = 1),
              onOpenJob: (job) => openJobDetailPage(
                context: context,
                job: job,
                savedJobIds: savedIds,
                appliedJobIds: appliedIds,
                onToggleSave: _toggleSave,
                onApplyJob: _applyJob,
              ),
            ),
      const TrainingTab(trainings: sampleTrainings),
      user == null
          ? const GuestPrompt(
              title: 'Profil',
              message:
                  'Masuk sebagai anggota PAMAS untuk melamar, menyimpan '
                  'lowongan, dan mengajukan info loker.',
              icon: Icons.person_outline_rounded,
            )
          : ProfileTab(
              user: user,
              submittedJobs: store.jobsSubmittedBy(user.id),
              savedCount: savedIds.length,
              appliedCount: store.applications.length,
              onLogout: _logout,
            ),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _currentIndex, children: pages),
      ),
      bottomNavigationBar: _PortalBottomNavBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }
}

class _PortalBottomNavBar extends StatelessWidget {
  const _PortalBottomNavBar({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Beranda'),
    (Icons.work_outline_rounded, Icons.work_rounded, 'Lowongan'),
    (Icons.description_outlined, Icons.description_rounded, 'Lamaran'),
    (Icons.menu_book_outlined, Icons.menu_book_rounded, 'Pelatihan'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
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
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          currentIndex == i ? _items[i].$2 : _items[i].$1,
                          size: 24,
                          color: currentIndex == i
                              ? AppColors.brand
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _items[i].$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: currentIndex == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: currentIndex == i
                                ? AppColors.accent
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
    );
  }
}
