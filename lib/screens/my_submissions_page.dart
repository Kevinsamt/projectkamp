import 'package:flutter/material.dart';
import 'package:sambung_app/screens/job_form_page.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/moderation_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Buka formulir pengajuan lowongan untuk anggota. Lowongan masuk antrean
/// verifikasi admin dan belum tayang.
Future<void> openSubmitJobForm(BuildContext context) async {
  final signedIn = await ensureSignedIn(
    context,
    reason: 'Masuk untuk mengajukan info lowongan.',
  );
  if (!signedIn || !context.mounted) return;
  final store = PortalScope.read(context);
  final draft = await Navigator.of(context).push<JobDraft>(
    MaterialPageRoute(builder: (_) => const JobFormPage(isAdmin: false)),
  );
  if (draft == null || !context.mounted) return;
  store.submitJob(draft);
  showPortalSnackBar(
    context,
    'Lowongan terkirim dan menunggu verifikasi admin PAMAS.',
  );
}

/// Daftar lowongan yang diajukan anggota beserta status verifikasinya.
class MySubmissionsPage extends StatelessWidget {
  const MySubmissionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final jobs = store.jobsSubmittedBy(store.currentUser?.id ?? '');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Lowongan yang Saya Ajukan', style: headingStyle(18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openSubmitJobForm(context),
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajukan Loker'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
        children: [
          Text(
            'Setiap lowongan diverifikasi admin PAMAS sebelum tampil ke '
            'anggota PAMAS.',
            style: bodyMutedStyle(size: 13),
          ),
          const SizedBox(height: 16),
          if (jobs.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.post_add_rounded,
                    size: 36,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(height: 10),
                  Text('Belum ada pengajuan', style: headingStyle(16)),
                  const SizedBox(height: 4),
                  Text(
                    'Punya info lowongan di kantor Anda? Ajukan agar bisa '
                    'dibagikan ke sesama anggota PAMAS.',
                    textAlign: TextAlign.center,
                    style: bodyMutedStyle(size: 12.5),
                  ),
                ],
              ),
            )
          else
            for (final job in jobs) ...[
              ModerationJobCard(
                job: job,
                onTap: () => showJobPreviewSheet(context, job),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}
