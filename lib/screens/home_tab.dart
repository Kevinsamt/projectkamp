import 'package:flutter/material.dart';
import 'package:sambung_app/screens/member_search_page.dart';
import 'package:sambung_app/screens/notifications_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Beranda: feed postingan anggota PAMAS (gaya LinkedIn). Lowongan kerja ada
/// di tab Lowongan.
class HomeTab extends StatelessWidget {
  const HomeTab({required this.onNavigateTab, super.key});

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final posts = store.posts;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalTopBar(
          onNotificationsTap: () => openNotificationsPage(
            context,
            onOpenProfile: () => onNavigateTab(4),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MemberSearchBar(),
              const SizedBox(height: 12),
              _Composer(onJobsTap: () => onNavigateTab(1)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text('Kabar Pasukan', style: headingStyle(17)),
                  const Spacer(),
                  Text(
                    '${posts.length} postingan',
                    style: bodyMutedStyle(size: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (posts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'Belum ada postingan. Mulai berbagi cerita pertamamu!',
                    textAlign: TextAlign.center,
                    style: bodyMutedStyle(size: 13),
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

class _Composer extends StatelessWidget {
  const _Composer({required this.onJobsTap});

  final VoidCallback onJobsTap;

  @override
  Widget build(BuildContext context) {
    final user = PortalScope.of(context).currentUser;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (user != null)
                InitialsAvatar(name: user.name)
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: AppColors.tagBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: AppColors.textMuted,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => openCreatePost(context),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border, width: 1.3),
                    ),
                    child: Text(
                      user == null
                          ? 'Masuk untuk mulai posting'
                          : 'Mulai posting, ${user.name.split(' ').first}...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => openCreatePost(context),
                  icon: const Icon(
                    Icons.edit_note_rounded,
                    color: AppColors.teal,
                  ),
                  label: const Text('Tulis'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: onJobsTap,
                  icon: const Icon(
                    Icons.work_outline_rounded,
                    color: AppColors.blue,
                  ),
                  label: const Text('Cari loker'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
