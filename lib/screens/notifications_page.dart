import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_chat_tab.dart';
import 'package:sambung_app/screens/support_chat_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';

/// Ikon lonceng di bar atas dengan badge jumlah notifikasi belum dibaca.
class NotificationBell extends StatelessWidget {
  const NotificationBell({
    required this.onTap,
    this.color = AppColors.textSecondary,
    super.key,
  });

  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final unread = PortalScope.of(context).unreadNotificationCount;
    return IconButton(
      key: const Key('notification-bell'),
      tooltip: 'Notifikasi',
      onPressed: onTap,
      color: color,
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: AppColors.brand,
        textColor: Colors.white,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}

void openNotificationsPage(
  BuildContext context, {
  required VoidCallback onOpenProfile,
  ValueChanged<int>? onOpenTab,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          NotificationsPage(onOpenProfile: onOpenProfile, onOpenTab: onOpenTab),
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    required this.onOpenProfile,
    this.onOpenTab,
    super.key,
  });

  /// Dipakai tamu untuk menuju tab Profil (tempat tombol Masuk).
  final VoidCallback onOpenProfile;

  /// Pindah ke tab utama (0 Beranda … 5 Profil) untuk deep-link notifikasi
  /// lamaran/lowongan/pelatihan. Null bila pemanggil tak punya taskbar.
  final ValueChanged<int>? onOpenTab;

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

  /// Deep-link: buka tujuan yang relevan dengan notifikasi.
  void _open(AppNotification n) {
    final store = PortalScope.read(context);

    // Suka / komentar → buka komentar postingan terkait.
    if (n.postId != null) {
      showCommentsSheet(context, n.postId!);
      return;
    }

    // Chat Customer Service → buka percakapannya.
    if (n.type == NotificationType.chat) {
      final isMod = store.currentUser?.canModerate ?? false;
      final target = n.chatUserId;
      if (isMod && target != null && target.isNotEmpty) {
        // Staff/admin → langsung ke percakapan anggota pengirim.
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StaffChatDetailPage(userId: target),
          ),
        );
      } else {
        // Anggota → ke halaman CS miliknya.
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SupportChatPage()),
        );
      }
      return;
    }

    // Status lamaran (moderasi dengan jobId) → tab Lamaran.
    if (n.type == NotificationType.moderation &&
        n.jobId != null &&
        widget.onOpenTab != null) {
      Navigator.of(context).pop();
      widget.onOpenTab!(2);
      return;
    }

    // Pengumuman lowongan / pelatihan baru → tab terkait.
    if (n.type == NotificationType.announcement &&
        n.jobId != null &&
        widget.onOpenTab != null) {
      final isTraining = store.trainings.any((t) => t.id == n.jobId);
      Navigator.of(context).pop();
      widget.onOpenTab!(isTraining ? 3 : 1);
      return;
    }
  }

  /// Apakah notifikasi ini menuju suatu tujuan bila diklik (untuk menampilkan
  /// penanda panah).
  bool _hasTarget(AppNotification n) {
    if (n.postId != null) return true;
    if (n.type == NotificationType.chat) return true;
    final tabTarget =
        n.type == NotificationType.moderation ||
        n.type == NotificationType.announcement;
    return tabTarget && n.jobId != null && widget.onOpenTab != null;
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
                  'Masuk lewat tab Profil untuk melihat notifikasi suka '
                  'dan komentar.',
              action: FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenProfile();
                },
                style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
                child: const Text('Buka Profil'),
              ),
            )
          : items.isEmpty
          ? const _EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Belum ada notifikasi',
              message:
                  'Notifikasi muncul saat postinganmu disukai atau '
                  'dikomentari, dan saat ada kabar soal akunmu.',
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
                    trailing: _hasTarget(n)
                        ? const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.textMuted,
                          )
                        : null,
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
        AppColors.accent,
        AppColors.brandSoft,
      ),
      NotificationType.moderation => (
        Icons.shield_outlined,
        AppColors.textSecondary,
        AppColors.tagBg,
      ),
      NotificationType.announcement => (
        Icons.campaign_rounded,
        AppColors.brand,
        AppColors.brandSoft,
      ),
      NotificationType.chat => (
        Icons.support_agent_rounded,
        AppColors.accent,
        AppColors.brandSoft,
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
