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
            _StageStepper(application: application),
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
            if (!application.isFinal) ...[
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
                  if (application.stepIndex >= 2)
                    FilledButton.icon(
                      key: Key('application-accepted-${application.job.id}'),
                      onPressed: () =>
                          _confirmOutcome(context, application, accepted: true),
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 16,
                      ),
                      label: const Text('Diterima'),
                    ),
                  OutlinedButton.icon(
                    key: Key('application-rejected-${application.job.id}'),
                    onPressed: () =>
                        _confirmOutcome(context, application, accepted: false),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Tidak diterima'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Simpan tahap/hasil lamaran yang dikonfirmasi pelamar, lalu beri kabar.
Future<void> _saveApplicationStatus(
  BuildContext context,
  ApplicationItem application,
  String status, {
  required String success,
}) async {
  final error = await PortalScope.read(
    context,
  ).updateMyApplicationStatus(application.job.id, status);
  if (!context.mounted) return;
  showPortalSnackBar(
    context,
    error ?? success,
    mascot: error == null ? MascotAction.horay : null,
  );
}

/// Teks konfirmasi tiap tahap: (judul, pesan, centang).
(String, String, String) _stageCopy(
  String stage,
  String jobTitle,
) => switch (stage) {
  'Review HR' => (
    'Lamaran sedang direview HR?',
    'Tandai bila perusahaan sudah mengabarkan berkasmu untuk "$jobTitle" sedang direview.',
    'Saya yakin perusahaan sudah memproses lamaran saya.',
  ),
  'Wawancara' => (
    'Masuk tahap wawancara?',
    'Status lamaran "$jobTitle" akan diperbarui ke tahap Wawancara.',
    'Saya yakin sudah mendapat jadwal wawancara.',
  ),
  _ => (
    'Sudah dapat penawaran kerja?',
    'Status lamaran "$jobTitle" akan diperbarui ke tahap Penawaran.',
    'Saya yakin sudah menerima penawaran (offering) dari perusahaan.',
  ),
};

Future<void> _confirmStage(
  BuildContext context,
  ApplicationItem application,
  String stage,
) async {
  final (title, message, check) = _stageCopy(stage, application.job.title);
  final ok = await showMascotTwoStepConfirm(
    context: context,
    title: title,
    message: message,
    confirmQuestion: 'Yakin nih lanjut ke $stage?',
    checkLabel: check,
    confirmLabel: 'Ya, Tandai $stage',
  );
  if (!ok || !context.mounted) return;
  await _saveApplicationStatus(
    context,
    application,
    stage,
    success: 'Tahap lamaran diperbarui: $stage.',
  );
}

Future<void> _confirmOutcome(
  BuildContext context,
  ApplicationItem application, {
  required bool accepted,
}) async {
  final ok = await showMascotTwoStepConfirm(
    context: context,
    title: accepted ? 'Tandai lamaran diterima?' : 'Tandai tidak diterima?',
    message: accepted
        ? 'Status lamaran "${application.job.title}" akan diperbarui menjadi Diterima.'
        : 'Lamaran "${application.job.title}" akan ditandai tidak diterima. '
              'Tahapnya tidak bisa diubah lagi setelah ini.',
    confirmQuestion: accepted
        ? 'Yakin nih sudah Diterima?'
        : 'Yakin lamaran ini tidak diterima?',
    checkLabel: accepted
        ? 'Saya yakin sudah menerima hasil kelulusan/penawaran.'
        : 'Saya yakin perusahaan sudah memberi kabar hasilnya.',
    confirmLabel: accepted ? 'Ya, Sudah Diterima' : 'Ya, Tidak Diterima',
    step1Action: accepted ? MascotAction.horay : MascotAction.yakin,
    destructive: !accepted,
  );
  if (!ok || !context.mounted) return;
  await _saveApplicationStatus(
    context,
    application,
    accepted ? 'Diterima' : 'Tidak diterima',
    success: accepted
        ? 'Horay! Status diterima berhasil disimpan!'
        : 'Hasil lamaran disimpan. Tetap semangat!',
  );
}

/// Empat tahap lamaran sebagai tombol: pelamar sendiri yang menandai tahap
/// yang sudah dicapai (perusahaan berkomunikasi langsung dengan pelamar).
class _StageStepper extends StatelessWidget {
  const _StageStepper({required this.application});

  final ApplicationItem application;

  @override
  Widget build(BuildContext context) {
    final step = application.stepIndex;
    final editable = !application.isFinal;
    Widget button(int i, {required bool showBar}) => _StageButton(
      key: Key('application-stage-${application.job.id}-$i'),
      label: applicationStages[i],
      reached: i <= step,
      current: i == step,
      showBar: showBar,
      onTap: editable && i > step
          ? () => _confirmStage(context, application, applicationStages[i])
          : null,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Layar lebar: tiap tombol tepat di bawah bilah tahapnya. Layar HP:
        // bilah tetap 4 segmen, tombol dibungkus ke bawah agar label utuh.
        final wide = constraints.maxWidth >= 440;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < applicationStages.length; i++) ...[
                  Expanded(
                    child: wide
                        ? button(i, showBar: true)
                        : _StageBar(reached: i <= step),
                  ),
                  if (i < applicationStages.length - 1)
                    const SizedBox(width: 6),
                ],
              ],
            ),
            if (!wide) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < applicationStages.length; i++)
                    button(i, showBar: false),
                ],
              ),
            ],
            if (editable) ...[
              const SizedBox(height: 8),
              Text(
                'Ketuk tahap berikutnya saat perusahaan mengabarimu.',
                style: bodyMutedStyle(size: 11.5),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _StageBar extends StatelessWidget {
  const _StageBar({required this.reached});

  final bool reached;

  @override
  Widget build(BuildContext context) => Container(
    height: 5,
    decoration: BoxDecoration(
      color: reached ? AppColors.accent : AppColors.tagBg,
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class _StageButton extends StatelessWidget {
  const _StageButton({
    required this.label,
    required this.reached,
    required this.current,
    required this.onTap,
    this.showBar = true,
    super.key,
  });

  final String label;
  final bool reached;
  final bool current;
  final bool showBar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null;
    final Widget chip;
    if (reached) {
      chip = Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: showBar ? MainAxisSize.max : MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 14,
              color: AppColors.accent,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      chip = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: tappable ? AppColors.brandBorder : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.radio_button_unchecked_rounded,
                  size: 13,
                  color: tappable ? AppColors.brand : AppColors.textMuted,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: tappable ? AppColors.brand : AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!showBar) return chip;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StageBar(reached: reached),
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerLeft, child: chip),
      ],
    );
  }
}
