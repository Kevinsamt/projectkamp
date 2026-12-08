import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_navigation.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Halaman daftar lowongan yang disimpan pengguna.
class SavedJobsPage extends StatelessWidget {
  const SavedJobsPage({super.key});

  Future<void> _applyJob(BuildContext context, JobItem job) async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Masuk dulu untuk mengirim lamaran ke ${job.company}.',
    );
    if (!ok || !context.mounted) return;
    if (PortalScope.read(context).applyJob(job)) {
      showPortalSnackBar(
        context,
        'Lamaran untuk ${job.title} berhasil dikirim.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.of(context);
    final saved = store.savedJobs;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Lowongan Tersimpan', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          if (saved.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.bookmark_border_rounded,
                    size: 40,
                    color: palette.textMuted,
                  ),
                  const SizedBox(height: 10),
                  Text('Belum ada lowongan tersimpan', style: palette.headingStyle(16)),
                  const SizedBox(height: 6),
                  Text(
                    'Ketuk ikon bookmark pada kartu lowongan untuk menyimpannya di sini.',
                    textAlign: TextAlign.center,
                    style: palette.bodyMutedStyle(size: 12.5),
                  ),
                ],
              ),
            )
          else
            for (final job in saved) ...[
              JobOpportunityCard(
                job: job,
                isSaved: true,
                onToggleSave: () => store.toggleSave(job.id),
                onCompanyTap: () => openCompanyDetailPage(
                  context: context,
                  companyId: job.companyId,
                  allJobs: store.approvedJobs,
                  savedJobIds: store.savedJobIds,
                  appliedJobIds: store.appliedJobIds,
                  onToggleSave: store.toggleSave,
                  onApplyJob: (j) => _applyJob(context, j),
                ),
                onTap: () => openJobDetailPage(
                  context: context,
                  job: job,
                  savedJobIds: store.savedJobIds,
                  appliedJobIds: store.appliedJobIds,
                  onToggleSave: store.toggleSave,
                  onApplyJob: (j) => _applyJob(context, j),
                ),
              ),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}
