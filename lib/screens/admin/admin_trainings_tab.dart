import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/training_tab.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Buka formulir tambah kelas pelatihan (untuk admin & staff).
Future<void> openAdminCreateTraining(BuildContext context) async {
  final store = PortalScope.read(context);
  final created = await Navigator.of(context).push<TrainingItem>(
    MaterialPageRoute(builder: (_) => const TrainingFormPage()),
  );
  if (created == null || !context.mounted) return;
  store.postTraining(created);
  showPortalSnackBar(context, 'Kelas "${created.title}" dipublikasikan.');
}

/// Kelola kelas pelatihan (khusus admin & staff): tambah, edit, hapus.
class AdminTrainingsTab extends StatelessWidget {
  const AdminTrainingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final trainings = store.trainings;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 960,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 28 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 28 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kelola Pelatihan', style: headingStyle(24)),
                        const SizedBox(height: 4),
                        Text(
                          '${trainings.length} kelas pelatihan resmi PAMAS.',
                          style: bodyMutedStyle(size: 13),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => openAdminCreateTraining(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (trainings.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: portalCardDecoration(),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 34,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Belum ada kelas pelatihan.',
                        style: headingStyle(15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tekan "Tambah" untuk mempublikasikan kelas kompetensi pertama.',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 12.5),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: portalCardDecoration(),
                  child: Column(
                    children: [
                      for (var i = 0; i < trainings.length; i++) ...[
                        if (i > 0)
                          const Divider(height: 1, color: AppColors.divider),
                        _AdminTrainingRow(
                          training: trainings[i],
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  TrainingDetailPage(training: trainings[i]),
                            ),
                          ),
                          onEdit: () => _edit(context, store, trainings[i]),
                          onDelete: () => _delete(context, store, trainings[i]),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    PortalStore store,
    TrainingItem training,
  ) async {
    final updated = await Navigator.of(context).push<TrainingItem>(
      MaterialPageRoute(builder: (_) => TrainingFormPage(initial: training)),
    );
    if (updated == null || !context.mounted) return;
    store.updateTraining(updated);
    showPortalSnackBar(context, 'Perubahan kelas pelatihan disimpan.');
  }

  Future<void> _delete(
    BuildContext context,
    PortalStore store,
    TrainingItem training,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus kelas pelatihan?'),
        content: Text('"${training.title}" akan dihapus dari portal.'),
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
    if (ok != true || !context.mounted) return;
    store.deleteTraining(training.id);
    showPortalSnackBar(context, 'Kelas pelatihan dihapus.');
  }
}

class _AdminTrainingRow extends StatelessWidget {
  const _AdminTrainingRow({
    required this.training,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final TrainingItem training;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = training.darkBanner;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark ? AppColors.bannerDark : AppColors.bannerLight,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: AppColors.border),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.menu_book_rounded,
                size: 20,
                color: isDark ? Colors.white : AppColors.brand,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    training.title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      training.category,
                      if (training.instructor.isNotEmpty) training.instructor,
                      if (training.duration.isNotEmpty) training.duration,
                      training.badgeLabel,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyMutedStyle(size: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Hapus',
              onPressed: onDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.danger,
              ),
            ),
            OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Edit'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Formulir tambah / edit kelas pelatihan untuk Admin & Staff.
class TrainingFormPage extends StatefulWidget {
  const TrainingFormPage({this.initial, super.key});

  final TrainingItem? initial;

  @override
  State<TrainingFormPage> createState() => _TrainingFormPageState();
}

class _TrainingFormPageState extends State<TrainingFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _instructor;
  late final TextEditingController _duration;
  late final TextEditingController _badgeLabel;
  late final TextEditingController _bannerHeadline;
  late final TextEditingController _summary;
  late final TextEditingController _syllabus;
  late bool _darkBanner;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final t = widget.initial;
    _title = TextEditingController(text: t?.title ?? '');
    _category = TextEditingController(text: t?.category ?? 'Persiapan Karier');
    _instructor = TextEditingController(text: t?.instructor ?? '');
    _duration = TextEditingController(text: t?.duration ?? '');
    _badgeLabel = TextEditingController(text: t?.badgeLabel ?? 'Gratis');
    _bannerHeadline = TextEditingController(text: t?.bannerHeadline ?? '');
    _summary = TextEditingController(text: t?.summary ?? '');
    _syllabus = TextEditingController(text: t?.syllabus.join('\n') ?? '');
    _darkBanner = t?.darkBanner ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _instructor.dispose();
    _duration.dispose();
    _badgeLabel.dispose();
    _bannerHeadline.dispose();
    _summary.dispose();
    _syllabus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final title = _title.text.trim();
    final syllabus = _syllabus.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final headline = _bannerHeadline.text.trim();
    final badge = _badgeLabel.text.trim();
    final category = _category.text.trim();

    Navigator.of(context).pop(
      TrainingItem(
        id: widget.initial?.id ?? '',
        category: category.isEmpty ? 'Umum' : category,
        title: title,
        bannerHeadline: headline.isEmpty ? title : headline,
        instructor: _instructor.text.trim(),
        duration: _duration.text.trim(),
        badgeLabel: badge.isEmpty ? 'Gratis' : badge,
        darkBanner: _darkBanner,
        progress: widget.initial?.progress ?? 0,
        lessonsCount: syllabus.isEmpty ? 1 : syllabus.length,
        summary: _summary.text.trim(),
        syllabus: syllabus,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Pelatihan' : 'Tambah Pelatihan'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _submit,
              child: Text(_isEdit ? 'Simpan' : 'Publikasikan'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _title,
                      decoration: const InputDecoration(
                        labelText: 'Judul kelas pelatihan',
                        hintText: 'Contoh: Strategi CV ATS & Wawancara HRD',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Judul kelas wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _category,
                      decoration: const InputDecoration(
                        labelText: 'Kategori',
                        hintText: 'Pemasaran Digital / Produktivitas / Karier',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _instructor,
                      decoration: const InputDecoration(
                        labelText: 'Instruktur',
                        hintText: 'Contoh: Nadia Siregar · Growth Lead',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _duration,
                            decoration: const InputDecoration(
                              labelText: 'Durasi',
                              hintText: '6 Modul · 4j 20m',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _badgeLabel,
                            decoration: const InputDecoration(
                              labelText: 'Label / Biaya',
                              hintText: 'Gratis / Bersertifikat',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bannerHeadline,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Headline banner (opsional)',
                        hintText: 'Teks singkat pada banner kelas',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Gunakan banner tema gelap'),
                      value: _darkBanner,
                      onChanged: (v) => setState(() => _darkBanner = v),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _summary,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Ringkasan kelas',
                        hintText: 'Jelaskan manfaat & cakupan pelatihan',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _syllabus,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Daftar materi / silabus (1 modul per baris)',
                        hintText:
                            '1. Pengenalan Dasar\n2. Praktik Studi Kasus\n3. Evaluasi Akhir',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _submit,
                      child: Text(_isEdit ? 'Simpan perubahan' : 'Publikasikan kelas'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
