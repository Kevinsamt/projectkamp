import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/job_form_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/moderation_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Admin memposting lowongan — langsung tayang karena admin adalah verifikator.
Future<void> openAdminPostJob(BuildContext context) async {
  final store = PortalScope.read(context);
  final draft = await Navigator.of(context).push<JobDraft>(
    MaterialPageRoute(builder: (_) => const JobFormPage(isAdmin: true)),
  );
  if (draft == null || !context.mounted) return;
  store.submitJob(draft);
  showPortalSnackBar(context, 'Lowongan "${draft.title.trim()}" tayang.');
}

/// Kelola semua lowongan: posting, edit, hapus.
class AdminJobsTab extends StatefulWidget {
  const AdminJobsTab({super.key});

  @override
  State<AdminJobsTab> createState() => _AdminJobsTabState();
}

class _AdminJobsTabState extends State<AdminJobsTab> {
  JobStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final jobs = store.allJobs
        .where((j) => _filter == null || j.status == _filter)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Row(
          children: [
            Expanded(child: Text('Kelola Lowongan', style: headingStyle(24))),
            FilledButton.icon(
              onPressed: () => openAdminPostJob(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Posting'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final option in <JobStatus?>[null, ...JobStatus.values])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(option?.label ?? 'Semua'),
                    selected: _filter == option,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = option),
                  ),
                ),
            ],
          ),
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
        for (final job in jobs) ...[
          ModerationJobCard(
            job: job,
            showSubmitter: true,
            onTap: () => showJobPreviewSheet(context, job),
            actions: [
              IconButton(
                tooltip: 'Hapus',
                onPressed: () => _delete(context, store, job),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFDC2626),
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
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    PortalStore store,
    JobItem job,
  ) async {
    final updated = await Navigator.of(context).push<JobItem>(
      MaterialPageRoute(
        builder: (_) => JobFormPage(isAdmin: true, initial: job),
      ),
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
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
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
