import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Kelola postingan anggota. Admin juga melihat postingan yang dilaporkan
/// anggota di bagian atas (staff tidak melihat laporan).
class AdminPostsTab extends StatelessWidget {
  const AdminPostsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final reported = store.pendingReportsByPost;
    final posts = store.posts;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 820,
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
                  Expanded(child: Text('Postingan', style: headingStyle(24))),
                  FilledButton.icon(
                    onPressed: () => openCreateAnnouncement(context),
                    icon: const Icon(Icons.campaign_rounded, size: 18),
                    label: const Text('Pengumuman'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Pantau postingan anggota di Beranda. Hapus lewat menu ⋯ bila '
                'tidak relevan; penulis akan diberi notifikasi.',
                style: bodyMutedStyle(size: 13),
              ),
              if (reported.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'Postingan dilaporkan (${reported.length})',
                  style: headingStyle(16),
                ),
                const SizedBox(height: 10),
                for (final entry in reported.entries)
                  if (store.findPost(entry.key) case final post?) ...[
                    _ReportedPost(post: post, reports: entry.value),
                    const SizedBox(height: 14),
                  ],
              ],
              const SizedBox(height: 18),
              Text('Semua postingan', style: headingStyle(16)),
              const SizedBox(height: 10),
              if (posts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: portalCardDecoration(),
                  child: Center(
                    child: Text(
                      'Belum ada postingan dari anggota.',
                      style: bodyMutedStyle(size: 13),
                    ),
                  ),
                )
              else
                for (final post in posts) ...[
                  FeedPostCard(key: ValueKey(post.id), post: post),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ReportedPost extends StatelessWidget {
  const _ReportedPost({required this.post, required this.reports});

  final FeedPost post;
  final List<PostReport> reports;

  Future<void> _delete(BuildContext context, PortalStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: MascotDialogTitle(
          title: 'Hapus postingan?',
          subtitle: MascotAction.yakin.caption,
        ),
        content: Text(
          'Postingan ${post.authorName} akan dihapus dan penulis diberi '
          'notifikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    store.deletePost(post.id);
    showPortalSnackBar(context, 'Postingan dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.read(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brandBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: const BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppRadius.card),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${reports.length} laporan',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
                const SizedBox(height: 4),
                for (final r in reports)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '• ${r.reason}${r.note.isEmpty ? '' : ': ${r.note}'} '
                      '(${r.reporterName}, ${r.createdAgo})',
                      style: bodyMutedStyle(size: 12.5),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: FeedPostCard(
              key: ValueKey('reported-${post.id}'),
              post: post,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: Key('report-dismiss-${post.id}'),
                  onPressed: () {
                    store.dismissReports(post.id);
                    showPortalSnackBar(
                      context,
                      'Laporan diabaikan, postingan tetap tayang.',
                    );
                  },
                  child: const Text('Abaikan laporan'),
                ),
                FilledButton(
                  key: Key('report-delete-${post.id}'),
                  onPressed: () => _delete(context, store),
                  child: const Text('Hapus postingan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
