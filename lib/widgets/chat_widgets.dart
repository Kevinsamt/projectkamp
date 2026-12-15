import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

/// Gelembung satu pesan chat. [mine] menentukan sisi (kanan) & warna.
///
/// Bila [canManage] true, tekan-lama memunculkan menu Edit/Hapus (dialog &
/// aksinya ditangani lewat [onEdit]/[onDelete] oleh halaman pemanggil).
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    required this.message,
    required this.mine,
    this.canManage = false,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final ChatMessage message;
  final bool mine;
  final bool canManage;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  Future<void> _openMenu(BuildContext context) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit pesan'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.danger),
              title: const Text(
                'Hapus pesan',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'edit') onEdit?.call();
    if (action == 'delete') onDelete?.call();
  }

  @override
  Widget build(BuildContext context) {
    final deleted = message.isDeleted;
    final align = mine ? Alignment.centerRight : Alignment.centerLeft;
    final bg = deleted
        ? AppColors.surfaceMuted
        : (mine ? AppColors.brand : AppColors.surface);
    final fg = deleted
        ? AppColors.textMuted
        : (mine ? Colors.white : AppColors.textPrimary);
    final metaColor = deleted
        ? AppColors.textMuted
        : (mine ? Colors.white70 : AppColors.textMuted);
    final enableMenu = canManage && !deleted;

    return Align(
      alignment: align,
      child: GestureDetector(
        onLongPress: enableMenu ? () => _openMenu(context) : null,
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
            border: (mine && !deleted)
                ? null
                : Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (deleted)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.block_rounded, size: 13, color: fg),
                    const SizedBox(width: 5),
                    Text(
                      'Pesan dihapus',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        color: fg,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                )
              else
                Text(
                  message.text,
                  style: TextStyle(fontSize: 14, height: 1.35, color: fg),
                ),
              const SizedBox(height: 3),
              Text(
                message.isEdited
                    ? '${message.createdAgo} · diedit'
                    : message.createdAgo,
                style: TextStyle(fontSize: 10.5, color: metaColor),
              ),
            ],
          ),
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
    this.canManage,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final List<ChatMessage> messages;
  final bool Function(ChatMessage) isMine;
  final ScrollController? controller;
  final String emptyHint;

  /// Apakah pesan ini boleh diedit/dihapus oleh pengguna saat ini.
  final bool Function(ChatMessage)? canManage;
  final void Function(ChatMessage)? onEdit;
  final void Function(ChatMessage)? onDelete;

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
      itemBuilder: (_, i) {
        final m = messages[i];
        return ChatBubble(
          message: m,
          mine: isMine(m),
          canManage: canManage?.call(m) ?? false,
          onEdit: onEdit == null ? null : () => onEdit!(m),
          onDelete: onDelete == null ? null : () => onDelete!(m),
        );
      },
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
      final ok = await showMascotTwoStepConfirm(
        context: context,
        title: 'Kirim pesan ini?',
        message: text,
        confirmQuestion: 'Yakin nih kirim pesan?',
        checkLabel: 'Saya yakin pesan sudah sesuai dan siap dikirim.',
        confirmLabel: 'Kirim',
        step1Action: MascotAction.lambai,
      );
      if (!ok || !mounted) return;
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
