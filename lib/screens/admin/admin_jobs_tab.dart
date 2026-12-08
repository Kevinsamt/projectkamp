import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_companies_page.dart';
import 'package:sambung_app/screens/job_form_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/admin_job_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Admin mengunggah lowongan; langsung tayang sebagai lowongan resmi.
/// [companyId] memilih perusahaan di awal (tombol "Tambah posisi").
Future<void> openAdminPostJob(BuildContext context, {String? companyId}) async {
  final store = PortalScope.read(context);
  final draft = await Navigator.of(context).push<JobDraft>(
    MaterialPageRoute(builder: (_) => JobFormPage(initialCompanyId: companyId)),
  );
  if (draft == null || !context.mounted) return;
  store.postJob(draft);
  showPortalSnackBar(context, 'Lowongan "${draft.title.trim()}" tayang.');
}

/// Kelola lowongan (khusus admin): unggah, edit, hapus. Dikelompokkan per
/// perusahaan; satu perusahaan boleh punya banyak posisi.
class AdminJobsTab extends StatefulWidget {
  const AdminJobsTab({super.key});

  @override
  State<AdminJobsTab> createState() => _AdminJobsTabState();
}

class _AdminJobsTabState extends State<AdminJobsTab> {
  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final jobs = store.jobs;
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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kelola Lowongan', style: headingStyle(24)),
                        const SizedBox(height: 4),
                        Text(
                          '${jobs.length} lowongan resmi dari admin PAMAS.',
                          style: bodyMutedStyle(size: 13),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminCompaniesPage(),
                      ),
                    ),
                    icon: const Icon(Icons.business_outlined, size: 17),
                    label: const Text('Mitra PT'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => openAdminPostJob(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Unggah'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (jobs.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: portalCardDecoration(),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.work_outline_rounded,
                        size: 34,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text('Tidak ada lowongan.', style: headingStyle(15)),
                      const SizedBox(height: 4),
                      Text(
                        'Tekan "Unggah" untuk mempublikasikan lowongan resmi pertama.',
                        style: bodyMutedStyle(size: 12.5),
                      ),
                    ],
                  ),
                ),
              for (final group in _groupByCompany(jobs)) ...[
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: portalCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        color: AppColors.surfaceMuted,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${group.$1} · ${group.$3.length} posisi',
                                style: headingStyle(14.5),
                              ),
                            ),
                            if (group.$2.isNotEmpty)
                              TextButton.icon(
                                onPressed: () => openAdminPostJob(
                                  context,
                                  companyId: group.$2,
                                ),
                                icon: const Icon(Icons.add_rounded, size: 17),
                                label: const Text('Tambah posisi'),
                              ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < group.$3.length; i++) ...[
                        const Divider(height: 1, color: AppColors.divider),
                        _AdminJobRow(
                          job: group.$3[i],
                          onTap: () => showJobPreviewSheet(context, group.$3[i]),
                          onEdit: () => _edit(context, store, group.$3[i]),
                          onDelete: () => _delete(context, store, group.$3[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// (nama perusahaan, companyId, lowongan) — urut sesuai kemunculan.
  List<(String, String, List<JobItem>)> _groupByCompany(List<JobItem> jobs) {
    final groups = <String, (String, String, List<JobItem>)>{};
    for (final job in jobs) {
      final key = job.companyId.isEmpty ? 'name:${job.company}' : job.companyId;
      groups.putIfAbsent(key, () => (job.company, job.companyId, []));
      groups[key]!.$3.add(job);
    }
    return groups.values.toList();
  }

  Future<void> _edit(
    BuildContext context,
    PortalStore store,
    JobItem job,
  ) async {
    final updated = await Navigator.of(context).push<JobItem>(
      MaterialPageRoute(builder: (_) => JobFormPage(initial: job)),
    );
    if (updated == null || !context.mounted) return;
    store.updateJob(updated);
    showPortalSnackBar(context, 'Perubahan lowongan disimpan.');
  }

  Future<void> _delete(
    BuildContext context,
    PortalStore store,
    JobItem job,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus lowongan?'),
        content: Text('"${job.title}" akan dihapus dari portal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    store.deleteJob(job.id);
    showPortalSnackBar(context, 'Lowongan dihapus.');
  }
}

class _AdminJobRow extends StatelessWidget {
  const _AdminJobRow({
    required this.job,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final JobItem job;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CompanyLogoBox(
              logoText: job.logoText,
              logoSubtext: job.logoSubtext,
              logoColor: job.logoColor,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${job.location} · ${job.workType} · ${job.workMode} · ${job.postedAgo}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyMutedStyle(size: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Hapus',
              onPressed: onDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.danger,
              ),
            ),
            OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Edit'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
