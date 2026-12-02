import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_navigation.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    required this.jobs,
    required this.trainings,
    required this.savedJobIds,
    required this.appliedJobIds,
    required this.onToggleSave,
    required this.onApplyJob,
    required this.onNavigateTab,
    required this.onSearchJobs,
    super.key,
  });

  final List<JobItem> jobs;
  final List<TrainingItem> trainings;
  final Set<String> savedJobIds;
  final Set<String> appliedJobIds;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<JobItem> onApplyJob;
  final ValueChanged<int> onNavigateTab;
  final ValueChanged<String> onSearchJobs;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch() {
    widget.onSearchJobs(_searchController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalTopBar(onAvatarTap: () => widget.onNavigateTab(4)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  _MintDot(size: 6),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SELAMAT DATANG DI RUANG PELUANGMU',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              RichText(
                text: TextSpan(
                  style: headingStyle(30),
                  children: const [
                    TextSpan(text: 'Langkah baru, masa depan\nbaru'),
                    TextSpan(
                      text: '.',
                      style: TextStyle(color: AppColors.mintBright),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Halo, Andi! Peluang baik menunggu langkah hebatmu.',
                style: bodyMutedStyle(size: 13.5),
              ),
              const SizedBox(height: 22),
              _HeroBanner(onExploreTap: () => widget.onNavigateTab(1)),
              const SizedBox(height: 16),
              _StatsSummaryCard(
                onJobsTap: () => widget.onNavigateTab(1),
                onTrainingsTap: () => widget.onNavigateTab(3),
                onCompaniesTap: () => openCompaniesListPage(
                  context: context,
                  jobs: widget.jobs,
                  savedJobIds: widget.savedJobIds,
                  appliedJobIds: widget.appliedJobIds,
                  onToggleSave: widget.onToggleSave,
                  onApplyJob: widget.onApplyJob,
                ),
              ),
              const SizedBox(height: 28),
              PortalSectionHeader(
                title: 'Peluang untuk langkah\nberikutnya',
                subtitle: 'Lowongan pilihan dari jaringan alumni dan mitra terpercaya.',
                onActionTap: () => widget.onNavigateTab(1),
              ),
              const SizedBox(height: 16),
              _SearchPromptBar(
                controller: _searchController,
                onSubmit: _submitSearch,
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 294,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: widget.jobs.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final job = widget.jobs[index];
                    return JobOpportunityCard(
                      width: 266,
                      job: job,
                      isSaved: widget.savedJobIds.contains(job.id),
                      onToggleSave: () => widget.onToggleSave(job.id),
                      onCompanyTap: () => openCompanyDetailPage(
                        context: context,
                        companyId: job.companyId,
                        allJobs: widget.jobs,
                        savedJobIds: widget.savedJobIds,
                        appliedJobIds: widget.appliedJobIds,
                        onToggleSave: widget.onToggleSave,
                        onApplyJob: widget.onApplyJob,
                      ),
                      onTap: () => openJobDetailPage(
                        context: context,
                        job: job,
                        savedJobIds: widget.savedJobIds,
                        appliedJobIds: widget.appliedJobIds,
                        onToggleSave: widget.onToggleSave,
                        onApplyJob: widget.onApplyJob,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 30),
              PortalSectionHeader(
                title: 'Upgrade skill, buka lebih banyak\npeluang',
                subtitle:
                    'Belajar langsung dari praktisi. Siapkan dirimu untuk dunia kerja.',
                onActionTap: () => widget.onNavigateTab(3),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 274,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: widget.trainings.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final training = widget.trainings[index];
                    return TrainingBannerCard(
                      width: 266,
                      training: training,
                      onTap: () => openTrainingDetailPage(
                        context: context,
                        training: training,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MintDot extends StatelessWidget {
  const _MintDot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.mintBright,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onExploreTap});

  final VoidCallback onExploreTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A2138), Color(0xFF103354)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1E0D253F),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            bottom: -24,
            child: Container(
              width: 176,
              height: 176,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.mint.withValues(alpha: 0.22),
                    Colors.white.withValues(alpha: 0.02),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            top: 42,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.mint.withValues(alpha: 0.16),
                ),
              ),
            ),
          ),
          Positioned(
            right: -6,
            top: 36,
            bottom: 0,
            width: 146,
            child: Image.asset(
              'assets/images/hero_alumni.png',
              fit: BoxFit.contain,
              alignment: Alignment.bottomRight,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    _MintDot(size: 5),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'TERHUBUNG. BERTUMBUH. BERDAMPAK.',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: Color(0xFF9FB3C8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(right: 116),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 20.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.2,
                            letterSpacing: -0.5,
                          ),
                          children: [
                            TextSpan(text: 'Bukan sekadar alumni.\nKita adalah '),
                            TextSpan(
                              text: 'masa depan.',
                              style: TextStyle(color: AppColors.mint),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Temukan pekerjaan yang tepat, tingkatkan keahlian, dan wujudkan potensi terbaikmu bersama kami.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFCBD5E1),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: onExploreTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.mint,
                          foregroundColor: AppColors.navy,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Temukan Peluangmu',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 15),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const _OverlappingAvatars(),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: const TextSpan(
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFFCBD5E1),
                                  height: 1.3,
                                ),
                                children: [
                                  TextSpan(text: 'Bersama '),
                                  TextSpan(
                                    text: '1.200+',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(text: ' alumni yang terus bertumbuh'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlappingAvatars extends StatelessWidget {
  const _OverlappingAvatars();

  @override
  Widget build(BuildContext context) {
    const badges = [
      ('RA', Color(0xFFFDE68A), AppColors.navy),
      ('DN', Color(0xFFA7F3D0), AppColors.navy),
      ('PZ', Color(0xFFE2E8F0), AppColors.navy),
      ('+', Color(0xFF1E3A5F), Colors.white),
    ];
    return SizedBox(
      width: 72,
      height: 24,
      child: Stack(
        children: [
          for (var i = 0; i < badges.length; i++)
            Positioned(
              left: i * 16.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: badges[i].$2,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF0D253F), width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  badges[i].$1,
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: badges[i].$3,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsSummaryCard extends StatelessWidget {
  const _StatsSummaryCard({
    required this.onJobsTap,
    required this.onTrainingsTap,
    required this.onCompaniesTap,
  });

  final VoidCallback onJobsTap;
  final VoidCallback onTrainingsTap;
  final VoidCallback onCompaniesTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatColumn(
                icon: Icons.work_outline_rounded,
                iconColor: AppColors.blue,
                value: '128+',
                label: 'Lowongan aktif',
                onTap: onJobsTap,
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.divider,
            ),
            Expanded(
              child: _StatColumn(
                icon: Icons.menu_book_outlined,
                iconColor: AppColors.emerald,
                value: '24',
                label: 'Pelatihan kompetensi',
                onTap: onTrainingsTap,
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.divider,
            ),
            Expanded(
              child: _StatColumn(
                icon: Icons.people_outline_rounded,
                iconColor: AppColors.purple,
                value: '45+',
                label: 'Mitra perusahaan',
                onTap: onCompaniesTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchPromptBar extends StatelessWidget {
  const _SearchPromptBar({
    required this.controller,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onSubmit(),
              style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
              decoration: const InputDecoration(
                hintText: 'Posisi, perusahaan, atau kata kunci...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onSubmit,
            borderRadius: BorderRadius.circular(11),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
