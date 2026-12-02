import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/applications_tab.dart';
import 'package:sambung_app/screens/home_tab.dart';
import 'package:sambung_app/screens/jobs_tab.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/profile_tab.dart';
import 'package:sambung_app/screens/training_tab.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_navigation.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

void main() {
  runApp(const SambungApp());
}

class SambungApp extends StatefulWidget {
  const SambungApp({super.key});

  @override
  State<SambungApp> createState() => _SambungAppState();
}

class _SambungAppState extends State<SambungApp> {
  bool _isLoggedIn = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pasukan Alumni · Career Connect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.navy,
          surface: AppColors.surface,
        ),
        fontFamily: 'Roboto',
      ),
      home: _isLoggedIn
          ? PortalShell(onLogout: () => setState(() => _isLoggedIn = false))
          : LoginScreen(onLogin: () => setState(() => _isLoggedIn = true)),
    );
  }
}

class PortalShell extends StatefulWidget {
  const PortalShell({required this.onLogout, super.key});

  final VoidCallback onLogout;

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  int _currentIndex = 0;
  String _jobSearchQuery = '';
  final Set<String> _savedJobIds = {'job-1'};
  final List<ApplicationItem> _applications = [
    ApplicationItem(
      job: sampleJobs[1],
      status: 'Review HR',
      appliedAt: 'Dikirim 2 hari lalu',
      stepIndex: 1,
    ),
  ];

  void _toggleSave(String jobId) {
    setState(() {
      if (!_savedJobIds.add(jobId)) {
        _savedJobIds.remove(jobId);
      }
    });
  }

  void _applyJob(JobItem job) {
    if (_applications.any((item) => item.job.id == job.id)) {
      return;
    }
    setState(() {
      _applications.insert(
        0,
        ApplicationItem(
          job: job,
          status: 'Terkirim',
          appliedAt: 'Baru saja',
          stepIndex: 0,
        ),
      );
    });
    showPortalSnackBar(
      context,
      'Lamaran untuk ${job.title} berhasil dikirim.',
    );
  }

  void _openJobsWithSearch(String query) {
    setState(() {
      _jobSearchQuery = query;
      _currentIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appliedIds = _applications.map((item) => item.job.id).toSet();
    final pages = <Widget>[
      HomeTab(
        jobs: sampleJobs,
        trainings: sampleTrainings,
        savedJobIds: _savedJobIds,
        appliedJobIds: appliedIds,
        onToggleSave: _toggleSave,
        onApplyJob: _applyJob,
        onNavigateTab: (index) => setState(() => _currentIndex = index),
        onSearchJobs: _openJobsWithSearch,
      ),
      JobsTab(
        jobs: sampleJobs,
        savedJobIds: _savedJobIds,
        appliedJobIds: appliedIds,
        initialQuery: _jobSearchQuery,
        onToggleSave: _toggleSave,
        onApplyJob: _applyJob,
      ),
      ApplicationsTab(
        applications: _applications,
        onBrowseJobs: () => setState(() => _currentIndex = 1),
        onOpenJob: (job) => openJobDetailPage(
          context: context,
          job: job,
          savedJobIds: _savedJobIds,
          appliedJobIds: appliedIds,
          onToggleSave: _toggleSave,
          onApplyJob: _applyJob,
        ),
      ),
      const TrainingTab(trainings: sampleTrainings),
      ProfileTab(
        savedCount: _savedJobIds.length,
        appliedCount: _applications.length,
        onLogout: widget.onLogout,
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
  const _PortalBottomNavBar({
    required this.currentIndex,
    required this.onTap,
  });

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
          height: 64,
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
                          size: 22,
                          color: currentIndex == i
                              ? AppColors.teal
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 4),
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
                                ? AppColors.teal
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
