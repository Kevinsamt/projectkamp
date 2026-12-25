import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/company_detail_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Full-page job details with clickable PT profile card and sticky apply action.
class JobDetailPage extends StatefulWidget {
  const JobDetailPage({
    required this.job,
    required this.savedJobIds,
    required this.appliedJobIds,
    required this.onToggleSave,
    required this.onApplyJob,
    super.key,
  });

  final JobItem job;
  final Set<String> savedJobIds;
  final Set<String> appliedJobIds;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<JobItem> onApplyJob;

  @override
  State<JobDetailPage> createState() => _JobDetailPageState();
}

class _JobDetailPageState extends State<JobDetailPage> {
  @override
  void initState() {
    super.initState();
    // Statistik staff: anggota yang membuka detail lowongan ini.
    PortalScope.read(context).recordJobView(widget.job.id);
  }

  void _openCompanyProfile() {
    final store = PortalScope.read(context);
    final company = store.companyById(widget.job.companyId);
    if (company == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CompanyDetailPage(
          company: company,
          allJobs: PortalScope.read(context).jobs,
          savedJobIds: widget.savedJobIds,
          appliedJobIds: widget.appliedJobIds,
          onToggleSave: (id) {
            widget.onToggleSave(id);
            setState(() {});
          },
          onApplyJob: (applied) {
            widget.onApplyJob(applied);
            setState(() {});
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Berlangganan store: tampilan ikut berubah setelah login / melamar.
    final store = PortalScope.of(context);
    final job = widget.job;
    final company = store.companyById(job.companyId);
    final isSaved = widget.savedJobIds.contains(job.id);
    final isApplied = widget.appliedJobIds.contains(job.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Detail Lowongan', style: headingStyle(18)),
        actions: [
          IconButton(
            tooltip: isSaved ? 'Hapus dari tersimpan' : 'Simpan lowongan',
            onPressed: () {
              widget.onToggleSave(job.id);
              setState(() {});
            },
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: isSaved ? AppColors.accent : AppColors.brand,
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CompanyLogoBox(
                      logoText: job.logoText,
                      logoSubtext: job.logoSubtext,
                      logoColor: job.logoColor,
                      logoImage: job.logoImage,
                      size: 54,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(job.title, style: headingStyle(20)),
                          const SizedBox(height: 4),
                          Text(
                            '${job.company} · ${job.postedAgo}',
                            style: bodyMutedStyle(size: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PortalTagChip(label: job.workType),
                    PortalTagChip(label: job.workMode),
                    PortalTagChip(label: job.badgeLabel),
                  ],
                ),
              ],
            ),
          ),
          if (company != null) ...[
            const SizedBox(height: 16),
            InkWell(
              onTap: _openCompanyProfile,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    CompanyLogoBox(
                      logoText: company.logoText,
                      logoSubtext: company.logoSubtext,
                      logoColor: company.logoColor,
                      logoImage: company.logoImage,
                      size: 46,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  company.name,
                                  style: headingStyle(15.5),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: AppColors.blue,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${company.industry} · ${company.alumniCount} alumni',
                            style: bodyMutedStyle(size: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandSoft,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lihat PT',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                            ),
                          ),
                          SizedBox(width: 3),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: AppColors.accent,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (job.hasCriteria) ...[
            const SizedBox(height: 22),
            Text('Syarat Utama', style: headingStyle(17)),
            const SizedBox(height: 8),
            _CriteriaCard(
              job: job,
              match: store.currentUser?.role == UserRole.anggota
                  ? job.matchFor(store.currentUser)
                  : null,
            ),
          ],
          const SizedBox(height: 22),
          Text('Deskripsi Pekerjaan', style: headingStyle(17)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              job.description,
              style: bodyMutedStyle(size: 13.5, color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(height: 20),
          Text('Kualifikasi', style: headingStyle(17)),
          const SizedBox(height: 8),
          _BulletCard(
            items: job.requirements,
            icon: Icons.check_circle_outline_rounded,
          ),
          const SizedBox(height: 20),
          Text('Keuntungan & Fasilitas', style: headingStyle(17)),
          const SizedBox(height: 8),
          _BulletCard(items: job.benefits, icon: Icons.star_outline_rounded),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (job.deadlineDate != null) ...[
                Row(
                  children: [
                    Icon(
                      job.isClosed
                          ? Icons.lock_clock_rounded
                          : Icons.schedule_rounded,
                      size: 16,
                      color: job.isClosed
                          ? AppColors.brand
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        job.isClosed
                            ? 'Pendaftaran ditutup (${formatTanggalId(job.deadlineMs)})'
                            : 'Batas lamar: ${formatTanggalId(job.deadlineMs)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: job.isClosed
                              ? AppColors.brand
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: (isApplied || job.isClosed)
                            ? null
                            : () => widget.onApplyJob(job),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.brand,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.border,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                        ),
                        child: Text(
                          job.isClosed
                              ? 'Pendaftaran Ditutup'
                              : isApplied
                              ? 'Lamaran Sudah Terkirim'
                              : 'Kirim Lamaran Sekarang',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulletCard extends StatelessWidget {
  const _BulletCard({required this.items, required this.icon});

  final List<String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 17, color: AppColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    items[i],
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            if (i < items.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// Jenjang minimal & jurusan, plus hasil pencocokan dengan profil anggota.
class _CriteriaCard extends StatelessWidget {
  const _CriteriaCard({required this.job, required this.match});

  final JobItem job;
  final JobMatch? match;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, String value, bool ok) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.brand),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            child: Text(label, style: bodyMutedStyle(size: 13)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (match != null)
            Icon(
              ok ? Icons.check_circle_rounded : Icons.cancel_outlined,
              size: 18,
              color: ok ? AppColors.emerald : AppColors.textMuted,
            ),
        ],
      ),
    );

    final m = match;
    return Container(
      key: const Key('job-criteria'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            Icons.school_outlined,
            'Pendidikan',
            job.minEducation.isEmpty
                ? 'Semua jenjang'
                : 'Minimal ${job.minEducation}',
            !(m?.missing.contains(JobMatchGap.education) ?? false),
          ),
          row(
            Icons.menu_book_outlined,
            'Jurusan',
            job.majors.isEmpty ? 'Semua jurusan' : job.majors.join(', '),
            !(m?.missing.contains(JobMatchGap.major) ?? false),
          ),
          if (m != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: m.isMatch
                    ? AppColors.emeraldSoft
                    : AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Row(
                children: [
                  Icon(
                    m.isMatch
                        ? Icons.auto_awesome_rounded
                        : Icons.info_outline_rounded,
                    size: 18,
                    color: m.isMatch
                        ? AppColors.emerald
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      m.isMatch
                          ? 'Profilmu cocok dengan syarat utama lowongan ini.'
                          : '${m.gapLabel}. Kamu tetap boleh melamar; '
                                'perusahaan yang menentukan.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: m.isMatch
                            ? AppColors.emerald
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
