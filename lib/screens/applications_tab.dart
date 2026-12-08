import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

class ApplicationsTab extends StatelessWidget {
  const ApplicationsTab({
    required this.applications,
    required this.onBrowseJobs,
    required this.onOpenJob,
    super.key,
  });

  final List<ApplicationItem> applications;
  final VoidCallback onBrowseJobs;
  final ValueChanged<JobItem> onOpenJob;

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 820,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 24 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Lamaran Saya', style: headingStyle(24)),
              const SizedBox(height: 6),
              Text(
                'Pantau progres seleksi dan jadwal wawancara secara langsung.',
                style: bodyMutedStyle(size: 13),
              ),
              const SizedBox(height: 18),
              if (applications.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: portalCardDecoration(),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        size: 38,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 10),
                      Text('Belum ada lamaran aktif', style: headingStyle(16)),
                      const SizedBox(height: 6),
                      Text(
                        'Mulai lamar lowongan dari mitra perusahaan atau referral alumni.',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 12.5),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: onBrowseJobs,
                        child: const Text('Cari Lowongan'),
                      ),
                    ],
                  ),
                )
              else
                for (final app in applications) ...[
                  _ApplicationCard(
                    application: app,
                    onTap: () => onOpenJob(app.job),
                  ),
                  const SizedBox(height: 14),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({required this.application, required this.onTap});

  final ApplicationItem application;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isAccepted = application.status == 'Diterima';
    final isRejected = application.status == 'Tidak diterima';
    final isInterview = application.stepIndex >= 2;
    final pillBg = isAccepted
        ? AppColors.emeraldSoft
        : isRejected
        ? AppColors.dangerSoft
        : isInterview
        ? AppColors.brandSoft
        : AppColors.amberSoft;
    final pillFg = isAccepted
        ? AppColors.emerald
        : isRejected
        ? AppColors.danger
        : isInterview
        ? AppColors.brand
        : AppColors.amber;
    final canWithdraw =
        application.appliedAtEpoch == null ||
        DateTime.now().millisecondsSinceEpoch - application.appliedAtEpoch! <
            const Duration(hours: 24).inMilliseconds;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        application.job.title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${application.job.company} · ${application.appliedAt}',
                        style: bodyMutedStyle(size: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Text(
                    application.status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: pillFg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  Expanded(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: i <= application.stepIndex
                            ? AppColors.accent
                            : AppColors.tagBg,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  if (i < 3) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 8),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Terkirim',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  'Review HR',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  'Wawancara',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  'Penawaran',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            if (canWithdraw ||
                (application.stepIndex >= 1 && application.stepIndex < 3)) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canWithdraw)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await PortalScope.read(
                          context,
                        ).withdrawApplication(application.job.id);
                        if (!context.mounted) return;
                        showPortalSnackBar(
                          context,
                          ok
                              ? 'Lamaran berhasil ditarik kembali.'
                              : 'Lamaran sudah melewati batas 24 jam.',
                        );
                      },
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: const Text('Tarik kembali'),
                    ),
                  if (application.stepIndex == 1)
                    FilledButton.icon(
                      onPressed: () async {
                        await PortalScope.read(
                          context,
                        ).updateMyApplicationStatus(
                          application.job.id,
                          'Wawancara',
                        );
                      },
                      icon: const Icon(Icons.event_available_rounded, size: 16),
                      label: const Text('Masuk wawancara'),
                    ),
                  if (application.stepIndex == 2) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        await PortalScope.read(
                          context,
                        ).updateMyApplicationStatus(
                          application.job.id,
                          'Diterima',
                        );
                      },
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 16,
                      ),
                      label: const Text('Diterima'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await PortalScope.read(
                          context,
                        ).updateMyApplicationStatus(
                          application.job.id,
                          'Tidak diterima',
                        );
                      },
                      icon: const Icon(Icons.cancel_outlined, size: 16),
                      label: const Text('Tidak diterima'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
