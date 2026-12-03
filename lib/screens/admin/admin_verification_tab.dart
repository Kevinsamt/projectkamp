import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/moderation_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Antrean lowongan yang diajukan anggota. Lowongan baru tayang setelah
/// disetujui di sini.
class AdminVerificationTab extends StatelessWidget {
  const AdminVerificationTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final pending = store.pendingJobs;
    final rejected = store.allJobs
        .where((j) => j.status == JobStatus.rejected)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text('Verifikasi Lowongan', style: headingStyle(24)),
        const SizedBox(height: 4),
        Text(
          'Lowongan dari anggota tidak tayang sebelum disetujui admin.',
          style: bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 16),
        if (pending.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.task_alt_rounded,
                  size: 34,
                  color: AppColors.emerald,
                ),
                const SizedBox(height: 8),
                Text('Antrean kosong', style: headingStyle(15)),
                const SizedBox(height: 4),
                Text(
                  'Semua pengajuan lowongan sudah diproses.',
                  style: bodyMutedStyle(size: 12.5),
                ),
              ],
            ),
          )
        else
          for (final job in pending) ...[
            ModerationJobCard(
              job: job,
              showSubmitter: true,
              onTap: () => showJobPreviewSheet(context, job),
              actions: [
                OutlinedButton(
                  onPressed: () => _reject(context, store, job),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFECACA)),
                  ),
                  child: const Text('Tolak'),
                ),
                FilledButton(
                  onPressed: () {
                    store.approveJob(job.id);
                    showPortalSnackBar(
                      context,
                      '"${job.title}" disetujui dan kini tayang.',
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                  ),
                  child: const Text('Setujui'),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        if (rejected.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Riwayat ditolak', style: headingStyle(15)),
          const SizedBox(height: 10),
          for (final job in rejected) ...[
            ModerationJobCard(
              job: job,
              showSubmitter: true,
              onTap: () => showJobPreviewSheet(context, job),
              actions: [
                TextButton(
                  onPressed: () => store.approveJob(job.id),
                  child: const Text('Setujui ulang'),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }

  Future<void> _reject(
    BuildContext context,
    PortalStore store,
    JobItem job,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (reason == null || !context.mounted) return;
    store.rejectJob(job.id, reason);
    showPortalSnackBar(context, '"${job.title}" ditolak.');
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tolak lowongan'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        decoration: InputDecoration(
          hintText: 'Alasan penolakan (dikirim ke pengaju)',
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final reason = _controller.text.trim();
            if (reason.isEmpty) {
              setState(() => _error = 'Alasan wajib diisi');
              return;
            }
            Navigator.pop(context, reason);
          },
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
          ),
          child: const Text('Tolak'),
        ),
      ],
    );
  }
}
