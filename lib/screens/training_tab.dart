import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

class TrainingTab extends StatelessWidget {
  const TrainingTab({required this.trainings, super.key});

  final List<TrainingItem> trainings;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: isDesktop ? 960 : 680,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 24 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pelatihan Kompetensi', style: headingStyle(24)),
              const SizedBox(height: 6),
              Text(
                'Pasukan Alumni Class: pelajari modul, kumpulkan tugas, dan pantau penilaian langsung dari mentor.',
                style: bodyMutedStyle(size: 13),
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
                        size: 40,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada kelas pelatihan',
                        style: headingStyle(17),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kelas kompetensi resmi dari PAMAS akan tampil di sini.',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 13),
                      ),
                    ],
                  ),
                )
              else if (isDesktop)
                for (var i = 0; i < trainings.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TrainingBannerCard(
                          training: trainings[i],
                          showProgress: true,
                          progressOverride: store.progressForTraining(
                            trainings[i],
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  TrainingDetailPage(training: trainings[i]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: i + 1 < trainings.length
                            ? TrainingBannerCard(
                                training: trainings[i + 1],
                                showProgress: true,
                                progressOverride: store.progressForTraining(
                                  trainings[i + 1],
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => TrainingDetailPage(
                                      training: trainings[i + 1],
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox(),
                      ),
                    ],
                  ),
                ]
              else
                for (final item in trainings) ...[
                  TrainingBannerCard(
                    training: item,
                    showProgress: true,
                    progressOverride: store.progressForTraining(item),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TrainingDetailPage(training: item),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Detail kelas pelatihan: ringkasan, daftar modul interaktif, status tugas,
/// dan tombol lanjut belajar.
class TrainingDetailPage extends StatelessWidget {
  const TrainingDetailPage({required this.training, super.key});

  final TrainingItem training;

  TrainingItem _liveTraining(PortalStore store) {
    for (final t in store.trainings) {
      if (t.id == training.id) return t;
    }
    return training;
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final item = _liveTraining(store);
    final modules = item.effectiveModules;
    final completedIds = store.completedModulesFor(item.id);
    final progress = store.progressForTraining(item);
    final isDark = item.darkBanner;
    final registered = store.isRegisteredForTraining(item.id);

    TrainingModule? nextModule;
    for (final m in modules) {
      if (!completedIds.contains(m.id)) {
        nextModule = m;
        break;
      }
    }
    nextModule ??= modules.isNotEmpty ? modules.first : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Detail Pelatihan', style: headingStyle(18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PortalPageFrame(
            maxWidth: 820,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: isDark
                      ? portalHeroDecoration()
                      : portalCardDecoration(
                          color: AppColors.bannerLight,
                          borderColor: AppColors.brandBorder,
                          elevated: true,
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Kelas PAMAS · ${item.category}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFFF9C9CF)
                                    : AppColors.accent,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (isDark ? Colors.white : AppColors.brand)
                                      .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.badgeLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : AppColors.brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        item.title,
                        style: headingStyle(
                          22,
                          color: isDark ? Colors.white : AppColors.brand,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        [
                          if (item.instructor.isNotEmpty) item.instructor,
                          if (item.duration.isNotEmpty) item.duration,
                          '${modules.length} Modul',
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? const Color(0xE6FFFFFF)
                              : AppColors.textSecondary,
                        ),
                      ),
                      if (modules.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor:
                                (isDark ? Colors.white : AppColors.brand)
                                    .withValues(alpha: 0.22),
                            color: isDark ? Colors.white : AppColors.brand,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${(progress * 100).round()}% selesai (${completedIds.length}/${modules.length} modul)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xE6FFFFFF)
                                : AppColors.brand,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (decodeBase64Image(item.flyerData) case final flyer?) ...[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: Image.memory(
                      flyer,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Text('Ringkasan Kelas', style: headingStyle(17)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: portalCardDecoration(elevated: true),
                  child: Text(
                    item.summary.trim().isNotEmpty
                        ? item.summary
                        : 'Instruktur belum menambahkan deskripsi ringkas. Pilih modul di bawah untuk mulai belajar dan mengumpulkan tugas.',
                    style: bodyMutedStyle(
                      size: 13.5,
                      color: item.summary.trim().isNotEmpty
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      'Modul & Tugas (${modules.length} Modul)',
                      style: headingStyle(17),
                    ),
                    const Spacer(),
                    if (modules.any((m) => m.hasTask))
                      Text(
                        '${modules.where((m) => m.hasTask).length} tugas',
                        style: bodyMutedStyle(
                          size: 12,
                          color: AppColors.brand,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (modules.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: portalCardDecoration(),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.layers_outlined,
                          size: 30,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Belum ada modul pada kelas ini.',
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
                            const Divider(height: 1, color: AppColors.divider),
                          _ModuleListTile(
                            index: i,
                            module: modules[i],
                            completed: completedIds.contains(modules[i].id),
                            submission: store.mySubmissionFor(
                              item.id,
                              modules[i].id,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TrainingModulePage(
                                  trainingId: item.id,
                                  trainingTitle: item.title,
                                  module: modules[i],
                                ),
                              ),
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
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: registered
              ? _registeredBottomBar(context, item, nextModule, progress)
              : SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    key: const Key('training-register'),
                    onPressed: () => _confirmRegister(context, item),
                    icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                    label: const Text(
                      'Daftar Pelatihan',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _registeredBottomBar(
    BuildContext context,
    TrainingItem item,
    TrainingModule? nextModule,
    double progress,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(
              Icons.verified_rounded,
              size: 16,
              color: AppColors.emerald,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Anda sudah terdaftar di pelatihan ini.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.emerald,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _confirmCancel(context, item),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('Batal daftar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 50,
          width: double.infinity,
          child: FilledButton(
            onPressed: nextModule == null
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TrainingModulePage(
                        trainingId: item.id,
                        trainingTitle: item.title,
                        module: nextModule,
                      ),
                    ),
                  ),
            child: Text(
              nextModule == null
                  ? 'Modul Belum Tersedia'
                  : progress >= 1.0
                  ? 'Tinjau Ulang Modul'
                  : 'Buka Modul: ${nextModule.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Pendaftaran dua langkah (#4): konfirmasi lalu verifikasi dengan centang,
  /// agar tidak mendaftar tanpa sengaja.
  Future<void> _confirmRegister(BuildContext context, TrainingItem item) async {
    final can = await ensureCanParticipate(
      context,
      reason: 'Masuk sebagai anggota terverifikasi untuk mendaftar pelatihan.',
    );
    if (!can || !context.mounted) return;

    // Langkah 1: konfirmasi ringkasan.
    final lanjut = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const MascotDialogTitle(
          title: 'Daftar pelatihan?',
          action: MascotAction.semangatLompat,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '${item.instructor} · ${item.duration}',
              style: bodyMutedStyle(size: 12.5),
            ),
            const SizedBox(height: 10),
            Text(
              'Anda akan terdaftar sebagai peserta pelatihan ini.',
              style: bodyMutedStyle(size: 12.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('training-register-next'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
    if (lanjut != true || !context.mounted) return;

    // Langkah 2: verifikasi dengan centang (pencegah pendaftaran tak sengaja).
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        var checked = false;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: MascotDialogTitle(
              title: 'Verifikasi pendaftaran',
              subtitle: MascotAction.yakin.caption,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Centang untuk mengonfirmasi pendaftaran "${item.title}".',
                  style: bodyMutedStyle(size: 12.5),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  key: const Key('training-register-check'),
                  value: checked,
                  onChanged: (v) => setLocal(() => checked = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Saya yakin ingin mendaftar pelatihan ini.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                key: const Key('training-register-submit'),
                onPressed: checked ? () => Navigator.of(ctx).pop(true) : null,
                child: const Text('Kirim Pendaftaran'),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed != true || !context.mounted) return;

    final res = await PortalScope.read(context).registerForTraining(item.id);
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      res.ok
          ? 'Pendaftaran pelatihan berhasil dikirim.'
          : 'Gagal mendaftar pelatihan. Coba lagi.',
    );
  }

  Future<void> _confirmCancel(BuildContext context, TrainingItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: MascotDialogTitle(
          title: 'Batalkan pendaftaran?',
          subtitle: MascotAction.yakin.caption,
        ),
        content: Text(
          'Pendaftaran Anda di "${item.title}" akan dibatalkan.',
          style: bodyMutedStyle(size: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final res = await PortalScope.read(
      context,
    ).registerForTraining(item.id, register: false);
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      res.ok ? 'Pendaftaran dibatalkan.' : 'Gagal membatalkan. Coba lagi.',
    );
  }
}

class _ModuleListTile extends StatelessWidget {
  const _ModuleListTile({
    required this.index,
    required this.module,
    required this.completed,
    required this.submission,
    required this.onTap,
  });

  final int index;
  final TrainingModule module;
  final bool completed;
  final TrainingSubmission? submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sub = submission;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: completed ? AppColors.emeraldSoft : AppColors.brandSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: completed
                      ? AppColors.emerald.withValues(alpha: 0.3)
                      : AppColors.brandBorder,
                ),
              ),
              alignment: Alignment.center,
              child: completed
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: AppColors.emerald,
                    )
                  : Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    module.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (module.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      module.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: bodyMutedStyle(size: 12),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _MiniTag(
                        label: 'Materi',
                        bg: AppColors.tagBg,
                        fg: AppColors.textSecondary,
                      ),
                      if (module.hasTask)
                        _MiniTag(
                          label: sub == null
                              ? 'Ada Tugas'
                              : sub.score != null
                              ? '${sub.status.label} · Nilai ${sub.score}'
                              : sub.status.label,
                          bg: switch (sub?.status) {
                            TrainingSubmissionStatus.passed =>
                              AppColors.emeraldSoft,
                            TrainingSubmissionStatus.revision =>
                              AppColors.amberSoft,
                            TrainingSubmissionStatus.submitted =>
                              AppColors.blueSoft,
                            null => AppColors.brandSoft,
                          },
                          fg: switch (sub?.status) {
                            TrainingSubmissionStatus.passed =>
                              AppColors.emerald,
                            TrainingSubmissionStatus.revision => AppColors.amber,
                            TrainingSubmissionStatus.submitted => AppColors.blue,
                            null => AppColors.brand,
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

/// Ruang belajar per modul: materi, link, checklist selesai, pengumpulan
/// tugas (submission), dan hasil penilaian mentor.
class TrainingModulePage extends StatefulWidget {
  const TrainingModulePage({
    required this.trainingId,
    required this.trainingTitle,
    required this.module,
    super.key,
  });

  final String trainingId;
  final String trainingTitle;
  final TrainingModule module;

  @override
  State<TrainingModulePage> createState() => _TrainingModulePageState();
}

class _TrainingModulePageState extends State<TrainingModulePage> {
  final _noteCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  PickedDocumentFile? _pickedFile;
  bool _submitting = false;
  bool _seededFromExisting = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  TrainingModule _liveModule(PortalStore store) {
    for (final t in store.trainings) {
      if (t.id == widget.trainingId) {
        for (final m in t.effectiveModules) {
          if (m.id == widget.module.id) return m;
        }
      }
    }
    return widget.module;
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await Clipboard.setData(ClipboardData(text: rawUrl));
      if (mounted) {
        showPortalSnackBar(context, 'Tautan disalin ke clipboard.');
      }
    }
  }

  Future<void> _pickFile() async {
    try {
      final picked = await pickDocumentFile();
      if (picked != null && mounted) {
        setState(() => _pickedFile = picked);
      }
    } on FormatException catch (e) {
      if (mounted) showPortalSnackBar(context, e.message);
    } catch (e) {
      if (mounted) showPortalSnackBar(context, 'Gagal memilih berkas: $e');
    }
  }

  Future<void> _openSubmissionAttachment(
    PortalStore store,
    TrainingSubmission sub,
  ) async {
    final loaded = await store.loadSubmissionFile(widget.trainingId, sub);
    if (!mounted) return;
    if (loaded == null || loaded.fileData.isEmpty) {
      showPortalSnackBar(context, 'Berkas tugas tidak ditemukan.');
      return;
    }
    final bytes = base64Decode(loaded.fileData);
    await openDocumentBytes(
      bytes: bytes,
      fileName: loaded.fileName.isEmpty ? 'tugas' : loaded.fileName,
      mimeType: loaded.mimeType,
    );
  }

  Future<void> _submitTask(
    PortalStore store,
    TrainingSubmission? existing,
  ) async {
    final ok = await ensureCanParticipate(
      context,
      reason: 'Masuk sebagai anggota terverifikasi untuk mengirim tugas.',
    );
    if (!ok || !mounted) return;

    setState(() => _submitting = true);
    final picked = _pickedFile;
    final err = await store.submitTrainingTask(
      trainingId: widget.trainingId,
      moduleId: widget.module.id,
      note: _noteCtrl.text,
      linkUrl: _linkCtrl.text,
      fileName: picked?.name ?? '',
      mimeType: picked?.mimeType ?? '',
      sizeBytes: picked?.bytes.length ?? 0,
      fileData: picked != null ? base64Encode(picked.bytes) : '',
      keepExistingFile: picked == null && (existing?.hasAttachment ?? false),
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (err == null) _pickedFile = null;
    });
    showPortalSnackBar(context, err ?? 'Tugas berhasil dikirim.');
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final module = _liveModule(store);
    final completed = store
        .completedModulesFor(widget.trainingId)
        .contains(module.id);
    final sub = store.mySubmissionFor(widget.trainingId, module.id);
    if (!_seededFromExisting && sub != null) {
      _seededFromExisting = true;
      _noteCtrl.text = sub.note;
      _linkCtrl.text = sub.linkUrl;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(module.title, style: headingStyle(16)),
            Text(widget.trainingTitle, style: bodyMutedStyle(size: 11.5)),
          ],
        ),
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
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: portalCardDecoration(elevated: true),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.menu_book_rounded,
                            size: 19,
                            color: AppColors.brand,
                          ),
                          const SizedBox(width: 8),
                          Text('Materi Pembelajaran', style: headingStyle(16)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (module.description.isNotEmpty) ...[
                        Text(
                          module.description,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        module.materialContent.isNotEmpty
                            ? module.materialContent
                            : (module.materialUrl.isNotEmpty
                                  ? 'Materi tersedia pada tautan di bawah.'
                                  : 'Pelajari modul ini bersama mentor di kelas.'),
                        style: bodyMutedStyle(
                          size: 13.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (module.materialUrl.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () => _openExternalUrl(module.materialUrl),
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: const Text('Buka Tautan Materi / Video'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppColors.divider),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: completed
                            ? OutlinedButton.icon(
                                onPressed: () async {
                                  final ok = await ensureSignedIn(
                                    context,
                                    reason:
                                        'Masuk untuk menyimpan progres belajar.',
                                  );
                                  if (!ok || !mounted) return;
                                  await store.toggleModuleCompleted(
                                    widget.trainingId,
                                    module.id,
                                    completed: false,
                                  );
                                },
                                icon: const Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: AppColors.emerald,
                                ),
                                label: const Text(
                                  'Modul Selesai (Klik untuk batalkan)',
                                  style: TextStyle(color: AppColors.emerald),
                                ),
                              )
                            : FilledButton.icon(
                                onPressed: () async {
                                  final ok = await ensureSignedIn(
                                    context,
                                    reason:
                                        'Masuk untuk menandai modul selesai.',
                                  );
                                  if (!ok || !mounted) return;
                                  await store.toggleModuleCompleted(
                                    widget.trainingId,
                                    module.id,
                                    completed: true,
                                  );
                                  if (context.mounted) {
                                    showPortalSnackBar(
                                      context,
                                      'Modul ditandai selesai.',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.check_rounded, size: 18),
                                label: const Text('Tandai Modul Selesai'),
                              ),
                      ),
                    ],
                  ),
                ),
                if (module.hasTask) ...[
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: portalCardDecoration(elevated: true),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.assignment_turned_in_rounded,
                              size: 19,
                              color: AppColors.brand,
                            ),
                            const SizedBox(width: 8),
                            Text('Tugas & Submission', style: headingStyle(16)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          module.taskPrompt.isNotEmpty
                              ? module.taskPrompt
                              : 'Kerjakan tugas modul ini lalu kumpulkan jawaban, tautan, atau berkas di bawah.',
                          style: bodyMutedStyle(
                            size: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (sub != null) ...[
                          const SizedBox(height: 14),
                          _GradeBanner(
                            submission: sub,
                            onOpenFile: sub.hasAttachment
                                ? () => _openSubmissionAttachment(store, sub)
                                : null,
                            onOpenLink: sub.linkUrl.isNotEmpty
                                ? () => _openExternalUrl(sub.linkUrl)
                                : null,
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          controller: _noteCtrl,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Jawaban / Catatan Submission',
                            hintText:
                                'Tuliskan ringkasan pekerjaan atau jawabanmu...',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _linkCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'Tautan Tugas (opsional)',
                            hintText: 'https://github.com/... atau Google Drive',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _submitting ? null : _pickFile,
                              icon: const Icon(Icons.attach_file_rounded, size: 17),
                              label: Text(
                                _pickedFile != null
                                    ? _pickedFile!.name
                                    : (sub != null && sub.hasAttachment
                                          ? 'Ganti berkas (${sub.fileName})'
                                          : 'Lampirkan PDF / Gambar'),
                              ),
                            ),
                            if (_pickedFile != null)
                              IconButton(
                                tooltip: 'Hapus lampiran dipilih',
                                onPressed: () =>
                                    setState(() => _pickedFile = null),
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _submitTask(store, sub),
                            icon: _submitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded, size: 17),
                            label: Text(
                              sub == null ? 'Kirim Tugas' : 'Kirim Ulang Tugas',
                            ),
                          ),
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
    );
  }
}

class _GradeBanner extends StatelessWidget {
  const _GradeBanner({
    required this.submission,
    this.onOpenFile,
    this.onOpenLink,
  });

  final TrainingSubmission submission;
  final VoidCallback? onOpenFile;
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Status: ${submission.status.label}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              const Spacer(),
              if (submission.score != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: fg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Nilai ${submission.score}/100',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          if (submission.feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Feedback${submission.gradedBy.isNotEmpty ? ' (${submission.gradedBy})' : ''}: ${submission.feedback}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (onOpenFile != null || onOpenLink != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (onOpenFile != null)
                  TextButton.icon(
                    onPressed: onOpenFile,
                    icon: const Icon(Icons.description_outlined, size: 16),
                    label: Text(
                      submission.fileName.isNotEmpty
                          ? submission.fileName
                          : 'Lihat berkas terkirim',
                    ),
                  ),
                if (onOpenLink != null)
                  TextButton.icon(
                    onPressed: onOpenLink,
                    icon: const Icon(Icons.link_rounded, size: 16),
                    label: const Text('Buka tautan terkirim'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
