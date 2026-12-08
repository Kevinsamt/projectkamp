import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

class TrainingTab extends StatelessWidget {
  const TrainingTab({required this.trainings, super.key});

  final List<TrainingItem> trainings;

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: isDesktop ? 960 : 680,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 24 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pelatihan Kompetensi', style: headingStyle(24)),
              const SizedBox(height: 6),
              Text(
                'Pasukan Alumni Class: kelas gratis dan bersertifikat langsung dari praktisi.',
                style: bodyMutedStyle(size: 13),
              ),
              const SizedBox(height: 18),
              if (trainings.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: portalCardDecoration(),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 40,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada kelas pelatihan',
                        style: headingStyle(17),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kelas kompetensi resmi dari PAMAS akan tampil di sini.',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 13),
                      ),
                    ],
                  ),
                )
              else if (isDesktop)
                for (var i = 0; i < trainings.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TrainingBannerCard(
                          training: trainings[i],
                          showProgress: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  TrainingDetailPage(training: trainings[i]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: i + 1 < trainings.length
                            ? TrainingBannerCard(
                                training: trainings[i + 1],
                                showProgress: true,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => TrainingDetailPage(
                                      training: trainings[i + 1],
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox(),
                      ),
                    ],
                  ),
                ]
              else
                for (final item in trainings) ...[
                  TrainingBannerCard(
                    training: item,
                    showProgress: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TrainingDetailPage(training: item),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Full-page training details and syllabus screen.
class TrainingDetailPage extends StatelessWidget {
  const TrainingDetailPage({required this.training, super.key});

  final TrainingItem training;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final isDark = training.darkBanner;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Detail Pelatihan', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isDark ? AppColors.bannerDark : AppColors.bannerLight,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kelas PAMAS · ${training.category}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? const Color(0xFFF9C9CF) : AppColors.accent,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  training.title,
                  style: headingStyle(
                    22,
                    color: isDark ? Colors.white : AppColors.brand,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${training.instructor} · ${training.duration}',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFFD1FAE5)
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Ringkasan Kelas', style: headingStyle(17)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              training.summary,
              style: bodyMutedStyle(size: 13.5, color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Materi Pelatihan (${training.syllabus.length} Modul)',
            style: headingStyle(17),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < training.syllabus.length; i++) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 19,
                        color: AppColors.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          training.syllabus[i],
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (i < training.syllabus.length - 1)
                    const Divider(height: 18, color: AppColors.divider),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: () => showPortalSnackBar(
                context,
                'Melanjutkan modul "${training.title}".',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
              ),
              child: Text(
                training.progress >= 1.0
                    ? 'Lihat Sertifikat Kelas'
                    : 'Lanjut Belajar',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
