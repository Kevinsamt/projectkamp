import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/my_submissions_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';

/// Ikon lonceng di bar atas dengan badge jumlah notifikasi belum dibaca.
class NotificationBell extends StatelessWidget {
  const NotificationBell({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = PortalScope.of(context).unreadNotificationCount;
    return IconButton(
      key: const Key('notification-bell'),
      tooltip: 'Notifikasi',
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.tagBg,
        foregroundColor: AppColors.navy,
      ),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}

void openNotificationsPage(
  BuildContext context, {
  required VoidCallback onOpenProfile,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NotificationsPage(onOpenProfile: onOpenProfile),
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({required this.onOpenProfile, super.key});

  /// Dipakai tamu untuk menuju tab Profil (tempat tombol Masuk).
  final VoidCallback onOpenProfile;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  /// Notifikasi yang belum dibaca saat halaman dibuka tetap disorot,
  /// meski langsung ditandai sudah dibaca.
  Set<String> _highlighted = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = PortalScope.read(context);
      setState(() {
        _highlighted = {
          for (final n in store.myNotifications)
            if (!n.isRead) n.id,
        };
      });
      store.markAllNotificationsRead();
    });
  }

  void _open(AppNotification n) {
    if (n.postId != null) {
      showCommentsSheet(context, n.postId!);
    } else if (n.jobId != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const MySubmissionsPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    final items = store.myNotifications;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Notifikasi', style: headingStyle(18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: user == null
          ? _EmptyState(
              icon: Icons.notifications_off_outlined,
              title: 'Anda belum masuk',
              message:
                  'Masuk lewat tab Profil untuk melihat notifikasi suka, '
                  'komentar, dan status lowongan yang Anda ajukan.',
              action: FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenProfile();
                },
                style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
                child: const Text('Buka Profil'),
              ),
            )
          : items.isEmpty
          ? const _EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Belum ada notifikasi',
              message:
                  'Notifikasi muncul saat postinganmu disukai/dikomentari '
                  'atau lowongan yang kamu ajukan diverifikasi admin.',
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.divider),
              itemBuilder: (context, i) {
                final n = items[i];
                final highlighted = _highlighted.contains(n.id);
                return Material(
                  color: highlighted ? AppColors.blueSoft : Colors.transparent,
                  child: ListTile(
                    onTap: () => _open(n),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: _TypeIcon(type: n.type),
                    title: Text(
                      n.message,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        fontWeight: highlighted
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        n.createdAgo,
                        style: bodyMutedStyle(
                          size: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon({required this.type});

  final NotificationType type;

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg) = switch (type) {
      NotificationType.like => (
        Icons.thumb_up_alt_rounded,
        AppColors.blue,
        AppColors.blueSoft,
      ),
      NotificationType.comment => (
        Icons.mode_comment_rounded,
        AppColors.teal,
        AppColors.sageSoft,
      ),
      NotificationType.jobApproved => (
        Icons.check_circle_rounded,
        AppColors.emerald,
        AppColors.emeraldSoft,
      ),
      NotificationType.jobRejected => (
        Icons.cancel_rounded,
        const Color(0xFFDC2626),
        const Color(0xFFFEF2F2),
      ),
    };
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, color: color, size: 20),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(title, style: headingStyle(17)),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: bodyMutedStyle(size: 13),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}
