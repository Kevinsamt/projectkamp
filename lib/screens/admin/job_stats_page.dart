import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Statistik lowongan untuk admin & staff: berapa anggota yang melihat,
/// menyimpan, dan melamar tiap lowongan, plus sebaran tahap lamaran.
/// Bahan laporan ke perusahaan mitra.
class JobStatsPage extends StatefulWidget {
  const JobStatsPage({super.key});

  @override
  State<JobStatsPage> createState() => _JobStatsPageState();
}

class _JobStatsPageState extends State<JobStatsPage> {
  late Future<List<JobStat>> _future;

  @override
  void initState() {
    super.initState();
    _future = PortalScope.read(context).fetchJobStats();
  }

  void _reload() {
    setState(() => _future = PortalScope.read(context).fetchJobStats());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Statistik lowongan', style: headingStyle(18)),
        actions: [
          IconButton(
            tooltip: 'Segarkan',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded, color: AppColors.brand),
          ),
        ],
      ),
      body: FutureBuilder<List<JobStat>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final stats = [...?snap.data]
            ..sort((a, b) {
              final byApps = b.applicants.compareTo(a.applicants);
              return byApps != 0 ? byApps : b.views.compareTo(a.views);
            });
          if (stats.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Belum ada lowongan untuk dihitung.',
                  textAlign: TextAlign.center,
                  style: bodyMutedStyle(size: 13.5),
                ),
              ),
            );
          }
          int sum(int Function(JobStat) f) =>
              stats.fold(0, (total, s) => total + f(s));
          final width = MediaQuery.sizeOf(context).width;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              width >= 900 ? (width - 860) / 2 : 16,
              16,
              width >= 900 ? (width - 860) / 2 : 16,
              28,
            ),
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  final cols = c.maxWidth >= 560 ? 4 : 2;
                  final tileW = (c.maxWidth - (cols - 1) * 10) / cols;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final t in [
                        (
                          Icons.visibility_outlined,
                          'Dilihat',
                          sum((s) => s.views),
                          AppColors.blue,
                        ),
                        (
                          Icons.bookmark_border_rounded,
                          'Disimpan',
                          sum((s) => s.saves),
                          AppColors.amber,
                        ),
                        (
                          Icons.send_rounded,
                          'Pelamar',
                          sum((s) => s.applicants),
                          AppColors.purple,
                        ),
                        (
                          Icons.emoji_events_outlined,
                          'Diterima',
                          sum((s) => s.stages['Diterima'] ?? 0),
                          AppColors.emerald,
                        ),
                      ])
                        SizedBox(
                          width: tileW,
                          child: _SummaryTile(
                            icon: t.$1,
                            label: t.$2,
                            value: t.$3,
                            color: t.$4,
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              Text(
                'Dilihat = anggota yang membuka detail lowongan (sekali per '
                'anggota). Tahap lamaran dikonfirmasi pelamar sendiri.',
                style: bodyMutedStyle(size: 11.5, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              for (final s in stats) _JobStatCard(stat: s),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$value', style: headingStyle(20)),
                Text(label, style: bodyMutedStyle(size: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _stageColors = {
  'Terkirim': AppColors.blue,
  'Review HR': AppColors.purple,
  'Wawancara': AppColors.amber,
  'Penawaran': AppColors.teal,
  'Diterima': AppColors.emerald,
  'Ditolak': AppColors.danger,
};

class _JobStatCard extends StatelessWidget {
  const _JobStatCard({required this.stat});

  final JobStat stat;

  @override
  Widget build(BuildContext context) {
    final s = stat;
    final rate = s.applyRate;
    final closed =
        s.deadlineMs > 0 &&
        DateTime.now().millisecondsSinceEpoch > s.deadlineMs;
    final meta = [
      s.company,
      if (s.postedAtMs > 0) 'Diunggah ${formatTanggalId(s.postedAtMs)}',
      if (s.deadlineMs > 0)
        closed
            ? 'Ditutup ${formatTanggalId(s.deadlineMs)}'
            : 'Tutup ${formatTanggalId(s.deadlineMs)}',
    ].where((t) => t.isNotEmpty).join(' · ');
    final stages = [
      for (final e in _stageColors.entries)
        if ((s.stages[e.key] ?? 0) > 0) (e.key, s.stages[e.key]!, e.value),
    ];

    Widget metric(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: headingStyle(17)),
        Text(label, style: bodyMutedStyle(size: 11.5)),
      ],
    );

    return Container(
      key: Key('job-stat-${s.jobId}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.title, style: headingStyle(15.5)),
          const SizedBox(height: 2),
          Text(meta, style: bodyMutedStyle(size: 12)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 28,
            runSpacing: 12,
            children: [
              metric('Dilihat', '${s.views}'),
              metric('Disimpan', '${s.saves}'),
              metric('Pelamar', '${s.applicants}'),
              if (s.eligible != null) metric('Anggota cocok', '${s.eligible}'),
              if (s.cancellations > 0)
                metric('Batal melamar', '${s.cancellations}'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            rate == null
                ? 'Belum ada anggota yang membuka lowongan ini.'
                : '${(rate * 100).round()}% anggota yang melihat lalu melamar.',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: rate == null ? AppColors.textMuted : AppColors.brand,
            ),
          ),
          if (stages.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    for (final st in stages)
                      Expanded(
                        flex: st.$2,
                        child: Container(color: st.$3),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final st in stages)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: st.$3,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${st.$1} ${st.$2}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
