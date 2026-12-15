import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/member_search_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/chat_message_actions.dart';
import 'package:sambung_app/widgets/chat_widgets.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Inbox Customer Service untuk staff/admin: daftar percakapan anggota.
class AdminChatTab extends StatefulWidget {
  const AdminChatTab({super.key});

  @override
  State<AdminChatTab> createState() => _AdminChatTabState();
}

class _AdminChatTabState extends State<AdminChatTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PortalScope.read(context).refreshPortalFromServer();
    });
  }

  String _statusLabel(ChatThread c) => switch (c.status) {
    ChatThreadStatus.open => 'Aktif',
    ChatThreadStatus.pending => 'Perlu Anda terima',
    ChatThreadStatus.rejected => 'Ditolak',
  };

  Color _statusColor(ChatThread c) => switch (c.status) {
    ChatThreadStatus.open => AppColors.emerald,
    ChatThreadStatus.pending => AppColors.amber,
    ChatThreadStatus.rejected => AppColors.danger,
  };

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final threads = store.staffChatThreads;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: threads.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Belum ada percakapan Customer Service.\nAnggota akan muncul '
                  'di sini saat mereka memulai chat ke CS.',
                  textAlign: TextAlign.center,
                  style: bodyMutedStyle(size: 13),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
              itemCount: threads.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final c = threads[i];
                final last = c.lastMessage;
                return InkWell(
                  key: Key('chat-thread-${c.userId}'),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => StaffChatDetailPage(userId: c.userId),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        InitialsAvatar(name: c.userName, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      c.userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (c.unreadForStaff > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: AppColors.brand,
                                        shape: BoxShape.rectangle,
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(10),
                                        ),
                                      ),
                                      child: Text(
                                        '${c.unreadForStaff}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                last?.text ??
                                    (c.awaitingStaffConsent
                                        ? 'Permintaan chat baru…'
                                        : 'Belum ada pesan'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: bodyMutedStyle(size: 12.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _statusLabel(c),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _statusColor(c),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Detail percakapan satu anggota (sisi staff).
class StaffChatDetailPage extends StatefulWidget {
  const StaffChatDetailPage({required this.userId, super.key});

  final String userId;

  @override
  State<StaffChatDetailPage> createState() => _StaffChatDetailPageState();
}

class _StaffChatDetailPageState extends State<StaffChatDetailPage> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final store = PortalScope.read(context);
      await store.refreshPortalFromServer();
      if (!mounted) return;
      store.markChatRead(userId: widget.userId);
      _jumpToBottom();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send(String text) async {
    final store = PortalScope.read(context);
    final res = await store.sendChatToUser(widget.userId, text);
    if (!mounted) return;
    if (!res.ok) {
      showPortalSnackBar(
        context,
        res.error == 'awaiting_consent'
            ? 'Anggota belum menyetujui permintaan chat.'
            : 'Gagal mengirim pesan.',
      );
      return;
    }
    store.markChatRead(userId: widget.userId);
    _jumpToBottom();
  }

  Future<void> _respond(bool accept) async {
    final store = PortalScope.read(context);
    final res = await store.respondToChatRequest(widget.userId, accept);
    if (!mounted) return;
    showPortalSnackBar(
      context,
      res.ok
          ? (accept
                ? 'Percakapan diterima. Silakan balas anggota.'
                : 'Percakapan ditolak.')
          : 'Gagal memproses permintaan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final me = store.currentUser;
    final chat = store.chatForUser(widget.userId);
    final open = chat?.status == ChatThreadStatus.open;
    final pending = chat?.awaitingStaffConsent ?? false;
    final rejected = chat?.status == ChatThreadStatus.rejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: InkWell(
          onTap: () => openMemberProfile(context, widget.userId),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  chat?.userName ?? 'Percakapan',
                  overflow: TextOverflow.ellipsis,
                  style: headingStyle(17),
                ),
              ),
              const SizedBox(width: 3),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Informasi anggota',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => openMemberProfile(context, widget.userId),
          ),
        ],
      ),
      body: Column(
        children: [
          if (pending) _consentBanner(),
          if (rejected)
            _infoBanner(
              icon: Icons.block_rounded,
              color: AppColors.danger,
              text:
                  'Anda menolak percakapan ini. Bila anggota mengirim pesan '
                  'lagi, permintaan akan muncul kembali.',
            ),
          Expanded(
            child: ChatMessageList(
              controller: _scroll,
              messages: chat?.messages ?? const [],
              isMine: (m) => m.fromStaff,
              emptyHint: pending
                  ? 'Terima percakapan untuk mulai membalas.'
                  : 'Belum ada pesan.',
              canManage: (_) => me?.canModerate ?? false,
              onEdit: (m) => editChatMessageFlow(context, widget.userId, m),
              onDelete: (m) => deleteChatMessageFlow(context, widget.userId, m),
            ),
          ),
          ChatComposer(
            enabled: open && (me?.canModerate ?? false),
            confirmBeforeSend: true,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _consentBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brandBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.support_agent_rounded,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Anggota ingin menghubungi Customer Service',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Terima untuk membalas, atau tolak bila tidak dapat dilayani.',
            style: bodyMutedStyle(size: 12.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('chat-accept'),
                  onPressed: () => _respond(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                  ),
                  child: const Text('Terima'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  key: const Key('chat-reject'),
                  onPressed: () => _respond(false),
                  child: const Text('Tolak'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoBanner({
    required IconData icon,
    required Color color,
    required String text,
    Widget? action,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: bodyMutedStyle(size: 12.5))),
          ?action,
        ],
      ),
    );
  }
}

