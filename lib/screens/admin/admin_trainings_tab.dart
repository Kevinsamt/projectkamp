import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/training_tab.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/flyer_picker.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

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

/// Kelola kelas pelatihan (admin & staff): tambah/edit/hapus kelas, modul,
/// submission peserta, dan penilaian.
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
                          '${trainings.length} kelas · kelola modul, submission tugas, dan nilai peserta.',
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
                  decoration: portalCardDecoration(elevated: true),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 36,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Belum ada kelas pelatihan.',
                        style: headingStyle(15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tekan "Tambah" untuk membuat kelas, modul pembelajaran, dan tugas penilaian.',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 12.5),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: portalCardDecoration(elevated: true),
                  child: Column(
                    children: [
                      for (var i = 0; i < trainings.length; i++) ...[
                        if (i > 0)
                          const Divider(height: 1, color: AppColors.divider),
                        _AdminTrainingRow(
                          training: trainings[i],
                          pendingCount: store.pendingSubmissionsCountFor(
                            trainings[i].id,
                          ),
                          totalSubmissions: store
                              .submissionsForTraining(trainings[i].id)
                              .length,
                          onManage: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => AdminTrainingWorkspacePage(
                                trainingId: trainings[i].id,
                              ),
                            ),
                          ),
                          onPreview: () => Navigator.of(context).push(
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
        content: Text(
          '"${training.title}" beserta modul & submissionnya akan dihapus dari portal.',
        ),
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
    required this.pendingCount,
    required this.totalSubmissions,
    required this.onManage,
    required this.onPreview,
    required this.onEdit,
    required this.onDelete,
  });

  final TrainingItem training;
  final int pendingCount;
  final int totalSubmissions;
  final VoidCallback onManage;
  final VoidCallback onPreview;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = training.darkBanner;
    final moduleCount = training.effectiveModules.length;
    return InkWell(
      onTap: onManage,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.bannerDark : AppColors.bannerLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? AppColors.brandDark : AppColors.brandBorder,
                    ),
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
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          training.category,
                          if (training.instructor.isNotEmpty)
                            training.instructor,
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
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _InfoPill(
                  label: '$moduleCount modul',
                  bg: AppColors.tagBg,
                  fg: AppColors.textSecondary,
                ),
                _InfoPill(
                  label: pendingCount > 0
                      ? '$pendingCount perlu dinilai'
                      : '$totalSubmissions submission',
                  bg: pendingCount > 0 ? AppColors.amberSoft : AppColors.blueSoft,
                  fg: pendingCount > 0 ? AppColors.amber : AppColors.blue,
                ),
                FilledButton.icon(
                  onPressed: onManage,
                  icon: const Icon(Icons.assignment_turned_in_rounded, size: 15),
                  label: const Text('Modul & Nilai'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    textStyle: const TextStyle(fontSize: 12.5),
                  ),
                ),
                IconButton(
                  tooltip: 'Lihat tampilan peserta',
                  onPressed: onPreview,
                  icon: const Icon(
                    Icons.visibility_outlined,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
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
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// Ruang kelola per kelas untuk Admin & Staff: tab Modul dan tab Submission & Penilaian.
class AdminTrainingWorkspacePage extends StatefulWidget {
  const AdminTrainingWorkspacePage({required this.trainingId, super.key});

  final String trainingId;

  @override
  State<AdminTrainingWorkspacePage> createState() =>
      _AdminTrainingWorkspacePageState();
}

class _AdminTrainingWorkspacePageState
    extends State<AdminTrainingWorkspacePage> {
  String _filter = 'all';

  TrainingItem? _findTraining(PortalStore store) {
    for (final t in store.trainings) {
      if (t.id == widget.trainingId) return t;
    }
    return null;
  }

  Future<void> _addOrEditModule(
    PortalStore store,
    TrainingItem training, {
    int? editIndex,
  }) async {
    final existing = editIndex != null
        ? training.effectiveModules[editIndex]
        : null;
    final edited = await showModalBottomSheet<TrainingModule>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ModuleEditorSheet(initial: existing),
    );
    if (edited == null || !mounted) return;
    final list = List<TrainingModule>.from(training.effectiveModules);
    if (editIndex != null) {
      list[editIndex] = edited;
    } else {
      list.add(edited);
    }
    _saveModules(store, training, list);
    showPortalSnackBar(
      context,
      editIndex == null ? 'Modul ditambahkan.' : 'Modul diperbarui.',
    );
  }

  void _saveModules(
    PortalStore store,
    TrainingItem training,
    List<TrainingModule> list,
  ) {
    store.updateTraining(
      TrainingItem(
        id: training.id,
        category: training.category,
        title: training.title,
        bannerHeadline: training.bannerHeadline,
        instructor: training.instructor,
        duration: training.duration,
        badgeLabel: training.badgeLabel,
        darkBanner: training.darkBanner,
        progress: training.progress,
        lessonsCount: list.length,
        summary: training.summary,
        syllabus: [for (final m in list) m.title],
        modules: list,
      ),
    );
  }

  Future<void> _openAttachment(
    PortalStore store,
    TrainingSubmission sub,
  ) async {
    final loaded = await store.loadSubmissionFile(widget.trainingId, sub);
    if (!mounted) return;
    if (loaded == null || loaded.fileData.isEmpty) {
      showPortalSnackBar(context, 'Berkas submission tidak tersedia.');
      return;
    }
    final bytes = base64Decode(loaded.fileData);
    await openDocumentBytes(
      bytes: bytes,
      fileName: loaded.fileName.isEmpty ? 'submission' : loaded.fileName,
      mimeType: loaded.mimeType,
    );
  }

  Future<void> _openLink(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await Clipboard.setData(ClipboardData(text: rawUrl));
      if (mounted) {
        showPortalSnackBar(context, 'Tautan disalin ke clipboard.');
      }
    }
  }

  Future<void> _gradeSubmission(
    PortalStore store,
    TrainingSubmission sub,
  ) async {
    final res =
        await showDialog<
          ({TrainingSubmissionStatus status, int? score, String feedback})
        >(
          context: context,
          builder: (_) => _GradeDialog(initial: sub),
        );
    if (res == null || !mounted) return;
    final ok = await store.gradeTrainingSubmission(
      trainingId: widget.trainingId,
      submissionId: sub.id,
      status: res.status,
      score: res.score,
      feedback: res.feedback,
    );
    if (!mounted) return;
    showPortalSnackBar(
      context,
      ok ? 'Penilaian disimpan.' : 'Gagal menyimpan penilaian.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final training = _findTraining(store);
    if (training == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kelas Pelatihan')),
        body: const Center(child: Text('Kelas tidak ditemukan.')),
      );
    }

    final modules = training.effectiveModules;
    final allSubs = store.submissionsForTraining(training.id);
    final pendingCount = store.pendingSubmissionsCountFor(training.id);
    final filteredSubs = switch (_filter) {
      'submitted' =>
        allSubs
            .where((s) => s.status == TrainingSubmissionStatus.submitted)
            .toList(),
      'revision' =>
        allSubs
            .where((s) => s.status == TrainingSubmissionStatus.revision)
            .toList(),
      'passed' =>
        allSubs
            .where((s) => s.status == TrainingSubmissionStatus.passed)
            .toList(),
      _ => allSubs,
    };

    String moduleTitleFor(String id) {
      for (final m in modules) {
        if (m.id == id) return m.title;
      }
      return 'Modul';
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(training.title, style: headingStyle(16)),
              Text(
                '${modules.length} modul · ${allSubs.length} submission',
                style: bodyMutedStyle(size: 11.5),
              ),
            ],
          ),
          bottom: TabBar(
            labelColor: AppColors.brand,
            indicatorColor: AppColors.brand,
            tabs: [
              Tab(text: 'Modul (${modules.length})'),
              Tab(
                text: pendingCount > 0
                    ? 'Penilaian ($pendingCount baru)'
                    : 'Submission (${allSubs.length})',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                PortalPageFrame(
                  maxWidth: 820,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text('Daftar Modul Kelas', style: headingStyle(17)),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: () =>
                                _addOrEditModule(store, training),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text('Tambah Modul'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (modules.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: portalCardDecoration(),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.layers_outlined,
                                size: 32,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Belum ada modul. Tambahkan modul materi atau tugas untuk peserta.',
                                textAlign: TextAlign.center,
                                style: bodyMutedStyle(size: 13),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: portalCardDecoration(elevated: true),
                          child: Column(
                            children: [
                              for (var i = 0; i < modules.length; i++) ...[
                                if (i > 0)
                                  const Divider(
                                    height: 1,
                                    color: AppColors.divider,
                                  ),
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: AppColors.brandSoft,
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.brand,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    modules[i].title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                      modules[i].hasTask
                                          ? 'Materi + Tugas Submission'
                                          : 'Materi',
                                      if (modules[i].materialUrl.isNotEmpty)
                                        'Ada tautan',
                                    ].join(' · '),
                                    style: bodyMutedStyle(size: 12),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (i > 0)
                                        IconButton(
                                          tooltip: 'Geser naik',
                                          icon: const Icon(
                                            Icons.arrow_upward_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            final next =
                                                List<TrainingModule>.from(
                                                  modules,
                                                );
                                            final moved = next.removeAt(i);
                                            next.insert(i - 1, moved);
                                            _saveModules(store, training, next);
                                          },
                                        ),
                                      IconButton(
                                        tooltip: 'Edit modul',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        onPressed: () => _addOrEditModule(
                                          store,
                                          training,
                                          editIndex: i,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus modul',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 19,
                                          color: AppColors.danger,
                                        ),
                                        onPressed: () {
                                          final next =
                                              List<TrainingModule>.from(
                                                modules,
                                              )..removeAt(i);
                                          _saveModules(store, training, next);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                PortalPageFrame(
                  maxWidth: 820,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: Text('Semua (${allSubs.length})'),
                            selected: _filter == 'all',
                            onSelected: (_) => setState(() => _filter = 'all'),
                          ),
                          ChoiceChip(
                            label: Text('Perlu dinilai ($pendingCount)'),
                            selected: _filter == 'submitted',
                            onSelected: (_) =>
                                setState(() => _filter = 'submitted'),
                          ),
                          ChoiceChip(
                            label: const Text('Perlu revisi'),
                            selected: _filter == 'revision',
                            onSelected: (_) =>
                                setState(() => _filter = 'revision'),
                          ),
                          ChoiceChip(
                            label: const Text('Lulus'),
                            selected: _filter == 'passed',
                            onSelected: (_) =>
                                setState(() => _filter = 'passed'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (filteredSubs.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: portalCardDecoration(),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.inbox_outlined,
                                size: 34,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Belum ada tugas yang dikumpulkan pada filter ini.',
                                textAlign: TextAlign.center,
                                style: bodyMutedStyle(size: 13),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final sub in filteredSubs) ...[
                          _SubmissionAdminCard(
                            submission: sub,
                            moduleTitle: moduleTitleFor(sub.moduleId),
                            onOpenAttachment: sub.hasAttachment
                                ? () => _openAttachment(store, sub)
                                : null,
                            onOpenLink: sub.linkUrl.isNotEmpty
                                ? () => _openLink(sub.linkUrl)
                                : null,
                            onGrade: () => _gradeSubmission(store, sub),
                          ),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmissionAdminCard extends StatelessWidget {
  const _SubmissionAdminCard({
    required this.submission,
    required this.moduleTitle,
    required this.onGrade,
    this.onOpenAttachment,
    this.onOpenLink,
  });

  final TrainingSubmission submission;
  final String moduleTitle;
  final VoidCallback onGrade;
  final VoidCallback? onOpenAttachment;
  final VoidCallback? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final bg = switch (submission.status) {
      TrainingSubmissionStatus.passed => AppColors.emeraldSoft,
      TrainingSubmissionStatus.revision => AppColors.amberSoft,
      TrainingSubmissionStatus.submitted => AppColors.blueSoft,
    };
    final fg = switch (submission.status) {
      TrainingSubmissionStatus.passed => AppColors.emerald,
      TrainingSubmissionStatus.revision => AppColors.amber,
      TrainingSubmissionStatus.submitted => AppColors.blue,
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: portalCardDecoration(elevated: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: AppColors.brandSoft,
                child: Text(
                  submission.userName
                      .trim()
                      .split(RegExp(r'\s+'))
                      .where((p) => p.isNotEmpty)
                      .take(2)
                      .map((p) => p[0].toUpperCase())
                      .join(),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      submission.userName,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      moduleTitle,
                      style: bodyMutedStyle(size: 12, color: AppColors.brand),
                    ),
                  ],
                ),
              ),
              _InfoPill(
                label: submission.score != null
                    ? '${submission.status.label} · ${submission.score}'
                    : submission.status.label,
                bg: bg,
                fg: fg,
              ),
            ],
          ),
          if (submission.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              submission.note,
              style: bodyMutedStyle(size: 13, color: AppColors.textPrimary),
            ),
          ],
          if (submission.feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Feedback: ${submission.feedback}',
              style: bodyMutedStyle(size: 12.5, color: fg),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onOpenAttachment != null)
                OutlinedButton.icon(
                  onPressed: onOpenAttachment,
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: Text(
                    submission.fileName.isNotEmpty
                        ? submission.fileName
                        : 'Lihat berkas',
                  ),
                ),
              if (onOpenLink != null)
                OutlinedButton.icon(
                  onPressed: onOpenLink,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Buka tautan'),
                ),
              FilledButton.icon(
                onPressed: onGrade,
                icon: const Icon(Icons.rate_review_outlined, size: 16),
                label: Text(
                  submission.status == TrainingSubmissionStatus.submitted
                      ? 'Nilai Tugas'
                      : 'Ubah Nilai',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradeDialog extends StatefulWidget {
  const _GradeDialog({required this.initial});

  final TrainingSubmission initial;

  @override
  State<_GradeDialog> createState() => _GradeDialogState();
}

class _GradeDialogState extends State<_GradeDialog> {
  late TrainingSubmissionStatus _status;
  late final TextEditingController _scoreCtrl;
  late final TextEditingController _feedbackCtrl;

  @override
  void initState() {
    super.initState();
    _status = widget.initial.status == TrainingSubmissionStatus.submitted
        ? TrainingSubmissionStatus.passed
        : widget.initial.status;
    _scoreCtrl = TextEditingController(
      text: widget.initial.score != null ? '${widget.initial.score}' : '85',
    );
    _feedbackCtrl = TextEditingController(text: widget.initial.feedback);
  }

  @override
  void dispose() {
    _scoreCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Penilaian · ${widget.initial.userName}'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Lulus'),
                  selected: _status == TrainingSubmissionStatus.passed,
                  onSelected: (_) =>
                      setState(() => _status = TrainingSubmissionStatus.passed),
                ),
                ChoiceChip(
                  label: const Text('Perlu revisi'),
                  selected: _status == TrainingSubmissionStatus.revision,
                  onSelected: (_) => setState(
                    () => _status = TrainingSubmissionStatus.revision,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _scoreCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nilai (0 - 100)',
                hintText: '85',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _feedbackCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan / Feedback Penilaian',
                hintText: 'Berikan masukan untuk peserta...',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = int.tryParse(_scoreCtrl.text.trim());
            final clamped = parsed?.clamp(0, 100);
            Navigator.pop(context, (
              status: _status,
              score: clamped,
              feedback: _feedbackCtrl.text.trim(),
            ));
          },
          child: const Text('Simpan Nilai'),
        ),
      ],
    );
  }
}

/// Bottom sheet untuk tambah/edit 1 modul pembelajaran + tugas.
class _ModuleEditorSheet extends StatefulWidget {
  const _ModuleEditorSheet({this.initial});

  final TrainingModule? initial;

  @override
  State<_ModuleEditorSheet> createState() => _ModuleEditorSheetState();
}

class _ModuleEditorSheetState extends State<_ModuleEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _content;
  late final TextEditingController _url;
  late final TextEditingController _taskPrompt;
  late bool _hasTask;

  @override
  void initState() {
    super.initState();
    final m = widget.initial;
    _title = TextEditingController(text: m?.title ?? '');
    _desc = TextEditingController(text: m?.description ?? '');
    _content = TextEditingController(text: m?.materialContent ?? '');
    _url = TextEditingController(text: m?.materialUrl ?? '');
    _taskPrompt = TextEditingController(text: m?.taskPrompt ?? '');
    _hasTask = m?.hasTask ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _content.dispose();
    _url.dispose();
    _taskPrompt.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final id = widget.initial?.id.isNotEmpty == true
        ? widget.initial!.id
        : 'mod-${DateTime.now().microsecondsSinceEpoch}';
    Navigator.pop(
      context,
      TrainingModule(
        id: id,
        title: _title.text.trim(),
        description: _desc.text.trim(),
        materialContent: _content.text.trim(),
        materialUrl: _url.text.trim(),
        hasTask: _hasTask,
        taskPrompt: _hasTask ? _taskPrompt.text.trim() : '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + inset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null ? 'Tambah Modul' : 'Edit Modul',
                style: headingStyle(18),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Judul modul *',
                  hintText: 'Contoh: 1. Pengenalan Flutter & Widget',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Judul modul wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _desc,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi singkat (opsional)',
                  hintText: 'Ringkasan materi modul ini',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _content,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Isi materi belajar',
                  hintText: 'Tuliskan penjelasan materi atau poin penting...',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Tautan Video / Slide / PDF (opsional)',
                  hintText: 'https://...',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sertakan Tugas / Submission'),
                subtitle: const Text(
                  'Peserta bisa mengumpulkan catatan, link, atau file untuk dinilai.',
                ),
                value: _hasTask,
                onChanged: (v) => setState(() => _hasTask = v),
              ),
              if (_hasTask) ...[
                const SizedBox(height: 6),
                TextFormField(
                  controller: _taskPrompt,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Instruksi tugas untuk peserta',
                    hintText:
                        'Contoh: Buat UI profil lalu unggah link repo atau screenshot PNG/PDF.',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _save,
                child: const Text('Simpan Modul'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Formulir tambah / edit kelas pelatihan beserta daftar modulnya.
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
  late List<TrainingModule> _modules;
  late bool _darkBanner;
  late String _flyerData;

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
    _modules = List<TrainingModule>.from(t?.effectiveModules ?? const []);
    _darkBanner = t?.darkBanner ?? true;
    _flyerData = t?.flyerData ?? '';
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
    super.dispose();
  }

  Future<void> _editModule({int? index}) async {
    final result = await showModalBottomSheet<TrainingModule>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _ModuleEditorSheet(initial: index != null ? _modules[index] : null),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index != null) {
        _modules[index] = result;
      } else {
        _modules.add(result);
      }
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final title = _title.text.trim();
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
        lessonsCount: _modules.length,
        summary: _summary.text.trim(),
        syllabus: [for (final m in _modules) m.title],
        modules: _modules,
        flyerData: _flyerData,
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
                        labelText: 'Judul kelas pelatihan *',
                        hintText: 'Contoh: Belajar Coding Flutter',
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
                    const SizedBox(height: 16),
                    FlyerPickerField(
                      initialData: _flyerData,
                      onChanged: (data) => _flyerData = data,
                      hint: 'Punya poster/flyer pelatihan? Unggah di sini (opsional).',
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Text(
                          'Modul & Tugas (${_modules.length})',
                          style: headingStyle(16),
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: () => _editModule(),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Tambah Modul'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_modules.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: portalCardDecoration(),
                        child: Text(
                          'Belum ada modul. Tekan "Tambah Modul" untuk menambah materi dan tugas submission.',
                          style: bodyMutedStyle(size: 12.5),
                        ),
                      )
                    else
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: portalCardDecoration(),
                        child: Column(
                          children: [
                            for (var i = 0; i < _modules.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  color: AppColors.divider,
                                ),
                              ListTile(
                                title: Text(
                                  _modules[i].title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  _modules[i].hasTask
                                      ? 'Materi + Tugas Submission'
                                      : 'Materi',
                                  style: bodyMutedStyle(size: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit modul',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      onPressed: () => _editModule(index: i),
                                    ),
                                    IconButton(
                                      tooltip: 'Hapus modul',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: AppColors.danger,
                                      ),
                                      onPressed: () =>
                                          setState(() => _modules.removeAt(i)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _submit,
                      child: Text(
                        _isEdit ? 'Simpan perubahan' : 'Publikasikan kelas',
                      ),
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
