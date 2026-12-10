import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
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
    ChatThreadStatus.pending => 'Menunggu persetujuan',
    ChatThreadStatus.rejected => 'Ditolak anggota',
  };

  Color _statusColor(ChatThread c) => switch (c.status) {
    ChatThreadStatus.open => AppColors.emerald,
    ChatThreadStatus.pending => AppColors.amber,
    ChatThreadStatus.rejected => AppColors.danger,
  };

  Future<void> _startNewChat() async {
    final store = PortalScope.read(context);
    final members = store.users
        .where((u) => u.role == UserRole.anggota)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final picked = await showModalBottomSheet<PortalUser>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _PickMemberSheet(members: members),
    );
    if (picked == null || !mounted) return;
    final reason = await _askReason(picked.name);
    if (reason == null || !mounted) return;
    final res = await store.requestChatWithUser(picked.id, reason);
    if (!mounted) return;
    showPortalSnackBar(
      context,
      res.ok
          ? 'Permintaan chat dikirim ke ${picked.name}. Menunggu persetujuan.'
          : 'Gagal mengirim permintaan chat.',
    );
  }

  Future<String?> _askReason(String name) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Hubungi $name', style: headingStyle(17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Anggota harus menyetujui permintaan sebelum chat dimulai. '
              'Tulis alasan singkat (opsional).',
              style: bodyMutedStyle(size: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('chat-request-reason'),
              controller: controller,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'mis. Verifikasi data keanggotaan',
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Kirim permintaan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final threads = store.staffChatThreads;
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startNewChat,
        backgroundColor: AppColors.brand,
        icon: const Icon(Icons.add_comment_rounded),
        label: const Text('Mulai chat'),
      ),
      body: threads.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Belum ada percakapan Customer Service.\nAnggota dapat '
                  'memulai chat, atau Anda bisa "Mulai chat" ke anggota.',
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
                                    (c.awaitingUserConsent
                                        ? 'Menunggu anggota menyetujui…'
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

  Future<void> _reRequest(PortalStore store, ChatThread chat) async {
    final res = await store.requestChatWithUser(widget.userId, '');
    if (!mounted) return;
    showPortalSnackBar(
      context,
      res.ok ? 'Permintaan chat dikirim ulang.' : 'Gagal mengirim permintaan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final me = store.currentUser;
    final chat = store.chatForUser(widget.userId);
    final open = chat?.status == ChatThreadStatus.open;
    final pending = chat?.awaitingUserConsent ?? false;
    final rejected = chat?.status == ChatThreadStatus.rejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(chat?.userName ?? 'Percakapan', style: headingStyle(17)),
      ),
      body: Column(
        children: [
          if (pending)
            _infoBanner(
              icon: Icons.hourglass_top_rounded,
              color: AppColors.amber,
              text:
                  'Menunggu anggota menyetujui permintaan chat Anda. Anda '
                  'belum bisa mengirim pesan sampai disetujui.',
            ),
          if (rejected)
            _infoBanner(
              icon: Icons.block_rounded,
              color: AppColors.danger,
              text: 'Anggota menolak permintaan chat.',
              action: TextButton(
                onPressed: () => _reRequest(store, chat!),
                child: const Text('Ajukan ulang'),
              ),
            ),
          Expanded(
            child: ChatMessageList(
              controller: _scroll,
              messages: chat?.messages ?? const [],
              isMine: (m) => m.fromStaff,
              emptyHint: pending
                  ? 'Percakapan dimulai setelah anggota menyetujui.'
                  : 'Belum ada pesan.',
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

/// Pemilih anggota untuk memulai permintaan chat (dengan pencarian).
class _PickMemberSheet extends StatefulWidget {
  const _PickMemberSheet({required this.members});

  final List<PortalUser> members;

  @override
  State<_PickMemberSheet> createState() => _PickMemberSheetState();
}

class _PickMemberSheetState extends State<_PickMemberSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.members
        : widget.members
              .where(
                (u) =>
                    u.name.toLowerCase().contains(q) ||
                    u.email.toLowerCase().contains(q),
              )
              .toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Cari anggota...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                ),
              ),
            ),
            Flexible(
              child: list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Anggota tidak ditemukan.',
                        style: bodyMutedStyle(size: 13),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final u = list[i];
                        return ListTile(
                          leading: InitialsAvatar(name: u.name, size: 38),
                          title: Text(u.name),
                          subtitle: Text(
                            u.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.of(context).pop(u),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
