import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Dialog edit satu pesan chat. [ownerUserId] = id anggota pemilik thread.
/// Server (atau fallback lokal) yang memverifikasi izin & mencatat ke log.
Future<void> editChatMessageFlow(
  BuildContext context,
  String ownerUserId,
  ChatMessage message,
) async {
  final controller = TextEditingController(text: message.text);
  final newText = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Edit pesan'),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        decoration: const InputDecoration(hintText: 'Tulis pesan...'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Simpan'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (newText == null || newText.isEmpty || !context.mounted) return;
  final store = PortalScope.read(context);
  final res = await store.editChatMessage(ownerUserId, message.id, newText);
  if (!context.mounted) return;
  if (!res.ok) showPortalSnackBar(context, 'Gagal mengedit pesan.');
}

/// Konfirmasi + hapus (soft-delete) satu pesan chat.
Future<void> deleteChatMessageFlow(
  BuildContext context,
  String ownerUserId,
  ChatMessage message,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus pesan ini?'),
      content: const Text(
        'Pesan akan ditandai dihapus untuk semua pihak. Isi aslinya tetap '
        'tercatat di Log Aktivitas admin.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final store = PortalScope.read(context);
  final res = await store.deleteChatMessage(ownerUserId, message.id);
  if (!context.mounted) return;
  if (!res.ok) showPortalSnackBar(context, 'Gagal menghapus pesan.');
}
