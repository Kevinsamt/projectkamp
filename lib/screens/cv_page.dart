import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/documents_page.dart';
import 'package:sambung_app/screens/edit_profile_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// CV ringkas anggota, disusun otomatis dari data profil (pendidikan,
/// pengalaman, keahlian, ringkasan) plus portofolio (tautan karya). Anggota
/// menyunting isi CV lewat "Edit profil" dan menambah tautan portofolio di
/// sini. Tidak ada unggah berkas: CV ini tampilan dari data yang sudah diisi.
class CvPage extends StatelessWidget {
  const CvPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    if (user == null) return const SizedBox.shrink();

    final sections = <(String, String)>[
      ('Domisili', user.city),
      (
        'Pendidikan',
        [
          user.education,
          user.university,
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
      ('Status & tahun lulus', user.educationStatusSummary),
      ('Keahlian', user.skills),
      ('Pengalaman', user.experience),
      ('Preferensi kerja', user.workPreference),
    ].where((e) => e.$2.trim().isNotEmpty).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('CV & Portofolio', style: headingStyle(18)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const EditProfilePage()),
            ),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit profil'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // Kepala CV: nama, pendidikan/role, kontak.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: portalCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.nameWithDegrees, style: headingStyle(22)),
                const SizedBox(height: 4),
                Text(
                  user.education.isNotEmpty ? user.education : user.role.label,
                  style: bodyMutedStyle(size: 13.5),
                ),
                const SizedBox(height: 12),
                _ContactLine(
                  icon: Icons.mail_outline_rounded,
                  text: user.email,
                ),
                if (user.whatsapp.isNotEmpty)
                  _ContactLine(
                    icon: Icons.chat_outlined,
                    text: '+${user.whatsapp}',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (user.summary.trim().isNotEmpty) ...[
            _CvSection(
              title: 'Ringkasan',
              child: Text(
                user.summary,
                style: const TextStyle(fontSize: 14, height: 1.45),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (sections.isNotEmpty) ...[
            _CvSection(
              title: 'Data diri',
              child: Column(
                children: [
                  for (final s in sections) _CvRow(label: s.$1, value: s.$2),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (user.experiences.isNotEmpty) ...[
            _CvSection(
              title: 'Pengalaman kerja & organisasi',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in user.experiences)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  [e.role, e.organization]
                                      .where((s) => s.isNotEmpty)
                                      .join(' - '),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              if (e.period.isNotEmpty)
                                Text(
                                  e.period,
                                  style: bodyMutedStyle(size: 12),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            e.category,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.brand,
                            ),
                          ),
                          if (e.description.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              e.description,
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (sections.isEmpty && user.summary.trim().isEmpty)
            _CvSection(
              title: 'Lengkapi CV',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Isi pendidikan, keahlian, pengalaman, dan ringkasan di '
                    '"Edit profil" agar CV-mu lengkap.',
                    style: bodyMutedStyle(size: 13),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const EditProfilePage(),
                      ),
                    ),
                    child: const Text('Lengkapi profil'),
                  ),
                ],
              ),
            ),
          _PortfolioSection(user: user),
          const SizedBox(height: 12),
          _CvSection(
            title: 'Berkas CV, Portofolio & Sertifikat',
            trailing: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const DocumentsPage(initialKind: UserDocumentKind.cv),
                ),
              ),
              icon: const Icon(Icons.upload_file_rounded, size: 16),
              label: const Text('Kelola / Unggah'),
            ),
            child: user.documents.isEmpty
                ? Text(
                    'Belum ada berkas PDF atau gambar yang diunggah. Tekan '
                    '"Kelola / Unggah" untuk mengunggah CV, portofolio, atau sertifikat.',
                    style: bodyMutedStyle(size: 13),
                  )
                : UserDocumentsSection(
                    userId: user.id,
                    documents: user.documents,
                    showHeader: false,
                  ),
          ),
        ],
      ),
    );
  }
}

class _PortfolioSection extends StatelessWidget {
  const _PortfolioSection({required this.user});

  final PortalUser user;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.read(context);
    return _CvSection(
      title: 'Portofolio',
      trailing: TextButton.icon(
        key: const Key('cv-edit-portfolio'),
        onPressed: () => _editPortfolio(context, store, user),
        icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Kelola'),
      ),
      child: user.portfolio.isEmpty
          ? Text(
              'Belum ada tautan portofolio. Tambahkan tautan karya, proyek, '
              'atau profil LinkedIn/GitHub lewat "Kelola".',
              style: bodyMutedStyle(size: 13),
            )
          : Column(
              children: [
                for (final item in user.portfolio) _PortfolioTile(item: item),
              ],
            ),
    );
  }

  Future<void> _editPortfolio(
    BuildContext context,
    PortalStore store,
    PortalUser user,
  ) async {
    final result = await showModalBottomSheet<List<PortfolioItem>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (_) => _PortfolioEditor(initial: user.portfolio),
    );
    if (result == null || !context.mounted) return;
    store.updateMyProfile(user.copyWith(portfolio: result));
    showPortalSnackBar(context, 'Portofolio diperbarui.');
  }
}

class _PortfolioTile extends StatelessWidget {
  const _PortfolioTile({required this.item});

  final PortfolioItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: item.url.isEmpty ? null : () => _open(context, item.url),
        child: Row(
          children: [
            const Icon(Icons.link_rounded, size: 18, color: AppColors.brand),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title.isEmpty ? item.url : item.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (item.title.isNotEmpty && item.url.isNotEmpty)
                    Text(
                      item.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: bodyMutedStyle(size: 12),
                    ),
                ],
              ),
            ),
            if (item.url.isNotEmpty)
              const Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, String raw) async {
    final url = raw.startsWith('http') ? raw : 'https://$raw';
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      if (context.mounted) {
        showPortalSnackBar(context, 'Tidak bisa membuka tautan.');
      }
    }
  }
}

/// Editor portofolio: daftar baris (judul + tautan), bisa tambah/hapus.
class _PortfolioEditor extends StatefulWidget {
  const _PortfolioEditor({required this.initial});

  final List<PortfolioItem> initial;

  @override
  State<_PortfolioEditor> createState() => _PortfolioEditorState();
}

class _PortfolioEditorState extends State<_PortfolioEditor> {
  late final List<({TextEditingController title, TextEditingController url})>
  _rows;

  @override
  void initState() {
    super.initState();
    _rows = [
      for (final it in widget.initial)
        (
          title: TextEditingController(text: it.title),
          url: TextEditingController(text: it.url),
        ),
    ];
    if (_rows.isEmpty) _addRow();
  }

  void _addRow() {
    _rows.add((title: TextEditingController(), url: TextEditingController()));
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.title.dispose();
      r.url.dispose();
    }
    super.dispose();
  }

  void _save() {
    final items = <PortfolioItem>[];
    for (final r in _rows) {
      final title = r.title.text.trim();
      final url = r.url.text.trim();
      if (title.isEmpty && url.isEmpty) continue;
      items.add(PortfolioItem(title: title, url: url));
    }
    Navigator.of(context).pop(items);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Kelola portofolio', style: headingStyle(17)),
          const SizedBox(height: 4),
          Text(
            'Tautan karya, proyek, LinkedIn, atau GitHub. Kosongkan untuk '
            'menghapus baris.',
            style: bodyMutedStyle(size: 12.5),
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (var i = 0; i < _rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              TextField(
                                controller: _rows[i].title,
                                textCapitalization: TextCapitalization.words,
                                decoration: _dec('Judul', 'Proyek Aplikasi X'),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _rows[i].url,
                                keyboardType: TextInputType.url,
                                decoration: _dec('Tautan', 'https://...'),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus baris',
                          onPressed: () => setState(() {
                            _rows[i].title.dispose();
                            _rows[i].url.dispose();
                            _rows.removeAt(i);
                            if (_rows.isEmpty) _addRow();
                          }),
                          icon: const Icon(
                            Icons.remove_circle_outline_rounded,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(_addRow),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah tautan'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              key: const Key('cv-portfolio-save'),
              onPressed: _save,
              child: const Text('Simpan'),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String label, String hint) => InputDecoration(
    labelText: label,
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: AppColors.background,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
  );
}

class _CvSection extends StatelessWidget {
  const _CvSection({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: portalCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _CvRow extends StatelessWidget {
  const _CvRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: bodyMutedStyle(size: 12.5)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13.5))),
        ],
      ),
    );
  }
}

class _ContactLine extends StatelessWidget {
  const _ContactLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: bodyMutedStyle(size: 13))),
        ],
      ),
    );
  }
}
