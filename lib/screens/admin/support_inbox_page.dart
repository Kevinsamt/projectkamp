import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/support_chat_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Kotak masuk chat terpisah untuk Staff ([SupportChannel.staff]) atau
/// Admin ([SupportChannel.admin]).
class SupportInboxPage extends StatelessWidget {
  const SupportInboxPage({
    required this.channel,
    this.showAppBar = true,
    super.key,
  });

  final SupportChannel channel;
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.of(context);
    final threads = store.supportThreadsFor(channel);
    final isStaff = channel == SupportChannel.staff;
    final accent = isStaff ? AppColors.teal : AppColors.blue;

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text(
          isStaff ? 'Panel Staff PAMAS' : 'Inbox Chat Admin',
          style: palette.headingStyle(22),
        ),
        const SizedBox(height: 4),
        Text(
          isStaff
              ? 'Daftar percakapan anggota khusus saluran Staff (terpisah dari Admin).'
              : 'Daftar percakapan anggota khusus saluran Admin (terpisah dari Staff).',
          style: palette.bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 16),
        if (threads.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              'Belum ada pesan masuk pada saluran ${channel.roleTitle}.',
              textAlign: TextAlign.center,
              style: palette.bodyMutedStyle(size: 13),
            ),
          )
        else
          for (final t in threads)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: palette.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: palette.border),
                ),
                child: ListTile(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SupportChatPage(
                        channel: channel,
                        targetUserId: t.userId,
                        asTeamMember: true,
                      ),
                    ),
                  ),
                  leading: InitialsAvatar(name: t.userName),
                  title: Text(
                    t.userName,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    t.lastMessage.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: palette.bodyMutedStyle(size: 12),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        t.lastMessage.timestampLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: palette.textMuted,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );

    if (!showAppBar) return body;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(channel.title, style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: body,
    );
  }
}

/// Shell khusus untuk akun Staff PAMAS saat login: langsung menampilkan
/// kotak masuk chat Staff (terpisah dari panel & chat Admin).
class StaffShell extends StatelessWidget {
  const StaffShell({required this.onLogout, super.key});

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PortalTopBar(
              initials: store.currentUser?.initials ?? 'ST',
              onAvatarTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Keluar dari panel Staff?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Keluar'),
                      ),
                    ],
                  ),
                );
                if (ok == true) onLogout();
              },
            ),
            const Expanded(
              child: SupportInboxPage(
                channel: SupportChannel.staff,
                showAppBar: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
