import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Row(
          children: [
            Expanded(child: Text('Kelola Lowongan', style: headingStyle(24))),
            FilledButton.icon(
              onPressed: () => openAdminPostJob(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Unggah'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${jobs.length} lowongan resmi dari admin PAMAS.',
          style: bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 14),
        if (jobs.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Tidak ada lowongan.',
                style: bodyMutedStyle(size: 13),
              ),
            ),
          ),
        // Dikelompokkan per perusahaan: satu perusahaan boleh punya banyak
        // posisi, masing-masing tercatat terpisah.
        for (final group in _groupByCompany(jobs)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${group.$1} · ${group.$3.length} posisi',
                    style: headingStyle(15),
                  ),
                ),
                if (group.$2.isNotEmpty)
                  TextButton.icon(
                    onPressed: () =>
                        openAdminPostJob(context, companyId: group.$2),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah posisi'),
                  ),
              ],
            ),
          ),
          for (final job in group.$3) ...[
            AdminJobCard(
              job: job,
              onTap: () => showJobPreviewSheet(context, job),
              actions: [
                IconButton(
                  tooltip: 'Hapus',
                  onPressed: () => _delete(context, store, job),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _edit(context, store, job),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 6),
        ],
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
