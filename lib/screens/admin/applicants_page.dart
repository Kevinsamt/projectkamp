import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/applicant_bundle.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Daftar pelamar per lowongan untuk admin & staff: lihat siapa yang melamar
/// dan ubah status lamaran (status ikut terlihat oleh anggota di tab Lamaran).
class ApplicantsPage extends StatefulWidget {
  const ApplicantsPage({super.key});

  @override
  State<ApplicantsPage> createState() => _ApplicantsPageState();
}

class _ApplicantsPageState extends State<ApplicantsPage> {
  static const _statuses = ['Terkirim', 'Ditinjau', 'Review HR'];

  late Future<List<JobApplicant>> _future;

  @override
  void initState() {
    super.initState();
    _future = PortalScope.read(context).fetchApplicants();
  }

  void _reload() {
    setState(() {
      _future = PortalScope.read(context).fetchApplicants();
    });
  }

  Future<void> _setStatus(JobApplicant a, String status) async {
    final store = PortalScope.read(context);
    var ok = await store.updateApplicationStatus(
      userId: a.userId,
      jobId: a.jobId,
      status: status,
    );
    // Server lambat kadang membuat permintaan time-out walau perubahan sudah
    // tersimpan. Cek ulang ke server sebelum menyatakan gagal, supaya tidak
    // keliru menampilkan "Gagal" padahal status sudah berubah.
    List<JobApplicant>? fresh;
    if (!ok) {
      fresh = await store.fetchApplicants();
      final match = fresh
          .where((x) => x.userId == a.userId && x.jobId == a.jobId)
          .cast<JobApplicant?>()
          .firstWhere((_) => true, orElse: () => null);
      if (match != null && match.status == status) ok = true;
    }
    if (!mounted) return;
    showPortalSnackBar(
      context,
      ok ? 'Status lamaran diperbarui.' : 'Gagal memperbarui status.',
    );
    if (ok) {
      if (fresh != null) {
        setState(() => _future = Future.value(fresh));
      } else {
        _reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Pelamar lowongan', style: headingStyle(18)),
        actions: [
          IconButton(
            tooltip: 'Segarkan',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded, color: AppColors.brand),
          ),
        ],
      ),
      body: FutureBuilder<List<JobApplicant>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final apps = snap.data ?? const [];
          if (apps.isEmpty) {
            return _Empty(
              message: PortalScope.read(context).userApi == null
                  ? 'Daftar pelamar hanya tersedia saat terhubung ke server.'
                  : 'Belum ada anggota yang melamar lowongan.',
            );
          }
          // Kelompokkan per lowongan.
          final byJob = <String, List<JobApplicant>>{};
          for (final a in apps) {
            byJob.putIfAbsent(a.jobId, () => []).add(a);
          }
          final jobIds = byJob.keys.toList();
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            itemCount: jobIds.length,
            itemBuilder: (context, i) {
              final list = byJob[jobIds[i]]!;
              final first = list.first;
              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                decoration: portalCardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            first.jobTitle.isEmpty
                                ? 'Lowongan'
                                : first.jobTitle,
                            style: headingStyle(15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${first.company} · ${list.length} pelamar',
                            style: bodyMutedStyle(size: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                    for (final a in list)
                      _ApplicantTile(
                        applicant: a,
                        statuses: _statuses,
                        onStatus: (st) => _setStatus(a, st),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ApplicantTile extends StatelessWidget {
  const _ApplicantTile({
    required this.applicant,
    required this.statuses,
    required this.onStatus,
  });

  final JobApplicant applicant;
  final List<String> statuses;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    final a = applicant;
    final locked =
        a.stepIndex >= 2 ||
        a.status == 'Wawancara' ||
        a.status == 'Diterima' ||
        a.status == 'Ditolak' ||
        a.status == 'Tidak diterima';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.brandSoft,
            child: Text(
              initialsOf(a.applicantName),
              style: const TextStyle(
                color: AppColors.brand,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.applicantName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (a.applicantUniversity.isNotEmpty)
                  Text(a.applicantUniversity, style: bodyMutedStyle(size: 12)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _StatusChip(status: a.status),
                    if (a.appliedAt.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(a.appliedAt, style: bodyMutedStyle(size: 11.5)),
                    ],
                  ],
                ),
                if (a.appliedAtFull.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.event_outlined,
                        size: 13,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Dikirim ${a.appliedAtFull}',
                          style: bodyMutedStyle(size: 11.5),
                        ),
                      ),
                    ],
                  ),
                ],
                _ApplicantActions(applicant: a),
              ],
            ),
          ),
          locked
              ? const Tooltip(
                  message: 'Tahap wawancara — terkunci',
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.lock_outline_rounded, size: 20),
                  ),
                )
              : PopupMenuButton<String>(
                  tooltip: 'Ubah status',
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  onSelected: onStatus,
                  itemBuilder: (_) => [
                    for (final st in statuses)
                      PopupMenuItem(
                        value: st,
                        child: Row(
                          children: [
                            Icon(
                              st == a.status
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: st == a.status
                                  ? AppColors.brand
                                  : AppColors.textMuted,
                            ),
                            const SizedBox(width: 10),
                            Text(st),
                          ],
                        ),
                      ),
                  ],
                ),
        ],
      ),
    );
  }
}

/// Baris aksi pelamar: penanda surat lamaran + tombol unduh berkas PDF.
class _ApplicantActions extends StatefulWidget {
  const _ApplicantActions({required this.applicant});

  final JobApplicant applicant;

  @override
  State<_ApplicantActions> createState() => _ApplicantActionsState();
}

class _ApplicantActionsState extends State<_ApplicantActions> {
  bool _busy = false;

  static String _safe(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? 'berkas' : cleaned;
  }

  static String _kindLabel(UserDocumentKind kind) => switch (kind) {
    UserDocumentKind.cv => 'CV',
    UserDocumentKind.portfolio => 'Portofolio',
    UserDocumentKind.certificate => 'Sertifikat',
  };

  /// Susun model profil terstruktur untuk dicetak sebagai CV berformat ATS.
  static ApplicantAtsProfile _buildAtsProfile(
    JobApplicant a,
    PortalUser? u,
    List<({String kind, String title, String url})> docLinks,
    List<String> certTitles,
  ) {
    Uint8List? avatarBytes;
    if (u != null && u.avatarData.isNotEmpty) {
      try {
        avatarBytes = base64Decode(u.avatarData);
      } catch (_) {}
    }
    return ApplicantAtsProfile(
      name: a.applicantName,
      email: u?.email ?? '',
      whatsapp: u != null && u.whatsapp.isNotEmpty
          ? u.whatsapp
          : a.applicantWhatsapp,
      city: u?.city ?? '',
      education: u?.education ?? '',
      university: u != null && u.university.isNotEmpty
          ? u.university
          : a.applicantUniversity,
      graduationYear: u?.graduationYear ?? '',
      skills: u?.skills ?? '',
      experience: u?.experience ?? '',
      experiences: [
        for (final e in u?.experiences ?? const <ExperienceItem>[])
          (
            category: e.category,
            role: e.role,
            organization: e.organization,
            period: e.period,
            description: e.description,
          ),
      ],
      summary: u?.summary ?? '',
      workPreference: u?.workPreference ?? '',
      avatarBytes: avatarBytes,
      portfolioLinks: [
        for (final p in u?.portfolio ?? const <PortfolioItem>[])
          (title: p.title, url: p.url),
      ],
      documentLinks: docLinks,
      certificateTitles: certTitles,
      jobTitle: a.jobTitle,
      company: a.company,
      status: a.status,
      appliedAt: a.appliedAt,
      coverLetterName: a.hasCoverLetter ? a.coverLetterName : '',
    );
  }

  Future<void> _appendUserDocs(
    PortalStore store,
    String userId,
    List<UserDocument> docs,
    List<BundleSource> sources,
    List<({String kind, String title, String url})> docLinks,
  ) async {
    for (final d in docs) {
      if (d.isLinkOnly) {
        if (d.url.isNotEmpty) {
          docLinks.add((kind: _kindLabel(d.kind), title: d.title, url: d.url));
        }
        continue;
      }
      if (!d.hasFile) continue;
      final full = await store.loadDocumentFile(userId, d);
      if (full == null || full.data.isEmpty) {
        final link = (full ?? d).url;
        if (link.isNotEmpty) {
          docLinks.add((kind: _kindLabel(d.kind), title: d.title, url: link));
        }
        continue;
      }
      try {
        sources.add(
          BundleSource(bytes: base64Decode(full.data), isPdf: full.isPdf),
        );
      } catch (_) {}
    }
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final store = PortalScope.read(context);
    final a = widget.applicant;
    try {
      final cvSources = <BundleSource>[];
      final trailingSources = <BundleSource>[];
      final docLinks = <({String kind, String title, String url})>[];
      final user = store.userById(a.userId);
      final docs = user?.documents ?? const <UserDocument>[];

      // 1. Berkas CV diletakkan paling depan bila pelamar mengunggahnya.
      await _appendUserDocs(
        store,
        a.userId,
        docs.where((d) => d.kind == UserDocumentKind.cv).toList(),
        cvSources,
        docLinks,
      );

      // 2. Surat lamaran kerja (PDF) bila dilampirkan.
      if (a.hasCoverLetter) {
        final cover = await store.fetchApplicantCoverLetter(a.userId, a.jobId);
        if (cover != null && cover.data.isNotEmpty) {
          try {
            trailingSources.add(
              BundleSource(bytes: base64Decode(cover.data), isPdf: true),
            );
          } catch (_) {}
        }
      }

      // 3. Lanjut ke portofolio sampai sertifikat.
      await _appendUserDocs(
        store,
        a.userId,
        docs.where((d) => d.kind == UserDocumentKind.portfolio).toList(),
        trailingSources,
        docLinks,
      );
      await _appendUserDocs(
        store,
        a.userId,
        docs.where((d) => d.kind == UserDocumentKind.certificate).toList(),
        trailingSources,
        docLinks,
      );

      final certTitles = [
        for (final d in docs)
          if (d.kind == UserDocumentKind.certificate && d.title.trim().isNotEmpty)
            d.title.trim(),
      ];

      final pdf = await buildApplicantBundlePdf(
        cvDocuments: cvSources,
        documents: trailingSources,
        profile: _buildAtsProfile(a, user, docLinks, certTitles),
      );
      final totalDocs = cvSources.length + trailingSources.length;
      final fname = 'berkas-${_safe(a.applicantName)}.pdf';
      final ok = await openDocumentBytes(
        bytes: pdf,
        fileName: fname,
        mimeType: 'application/pdf',
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'PDF "$fname" disiapkan ($totalDocs lampiran + profil ATS).'
                : 'Gagal menyiapkan PDF.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Gagal menyiapkan PDF.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.applicant;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          if (a.hasCoverLetter) ...[
            const Icon(
              Icons.description_rounded,
              size: 14,
              color: AppColors.teal,
            ),
            const SizedBox(width: 4),
            const Text(
              'Surat lamaran',
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.teal,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 12),
          ],
          SizedBox(
            height: 30,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _download,
              icon: _busy
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 15),
              label: Text(_busy ? 'Menyiapkan…' : 'Unduh PDF'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.brand,
                side: const BorderSide(color: AppColors.brandBorder),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'Diterima' => (AppColors.emeraldSoft, AppColors.emerald),
      'Ditolak' => (AppColors.dangerSoft, AppColors.danger),
      'Wawancara' || 'Ditinjau' => (AppColors.amberSoft, AppColors.amber),
      _ => (AppColors.tagBg, AppColors.tagText),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.how_to_reg_outlined,
              size: 44,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: bodyMutedStyle(size: 13.5),
            ),
          ],
        ),
      ),
    );
  }
}
