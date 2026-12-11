import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

/// Gelembung satu pesan chat. [mine] menentukan sisi (kanan) & warna.
class ChatBubble extends StatelessWidget {
  const ChatBubble({required this.message, required this.mine, super.key});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final align = mine ? Alignment.centerRight : Alignment.centerLeft;
    final bg = mine ? AppColors.brand : AppColors.surface;
    final fg = mine ? Colors.white : AppColors.textPrimary;
    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 4),
            bottomRight: Radius.circular(mine ? 4 : 14),
          ),
          border: mine ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: TextStyle(fontSize: 14, height: 1.35, color: fg),
            ),
            const SizedBox(height: 3),
            Text(
              message.createdAgo,
              style: TextStyle(
                fontSize: 10.5,
                color: mine ? Colors.white70 : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Daftar pesan satu percakapan (auto-scroll ke bawah).
class ChatMessageList extends StatelessWidget {
  const ChatMessageList({
    required this.messages,
    required this.isMine,
    this.controller,
    this.emptyHint = 'Belum ada pesan. Mulai percakapan di bawah.',
    super.key,
  });

  final List<ChatMessage> messages;
  final bool Function(ChatMessage) isMine;
  final ScrollController? controller;
  final String emptyHint;

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            emptyHint,
            textAlign: TextAlign.center,
            style: bodyMutedStyle(size: 13),
          ),
        ),
      );
    }
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      itemCount: messages.length,
      itemBuilder: (_, i) =>
          ChatBubble(message: messages[i], mine: isMine(messages[i])),
    );
  }
}

/// Kotak tulis + tombol kirim. [enabled] false menonaktifkan input.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    required this.onSend,
    this.enabled = true,
    this.hint = 'Tulis pesan...',
    this.confirmBeforeSend = false,
    super.key,
  });

  final Future<void> Function(String text) onSend;
  final bool enabled;
  final String hint;

  /// Tampilkan konfirmasi sebelum pesan dikirim (aturan verifikasi #9).
  final bool confirmBeforeSend;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    if (widget.confirmBeforeSend) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: MascotDialogTitle(
            title: 'Kirim pesan ini?',
            subtitle: MascotAction.yakin.caption,
          ),
          content: Text(
            text,
            style: const TextStyle(fontSize: 14, height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Kirim'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _sending = true);
    await widget.onSend(text);
    if (!mounted) return;
    _controller.clear();
    setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        10,
        8,
        10,
        8 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('chat-input'),
              controller: _controller,
              enabled: widget.enabled && !_sending,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: widget.enabled ? widget.hint : 'Chat tidak aktif',
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 46,
            height: 46,
            child: FilledButton(
              key: const Key('chat-send'),
              onPressed: widget.enabled && !_sending ? _send : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
              ),
              child: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
