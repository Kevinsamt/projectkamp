import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Konfirmasi + alasan wajib sebelum menarik kembali lamaran (aturan 7.3).
/// Alasan disimpan & otomatis masuk ke panel admin.
Future<void> _confirmWithdraw(
  BuildContext context,
  ApplicationItem application,
) async {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final reason = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: const MascotDialogTitle(
        title: 'Tarik kembali lamaran?',
        subtitle: 'Langkah 1 dari 2 · Isi alasan pembatalan',
        action: MascotAction.yakin,
      ),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lamaran "${application.job.title}" akan dibatalkan. Tindakan '
              'ini tidak bisa dibatalkan. Tuliskan alasan pembatalan '
              '(wajib) — alasan akan diteruskan ke admin PAMAS.',
              style: bodyMutedStyle(size: 12.5),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('withdraw-reason'),
              controller: controller,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'mis. Sudah diterima di tempat lain',
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Alasan wajib diisi' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('withdraw-next'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(ctx).pop(controller.text.trim());
            }
          },
          child: const Text('Lanjut'),
        ),
      ],
    ),
  );
  if (reason == null || reason.isEmpty || !context.mounted) return;
  final confirmed = await showMascotFinalCheck(
    context: context,
    title: 'Yakin nih tarik kembali?',
    message:
        'Lamaran "${application.job.title}" di ${application.job.company} akan dibatalkan dan alasanmu diteruskan ke admin.',
    checkLabel: 'Saya yakin ingin membatalkan lamaran ini.',
    confirmLabel: 'Tarik kembali',
    destructive: true,
    checkKey: const Key('withdraw-confirm-check'),
    confirmKey: const Key('withdraw-confirm'),
  );
  if (!confirmed || !context.mounted) return;
  final ok = await PortalScope.read(
    context,
  ).withdrawApplication(application.job.id, reason);
  if (!context.mounted) return;
  showPortalSnackBar(
    context,
    ok
        ? 'Lamaran berhasil ditarik kembali. Alasan diteruskan ke admin.'
        : 'Lamaran sudah melewati batas 24 jam.',
  );
}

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
                      const MascotSprite(
                        action: MascotAction.janganBersedih,
                        size: 76,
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
    final lowerStatus = application.status.toLowerCase();
    final isRejected = lowerStatus == 'ditolak';
    final isAccepted = lowerStatus == 'diterima';
    final isInterview = application.stepIndex >= 2;
    final pillBg = isRejected
        ? AppColors.dangerSoft
        : (isAccepted || isInterview)
        ? AppColors.emeraldSoft
        : AppColors.amberSoft;
    final pillFg = isRejected
        ? AppColors.danger
        : (isAccepted || isInterview)
        ? AppColors.emerald
        : AppColors.amber;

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
            if (isRejected) ...[
              const SizedBox(height: 12),
              const MascotStatusBanner(
                action: MascotAction.janganBersedih,
                title: 'Jangan bersedih, tetap semangat!',
                subtitle:
                    'Masih banyak peluang karier resmi lainnya yang menunggu kamu.',
                mascotSize: 44,
              ),
            ] else if (isAccepted) ...[
              const SizedBox(height: 12),
              const MascotStatusBanner(
                action: MascotAction.horay,
                title: 'Horay! Lamaran diterima!',
                subtitle:
                    'Selamat atas pencapaianmu, siapkan langkah terbaik berikutnya.',
                mascotSize: 44,
                backgroundColor: AppColors.emeraldSoft,
                borderColor: Color(0xFFA7F3D0),
              ),
            ],
            if (application.stepIndex < 3) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (application.appliedAtMs == 0 ||
                      DateTime.now().millisecondsSinceEpoch -
                              application.appliedAtMs <
                          const Duration(hours: 24).inMilliseconds)
                    OutlinedButton.icon(
                      onPressed: () => _confirmWithdraw(context, application),
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: const Text('Tarik kembali'),
                    ),
                  if (application.stepIndex == 1)
                    FilledButton.icon(
                      onPressed: () async {
                        final ok = await showMascotTwoStepConfirm(
                          context: context,
                          title: 'Masuk tahap wawancara?',
                          message:
                              'Status lamaran "${application.job.title}" akan diperbarui ke tahap Wawancara.',
                          confirmQuestion: 'Yakin nih lanjut ke Wawancara?',
                          checkLabel:
                              'Saya yakin sudah mendapat jadwal wawancara.',
                          confirmLabel: 'Ya, Tandai Wawancara',
                        );
                        if (!ok || !context.mounted) return;
                        await PortalScope.read(
                          context,
                        ).updateMyApplicationStatus(
                          application.job.id,
                          'Wawancara',
                        );
                        if (context.mounted) {
                          showPortalSnackBar(
                            context,
                            'Status wawancara berhasil diperbarui!',
                            mascot: MascotAction.horay,
                          );
                        }
                      },
                      icon: const Icon(Icons.event_available_rounded, size: 16),
                      label: const Text('Masuk wawancara'),
                    ),
                  if (application.stepIndex == 2) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        final ok = await showMascotTwoStepConfirm(
                          context: context,
                          title: 'Tandai lamaran diterima?',
                          message:
                              'Status lamaran "${application.job.title}" akan diperbarui menjadi Diterima.',
                          confirmQuestion: 'Yakin nih sudah Diterima?',
                          checkLabel:
                              'Saya yakin sudah menerima hasil kelulusan/penawaran.',
                          confirmLabel: 'Ya, Sudah Diterima',
                          step1Action: MascotAction.horay,
                        );
                        if (!ok || !context.mounted) return;
                        await PortalScope.read(
                          context,
                        ).updateMyApplicationStatus(
                          application.job.id,
                          'Diterima',
                        );
                        if (context.mounted) {
                          showPortalSnackBar(
                            context,
                            'Horay! Status diterima berhasil disimpan!',
                            mascot: MascotAction.horay,
                          );
                        }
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
