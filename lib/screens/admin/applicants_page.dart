import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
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
