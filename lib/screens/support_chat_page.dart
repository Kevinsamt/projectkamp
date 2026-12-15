import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/chat_message_actions.dart';
import 'package:sambung_app/widgets/chat_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Chat Customer Service milik anggota dengan staff PAMAS.
///
/// Anggota yang memulai chat ke CS dan bisa mengirim kapan saja. Pesan masuk
/// status "menunggu" sampai CS menerima (ACC); setelah itu CS membalas.
class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key});

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final store = PortalScope.read(context);
      await store.refreshPortalFromServer();
      if (!mounted) return;
      store.markChatRead();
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
    final res = await store.sendSupportMessage(text);
    if (!mounted) return;
    if (!res.ok) {
      showPortalSnackBar(context, 'Gagal mengirim pesan. Coba lagi.');
      return;
    }
    store.markChatRead();
    _jumpToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final me = store.currentUser;
    final chat = store.myChat;
    final waiting = chat?.awaitingStaffConsent ?? false;
    final rejected = chat?.status == ChatThreadStatus.rejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Customer Service', style: headingStyle(17)),
            Text('Staff PAMAS', style: bodyMutedStyle(size: 11.5)),
          ],
        ),
      ),
      body: Column(
        children: [
          if (waiting)
            _statusBanner(
              icon: Icons.hourglass_top_rounded,
              color: AppColors.amber,
              text:
                  'Pesan terkirim. Menunggu Customer Service menerima '
                  'percakapan untuk membalas.',
            ),
          if (rejected)
            _statusBanner(
              icon: Icons.info_outline_rounded,
              color: AppColors.danger,
              text:
                  'CS belum dapat melayani percakapan ini. Kirim pesan lagi '
                  'untuk mengajukan ulang.',
            ),
          Expanded(
            child: ChatMessageList(
              controller: _scroll,
              messages: chat?.messages ?? const [],
              isMine: (m) => !m.fromStaff,
              emptyHint:
                  'Ada pertanyaan atau butuh bantuan? Kirim pesan ke Customer '
                  'Service PAMAS di bawah ini.',
              // Anggota hanya boleh mengelola pesannya sendiri.
              canManage: (m) => me != null && m.senderId == me.id,
              onEdit: me == null
                  ? null
                  : (m) => editChatMessageFlow(context, me.id, m),
              onDelete: me == null
                  ? null
                  : (m) => deleteChatMessageFlow(context, me.id, m),
            ),
          ),
          ChatComposer(
            // Anggota selalu boleh mengirim ke CS.
            enabled: me != null && me.canParticipate,
            confirmBeforeSend: true,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _statusBanner({
    required IconData icon,
    required Color color,
    required String text,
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
        ],
      ),
    );
  }
}
