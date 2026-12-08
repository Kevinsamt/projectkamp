import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

class AdminApplicationsTab extends StatelessWidget {
  const AdminApplicationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final applications = store.adminApplications;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 960,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 28 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 28 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Lamaran Anggota', style: headingStyle(24)),
              const SizedBox(height: 4),
              Text(
                'Kelola hanya sampai tahap Review HR.',
                style: bodyMutedStyle(size: 13),
              ),
              const SizedBox(height: 18),
              if (applications.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: portalCardDecoration(),
                  child: Text(
                    'Belum ada lamaran masuk.',
                    textAlign: TextAlign.center,
                    style: bodyMutedStyle(size: 13),
                  ),
                )
              else
                for (final application in applications) ...[
                  _ApplicationRow(application: application),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ApplicationRow extends StatelessWidget {
  const _ApplicationRow({required this.application});

  final ApplicationItem application;

  @override
  Widget build(BuildContext context) {
    final locked = application.stepIndex >= 2;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: portalCardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(application.job.title, style: headingStyle(15)),
                const SizedBox(height: 3),
                Text(
                  '${application.job.company} · ${application.status}',
                  style: bodyMutedStyle(size: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (locked)
            const Chip(
              avatar: Icon(Icons.lock_outline_rounded, size: 16),
              label: Text('Tahap wawancara — terkunci'),
              side: BorderSide(color: AppColors.border),
              backgroundColor: AppColors.surfaceMuted,
            )
          else
            PopupMenuButton<String>(
              tooltip: 'Ubah status',
              onSelected: (status) async {
                final ok = await PortalScope.read(context)
                    .updateApplicationStatus(
                      userId: application.userId,
                      jobId: application.job.id,
                      status: status,
                    );
                if (!context.mounted) return;
                showPortalSnackBar(
                  context,
                  ok
                      ? 'Status lamaran diperbarui.'
                      : 'Lamaran gagal diperbarui.',
                );
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'Terkirim', child: Text('Terkirim')),
                PopupMenuItem(value: 'Review HR', child: Text('Review HR')),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Ubah status'),
                    SizedBox(width: 4),
                    Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
