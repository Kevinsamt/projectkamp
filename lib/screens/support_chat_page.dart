import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/chat_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Chat Customer Service milik anggota dengan staff PAMAS.
///
/// Anggota bebas memulai chat kapan saja. Bila staff yang mengajukan duluan,
/// muncul permintaan yang harus disetujui (ACC) sebelum percakapan terbuka.
class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key});

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  final _scroll = ScrollController();
  bool _respondingConsent = false;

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

  Future<void> _respondConsent(bool accept) async {
    setState(() => _respondingConsent = true);
    final store = PortalScope.read(context);
    final res = await store.respondToChatRequest(accept);
    if (!mounted) return;
    setState(() => _respondingConsent = false);
    if (res.ok) {
      showPortalSnackBar(
        context,
        accept
            ? 'Permintaan chat disetujui. Silakan mulai percakapan.'
            : 'Permintaan chat ditolak.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final me = store.currentUser;
    final chat = store.myChat;
    final pending = chat?.awaitingUserConsent ?? false;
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
          if (pending) _consentBanner(chat!),
          Expanded(
            child: ChatMessageList(
              controller: _scroll,
              messages: chat?.messages ?? const [],
              isMine: (m) => !m.fromStaff,
              emptyHint: pending
                  ? 'Staff ingin menghubungi Anda. Setujui dulu untuk '
                        'memulai percakapan.'
                  : 'Ada pertanyaan atau butuh bantuan? Kirim pesan ke staff '
                        'PAMAS di bawah ini.',
            ),
          ),
          if (rejected)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Text(
                'Anda menolak permintaan staff. Mengirim pesan akan membuka '
                'kembali percakapan.',
                style: bodyMutedStyle(size: 12),
              ),
            ),
          ChatComposer(
            // Anggota selalu boleh mengirim (membuka/menyetujui percakapan).
            enabled: me != null && me.canParticipate,
            confirmBeforeSend: true,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _consentBanner(ChatThread chat) {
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
                  'Staff PAMAS ingin menghubungi Anda',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
              ),
            ],
          ),
          if (chat.requestReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '"${chat.requestReason}"',
              style: bodyMutedStyle(size: 12.5),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('chat-consent-accept'),
                  onPressed: _respondingConsent
                      ? null
                      : () => _respondConsent(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                  ),
                  child: const Text('Setujui'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  key: const Key('chat-consent-reject'),
                  onPressed: _respondingConsent
                      ? null
                      : () => _respondConsent(false),
                  child: const Text('Tolak'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
