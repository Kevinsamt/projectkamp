import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Laporkan postingan ke admin PAMAS. Tamu diminta masuk dulu.
Future<void> reportPost(BuildContext context, FeedPost post) async {
  final ok = await ensureSignedIn(
    context,
    reason: 'Masuk untuk melaporkan postingan.',
  );
  if (!ok || !context.mounted) return;
  final store = PortalScope.read(context);
  if (store.hasReportedPost(post.id)) {
    showPortalSnackBar(context, 'Kamu sudah melaporkan postingan ini.');
    return;
  }
  final result = await showDialog<(String, String)>(
    context: context,
    builder: (_) => const _ReportDialog(),
  );
  if (result == null || !context.mounted) return;
  store.reportPost(post.id, result.$1, note: result.$2);
  showPortalSnackBar(context, 'Laporan terkirim ke admin PAMAS.');
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _note = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Laporkan postingan'),
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 20, 0),
      content: SingleChildScrollView(
        child: RadioGroup<String>(
          groupValue: _reason,
          onChanged: (v) => setState(() => _reason = v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final r in reportReasons)
                RadioListTile<String>(
                  value: r,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 4),
                child: TextField(
                  controller: _note,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Keterangan tambahan (opsional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('report-submit'),
          onPressed: _reason == null
              ? null
              : () => Navigator.pop(context, (_reason!, _note.text)),
          child: const Text('Kirim laporan'),
        ),
      ],
    );
  }
}
