import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Halaman unggah & kelola dokumen profil: CV, SKCK, KTP, KK, dan Sertifikat.
class ProfileDocumentsPage extends StatelessWidget {
  const ProfileDocumentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.of(context);
    final user = store.currentUser;
    final docs = user?.documents ?? const <ProfileDocument>[];
    final filledTypes = DocumentType.values
        .where((type) => docs.any((d) => d.type == type))
        .length;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Dokumen Profil', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.sageSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.sageBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.folder_shared_rounded, color: palette.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kelengkapan Dokumen ($filledTypes/${DocumentType.values.length})',
                        style: palette.headingStyle(14.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Unggah CV, SKCK, KTP, KK, dan Sertifikat untuk mempercepat proses verifikasi lamaran.',
                        style: palette.bodyMutedStyle(size: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final type in DocumentType.values) ...[
            _DocumentCategoryCard(
              type: type,
              documents: docs.where((d) => d.type == type).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _DocumentCategoryCard extends StatelessWidget {
  const _DocumentCategoryCard({required this.type, required this.documents});

  final DocumentType type;
  final List<ProfileDocument> documents;

  IconData get _icon => switch (type) {
    DocumentType.cv => Icons.description_outlined,
    DocumentType.skck => Icons.verified_user_outlined,
    DocumentType.ktp => Icons.badge_outlined,
    DocumentType.kk => Icons.family_restroom_outlined,
    DocumentType.certificate => Icons.workspace_premium_outlined,
  };

  Future<void> _openUpload(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UploadDocumentSheet(type: type),
    );
  }

  void _previewImage(BuildContext context, ProfileDocument doc) {
    if (doc.bytes == null || !_isImageFileName(doc.fileName)) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(
                doc.title.isNotEmpty ? doc.title : doc.fileName,
                overflow: TextOverflow.ellipsis,
              ),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.memory(doc.bytes!, fit: BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.read(context);
    final hasDocs = documents.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: hasDocs ? palette.emeraldSoft : palette.tagBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  _icon,
                  color: hasDocs ? AppColors.emerald : palette.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type.label, style: palette.headingStyle(15)),
                    const SizedBox(height: 2),
                    Text(
                      type.helperText,
                      style: palette.bodyMutedStyle(size: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: hasDocs ? palette.emeraldSoft : palette.amberSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasDocs ? 'Terunggah' : 'Belum ada',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: hasDocs ? AppColors.emerald : AppColors.amber,
                  ),
                ),
              ),
            ],
          ),
          if (hasDocs) ...[
            const SizedBox(height: 12),
            for (final doc in documents) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    if (doc.bytes != null && _isImageFileName(doc.fileName))
                      GestureDetector(
                        onTap: () => _previewImage(context, doc),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            doc.bytes!,
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: palette.blueSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.insert_drive_file_outlined,
                          color: AppColors.blue,
                          size: 20,
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (doc.title.isNotEmpty)
                            Text(
                              doc.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: palette.textPrimary,
                              ),
                            ),
                          Text(
                            doc.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: doc.title.isEmpty
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 12.5,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            doc.sizeBytes > 0
                                ? '${doc.uploadedAt} · ${formatBytes(doc.sizeBytes)}'
                                : doc.uploadedAt,
                            style: palette.bodyMutedStyle(size: 11.5),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus dokumen',
                      onPressed: () {
                        store.removeProfileDocument(doc.id);
                        showPortalSnackBar(
                          context,
                          '${type.shortLabel} dihapus.',
                        );
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: Key('upload-doc-${type.name}'),
              onPressed: () => _openUpload(context),
              icon: Icon(
                type.allowMultiple || !hasDocs
                    ? Icons.upload_file_rounded
                    : Icons.sync_rounded,
                size: 18,
              ),
              label: Text(
                type.allowMultiple
                    ? 'Tambah ${type.shortLabel}'
                    : (hasDocs
                          ? 'Ganti ${type.shortLabel}'
                          : 'Unggah ${type.shortLabel}'),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: palette.accent,
                side: BorderSide(color: palette.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _isImageFileName(String fileName) {
  final lower = fileName.toLowerCase();
  return lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png');
}

class _UploadDocumentSheet extends StatefulWidget {
  const _UploadDocumentSheet({required this.type});

  final DocumentType type;

  @override
  State<_UploadDocumentSheet> createState() => _UploadDocumentSheetState();
}

class _UploadDocumentSheetState extends State<_UploadDocumentSheet> {
  late final MediaService _mediaService =
      debugMediaServiceOverride ?? MediaService();
  final _titleCtrl = TextEditingController();
  final _fileNameCtrl = TextEditingController();
  Uint8List? _bytes;
  int _sizeBytes = 0;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _fileNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _mediaService.pickSingleImage(source: source);
      if (picked == null || !mounted) return;
      setState(() {
        _bytes = picked.bytes;
        _sizeBytes = picked.sizeBytes;
        _fileNameCtrl.text = picked.fileName;
      });
    } catch (_) {
      if (mounted) {
        showPortalSnackBar(context, 'Gagal memilih gambar dokumen.');
      }
    }
  }

  Future<void> _pickDocument() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final sizeBytes = await file.length() ?? bytes.length;
      setState(() {
        _bytes = bytes;
        _sizeBytes = sizeBytes;
        _fileNameCtrl.text = file.name;
      });
    } catch (_) {
      if (mounted) {
        showPortalSnackBar(context, 'Gagal memilih file dokumen.');
      }
    }
  }

  void _submit() {
    var fileName = _fileNameCtrl.text.trim();
    if (_bytes == null) {
      showPortalSnackBar(context, 'Pilih file dokumen terlebih dahulu.');
      return;
    }
    if (fileName.isEmpty) {
      fileName = '${widget.type.shortLabel.toLowerCase()}.jpg';
    }
    if (widget.type == DocumentType.certificate &&
        _titleCtrl.text.trim().isEmpty) {
      showPortalSnackBar(context, 'Isi nama/judul sertifikat terlebih dahulu.');
      return;
    }

    PortalScope.read(context).upsertProfileDocument(
      type: widget.type,
      fileName: fileName,
      title: _titleCtrl.text.trim(),
      bytes: _bytes,
      sizeBytes: _sizeBytes,
    );
    showPortalSnackBar(context, '${widget.type.shortLabel} berhasil diunggah.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Unggah ${widget.type.label}',
              style: palette.headingStyle(18),
            ),
            const SizedBox(height: 6),
            Text(
              widget.type.helperText,
              style: palette.bodyMutedStyle(size: 12.5),
            ),
            const SizedBox(height: 14),
            if (widget.type == DocumentType.certificate) ...[
              TextField(
                key: const Key('doc-title-input'),
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Judul Sertifikat',
                  hintText: 'Contoh: Sertifikat Digital Marketing',
                  filled: true,
                  fillColor: palette.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('doc-pick-file'),
                  onPressed: _pickDocument,
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: const Text('Pilih File'),
                ),
                OutlinedButton.icon(
                  key: const Key('doc-pick-gallery'),
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Pilih Foto/Scan'),
                ),
                OutlinedButton.icon(
                  key: const Key('doc-pick-camera'),
                  onPressed: () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Kamera'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('doc-filename-input'),
              controller: _fileNameCtrl,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'Nama File Dokumen (PDF / JPG / PNG)',
                hintText: 'Contoh: ${widget.type.shortLabel}-Saya.pdf',
                filled: true,
                fillColor: palette.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            if (_bytes != null && _isImageFileName(_fileNameCtrl.text)) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(_bytes!, height: 140, fit: BoxFit.cover),
              ),
            ],
            if (_bytes != null && !_isImageFileName(_fileNameCtrl.text)) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.insert_drive_file_outlined),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _fileNameCtrl.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('doc-submit-button'),
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: palette.primaryAction,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Simpan Dokumen'),
            ),
          ],
        ),
      ),
    );
  }
}
