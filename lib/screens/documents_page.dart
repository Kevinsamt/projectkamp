import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Halaman kelola dokumen anggota: CV, portofolio, dan sertifikat.
class DocumentsPage extends StatefulWidget {
  const DocumentsPage({this.initialKind, super.key});

  final UserDocumentKind? initialKind;

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  late UserDocumentKind? _filter = widget.initialKind;
  bool _saving = false;

  Future<void> _uploadFile(PortalStore store, PortalUser user) async {
    PickedDocumentFile? picked;
    try {
      picked = await pickDocumentFile();
    } on FormatException catch (e) {
      if (mounted) showPortalSnackBar(context, e.message);
      return;
    } catch (e) {
      if (mounted) showPortalSnackBar(context, 'Gagal memilih berkas: $e');
      return;
    }
    if (picked == null || !mounted) return;

    final defaultTitle = picked.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final meta = await _askDocMeta(
      context,
      initialKind: _filter ?? UserDocumentKind.cv,
      initialTitle: defaultTitle.isEmpty ? picked.name : defaultTitle,
      requireUrl: false,
      fileLabel:
          '${picked.name} · ${formatBytes(picked.bytes.length)}'
          '${picked.originalBytes != null ? ' (dikompres dari ${formatBytes(picked.originalBytes!)})' : ''}',
    );
    if (meta == null || !mounted) return;

    final doc = UserDocument(
      id: 'doc-${DateTime.now().microsecondsSinceEpoch}',
      kind: meta.kind,
      title: meta.title,
      fileName: picked.name,
      mimeType: picked.mimeType,
      sizeBytes: picked.bytes.length,
      data: base64Encode(picked.bytes),
      uploadedAt: formatDate(DateTime.now()),
      hasData: true,
    );
    await _saveList(store, [doc, ...user.documents], 'Dokumen diunggah.');
  }

  Future<void> _addLink(PortalStore store, PortalUser user) async {
    final meta = await _askDocMeta(
      context,
      initialKind: _filter ?? UserDocumentKind.portfolio,
      initialTitle: '',
      requireUrl: true,
    );
    if (meta == null || !mounted) return;

    final doc = UserDocument(
      id: 'doc-${DateTime.now().microsecondsSinceEpoch}',
      kind: meta.kind,
      title: meta.title,
      url: meta.url,
      uploadedAt: formatDate(DateTime.now()),
    );
    await _saveList(store, [doc, ...user.documents], 'Tautan ditambahkan.');
  }

  Future<void> _deleteDoc(
    PortalStore store,
    PortalUser user,
    UserDocument doc,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: MascotDialogTitle(
          title: 'Hapus dokumen?',
          subtitle: MascotAction.yakin.caption,
        ),
        content: Text('"${doc.title}" akan dihapus dari profilmu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final next = user.documents.where((d) => d.id != doc.id).toList();
    await _saveList(store, next, 'Dokumen dihapus.');
  }

  Future<void> _saveList(
    PortalStore store,
    List<UserDocument> next,
    String successMessage,
  ) async {
    setState(() => _saving = true);
    final error = await store.saveMyDocuments(next);
    if (!mounted) return;
    setState(() => _saving = false);
    showPortalSnackBar(context, error ?? successMessage);
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Silakan masuk dahulu.')));
    }
    final filtered = _filter == null
        ? user.documents
        : user.documents.where((d) => d.kind == _filter).toList();
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text('CV, Portofolio & Sertifikat', style: headingStyle(17)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PortalPageFrame(
            maxWidth: 760,
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 24 : 16,
              18,
              isDesktop ? 24 : 16,
              28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: portalCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unggah berkas (PDF, JPG/PNG, Word maks 1,5 MB) atau '
                        'tambahkan tautan Google Drive / portofolio. Gambar '
                        'otomatis dikompres agar hemat memori.',
                        style: bodyMutedStyle(size: 13),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            key: const Key('docs-upload-file'),
                            onPressed:
                                _saving || user.documents.length >= 10
                                ? null
                                : () => _uploadFile(store, user),
                            icon: const Icon(Icons.upload_file_rounded, size: 18),
                            label: const Text('Unggah berkas'),
                          ),
                          OutlinedButton.icon(
                            key: const Key('docs-add-link'),
                            onPressed:
                                _saving || user.documents.length >= 10
                                ? null
                                : () => _addLink(store, user),
                            icon: const Icon(Icons.link_rounded, size: 18),
                            label: const Text('Tambah tautan'),
                          ),
                        ],
                      ),
                      if (user.documents.length >= 10) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Maksimal 10 dokumen per akun.',
                          style: bodyMutedStyle(
                            size: 12,
                            color: AppColors.amber,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Semua (${user.documents.length})'),
                      selected: _filter == null,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = null),
                    ),
                    for (final kind in UserDocumentKind.values)
                      ChoiceChip(
                        label: Text(
                          '${kind.label} (${user.documents.where((d) => d.kind == kind).length})',
                        ),
                        selected: _filter == kind,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = kind),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: portalCardDecoration(),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.folder_open_outlined,
                          size: 38,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Belum ada dokumen',
                          style: headingStyle(16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tekan "Unggah berkas" atau "Tambah tautan" untuk '
                          'melengkapi CV, portofolio, atau sertifikatmu.',
                          textAlign: TextAlign.center,
                          style: bodyMutedStyle(size: 12.5),
                        ),
                      ],
                    ),
                  )
                else
                  UserDocumentsSection(
                    userId: user.id,
                    documents: filtered,
                    editable: true,
                    showHeader: false,
                    onDelete: (doc) => _deleteDoc(store, user, doc),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu daftar dokumen anggota (CV, portofolio, sertifikat) yang bisa dibuka
/// atau diunduh oleh pemilik akun, anggota lain, maupun staff/admin.
class UserDocumentsSection extends StatefulWidget {
  const UserDocumentsSection({
    required this.userId,
    required this.documents,
    this.editable = false,
    this.showHeader = true,
    this.onDelete,
    super.key,
  });

  final String userId;
  final List<UserDocument> documents;
  final bool editable;
  final bool showHeader;
  final ValueChanged<UserDocument>? onDelete;

  @override
  State<UserDocumentsSection> createState() => _UserDocumentsSectionState();
}

class _UserDocumentsSectionState extends State<UserDocumentsSection> {
  String? _loadingDocId;

  Future<void> _openDoc(UserDocument doc) async {
    final store = PortalScope.read(context);
    if (doc.url.isNotEmpty && !doc.hasFile) {
      final uri = Uri.tryParse(doc.url);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    setState(() => _loadingDocId = doc.id);
    final loaded = await store.loadDocumentFile(widget.userId, doc);
    if (!mounted) return;
    setState(() => _loadingDocId = null);

    if (loaded == null || loaded.data.isEmpty) {
      if (doc.url.isNotEmpty) {
        final uri = Uri.tryParse(doc.url);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          return;
        }
      }
      showPortalSnackBar(context, 'Berkas dokumen tidak tersedia.');
      return;
    }
    final bytes = base64Decode(loaded.data);
    if (loaded.isImage) {
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(16),
          child: Stack(
            children: [
              InteractiveViewer(
                child: Center(
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filled(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }
    final opened = await openDocumentBytes(
      bytes: bytes,
      fileName: loaded.fileName.isEmpty ? '${loaded.title}.pdf' : loaded.fileName,
      mimeType: loaded.mimeType,
    );
    if (!opened && mounted) {
      showPortalSnackBar(
        context,
        'Unduh file PDF tersedia di versi Web. Gunakan tautan bila di aplikasi.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.documents.isEmpty) return const SizedBox.shrink();
    final content = Container(
      decoration: portalCardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < widget.documents.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            _DocTile(
              doc: widget.documents[i],
              loading: _loadingDocId == widget.documents[i].id,
              onOpen: () => _openDoc(widget.documents[i]),
              onDelete: widget.editable && widget.onDelete != null
                  ? () => widget.onDelete!(widget.documents[i])
                  : null,
            ),
          ],
        ],
      ),
    );
    if (!widget.showHeader) return content;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('CV, Portofolio & Sertifikat', style: headingStyle(15)),
        const SizedBox(height: 8),
        content,
      ],
    );
  }
}

class _DocTile extends StatelessWidget {
  const _DocTile({
    required this.doc,
    required this.loading,
    required this.onOpen,
    this.onDelete,
  });

  final UserDocument doc;
  final bool loading;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final icon = doc.isLinkOnly
        ? Icons.link_rounded
        : doc.isImage
        ? Icons.image_outlined
        : doc.isPdf
        ? Icons.picture_as_pdf_outlined
        : Icons.description_outlined;
    final subParts = [
      doc.kind.label,
      if (doc.sizeBytes > 0) formatBytes(doc.sizeBytes),
      if (doc.url.isNotEmpty && doc.sizeBytes == 0) doc.url,
      if (doc.uploadedAt.isNotEmpty) doc.uploadedAt,
    ];
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      onTap: loading ? null : onOpen,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.brandSoft,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Icon(icon, color: AppColors.brand, size: 20),
      ),
      title: Text(
        doc.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        subParts.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: bodyMutedStyle(size: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            const MascotSprite(action: MascotAction.pleaseWait, size: 32)
          else
            TextButton(
              onPressed: onOpen,
              child: Text(doc.isLinkOnly ? 'Buka' : 'Lihat'),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Hapus',
              onPressed: onDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.danger,
              ),
            ),
        ],
      ),
    );
  }
}

Future<({UserDocumentKind kind, String title, String url})?> _askDocMeta(
  BuildContext context, {
  required UserDocumentKind initialKind,
  required String initialTitle,
  required bool requireUrl,
  String? fileLabel,
}) {
  final formKey = GlobalKey<FormState>();
  final titleCtrl = TextEditingController(text: initialTitle);
  final urlCtrl = TextEditingController();
  var kind = initialKind;

  return showDialog<({UserDocumentKind kind, String title, String url})>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(requireUrl ? 'Tambah tautan dokumen' : 'Simpan berkas'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fileLabel != null) ...[
                  Text(fileLabel, style: bodyMutedStyle(size: 12)),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<UserDocumentKind>(
                  initialValue: kind,
                  decoration: InputDecoration(
                    labelText: 'Kategori',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                  ),
                  items: [
                    for (final k in UserDocumentKind.values)
                      DropdownMenuItem(value: k, child: Text(k.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => kind = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('doc-title-input'),
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Judul dokumen',
                    hintText: 'Contoh: CV 2026 / Sertifikat Bootcamp',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Judul wajib diisi.' : null,
                ),
                if (requireUrl) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('doc-url-input'),
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Tautan (https://...)',
                      hintText: 'https://drive.google.com/...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                    ),
                    validator: (v) {
                      final raw = (v ?? '').trim();
                      final uri = Uri.tryParse(raw);
                      if (uri == null ||
                          (uri.scheme != 'http' && uri.scheme != 'https') ||
                          uri.host.isEmpty) {
                        return 'Masukkan URL http:// atau https:// yang valid.';
                      }
                      return null;
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('doc-save-submit'),
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(context, (
                kind: kind,
                title: titleCtrl.text.trim(),
                url: urlCtrl.text.trim(),
              ));
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}
