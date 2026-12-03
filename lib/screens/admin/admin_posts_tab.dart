import 'package:flutter/material.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';

/// Moderasi feed Beranda: admin membuat pengumuman dan menghapus postingan
/// yang melanggar (lewat menu ⋯ di tiap kartu).
class AdminPostsTab extends StatelessWidget {
  const AdminPostsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final posts = PortalScope.of(context).posts;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Row(
          children: [
            Expanded(child: Text('Postingan', style: headingStyle(24))),
            FilledButton.icon(
              onPressed: () => openCreateAnnouncement(context),
              icon: const Icon(Icons.campaign_rounded, size: 18),
              label: const Text('Pengumuman'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Pantau postingan anggota di Beranda. Hapus lewat menu ⋯ bila '
          'tidak relevan; penulis akan diberi notifikasi.',
          style: bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 14),
        for (final post in posts) ...[
          FeedPostCard(key: ValueKey(post.id), post: post),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
