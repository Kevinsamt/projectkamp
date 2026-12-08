import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/job_detail_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full-page directory listing partner PTs and alumni network companies.
class CompaniesListPage extends StatefulWidget {
  const CompaniesListPage({
    required this.jobs,
    required this.savedJobIds,
    required this.appliedJobIds,
    required this.onToggleSave,
    required this.onApplyJob,
    super.key,
  });

  final List<JobItem> jobs;
  final Set<String> savedJobIds;
  final Set<String> appliedJobIds;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<JobItem> onApplyJob;

  @override
  State<CompaniesListPage> createState() => _CompaniesListPageState();
}

class _CompaniesListPageState extends State<CompaniesListPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CompanyInfo> _deriveCompaniesFromJobs() {
    final byKey = <String, CompanyInfo>{};
    for (final job in widget.jobs) {
      final key = job.companyId.isNotEmpty
          ? job.companyId
          : job.company.trim().toLowerCase();
      if (key.isEmpty || byKey.containsKey(key)) continue;
      byKey[key] = CompanyInfo(
        id: job.companyId.isEmpty ? key : job.companyId,
        name: job.company,
        industry: job.badgeLabel,
        location: job.location,
        address: job.location,
        employeeCount: '-',
        foundedYear: '-',
        website: '-',
        about: 'Perusahaan penyedia lowongan di portal PAMAS.',
        alumniCount: 0,
        isOfficialPartner: job.badgeType == JobBadgeType.officialPartner,
        badgeLabel: job.badgeLabel,
        logoText: job.logoText,
        logoSubtext: job.logoSubtext,
        logoColor: job.logoColor,
        logoImage: job.logoImage,
      );
    }
    return byKey.values.toList();
  }

  List<CompanyInfo> _mergedCompanies(PortalStore store) {
    final byId = <String, CompanyInfo>{
      for (final c in store.companies) c.id: c,
    };
    for (final derived in _deriveCompaniesFromJobs()) {
      byId.putIfAbsent(derived.id, () => derived);
    }
    return byId.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final sourceCompanies = _mergedCompanies(store);
    final query = _searchController.text.trim().toLowerCase();
    final filtered = sourceCompanies.where((company) {
      if (query.isEmpty) return true;
      return company.name.toLowerCase().contains(query) ||
          company.industry.toLowerCase().contains(query) ||
          company.location.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Mitra Perusahaan (PT)', style: headingStyle(18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Text(
            'Perusahaan terverifikasi yang membuka lowongan dan jalur alumni referral.',
            style: bodyMutedStyle(size: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari nama PT, bidang industri, atau kota...',
              hintStyle: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13.5,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.textMuted,
              ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.business_outlined,
                    color: AppColors.textMuted,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    query.isEmpty
                        ? 'Belum ada perusahaan mitra'
                        : 'Perusahaan tidak ditemukan',
                    style: headingStyle(15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    query.isEmpty
                        ? 'Daftar perusahaan akan muncul otomatis dari lowongan yang diterbitkan.'
                        : 'Coba ubah kata kunci pencarian perusahaan.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final company in filtered) ...[
              _CompanyDirectoryCard(
                company: company,
                openJobsCount: widget.jobs
                    .where((job) => job.companyId == company.id)
                    .length,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CompanyDetailPage(
                      company: company,
                      allJobs: widget.jobs,
                      savedJobIds: widget.savedJobIds,
                      appliedJobIds: widget.appliedJobIds,
                      onToggleSave: widget.onToggleSave,
                      onApplyJob: widget.onApplyJob,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _CompanyDirectoryCard extends StatelessWidget {
  const _CompanyDirectoryCard({
    required this.company,
    required this.openJobsCount,
    required this.onTap,
  });

  final CompanyInfo company;
  final int openJobsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x060F172A),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CompanyLogoBox(
              logoText: company.logoText,
              logoSubtext: company.logoSubtext,
              logoColor: company.logoColor,
              logoImage: company.logoImage,
              size: 52,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          company.name,
                          style: headingStyle(16),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: AppColors.blue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(company.industry, style: bodyMutedStyle(size: 12.5)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13.5,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          company.location,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldSoft,
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                        ),
                        child: Text(
                          '$openJobsCount lowongan aktif',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.emerald,
                          ),
                        ),
                      ),
                      if (company.alumniCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.blueSoft,
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                          child: Text(
                            '${company.alumniCount} alumni bergabung',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.blue,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Full-page company profile showing details, alumni presence, and active jobs.
class CompanyDetailPage extends StatefulWidget {
  const CompanyDetailPage({
    required this.company,
    required this.allJobs,
    required this.savedJobIds,
    required this.appliedJobIds,
    required this.onToggleSave,
    required this.onApplyJob,
    super.key,
  });

  final CompanyInfo company;
  final List<JobItem> allJobs;
  final Set<String> savedJobIds;
  final Set<String> appliedJobIds;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<JobItem> onApplyJob;

  @override
  State<CompanyDetailPage> createState() => _CompanyDetailPageState();
}

class _CompanyDetailPageState extends State<CompanyDetailPage> {
  bool _hasWebsite(String raw) {
    final t = raw.trim();
    return t.isNotEmpty && t != '-';
  }

  Uri? _websiteUri(String raw) {
    final t = raw.trim();
    if (!_hasWebsite(t)) return null;
    final withScheme =
        (t.startsWith('http://') || t.startsWith('https://')) ? t : 'https://$t';
    return Uri.tryParse(withScheme);
  }

  Future<void> _openWebsite(String raw) async {
    final uri = _websiteUri(raw);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await Clipboard.setData(ClipboardData(text: raw.trim()));
      if (mounted) {
        showPortalSnackBar(context, 'Alamat situs disalin ke clipboard.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Berlangganan store: tampilan ikut berubah setelah login / melamar.
    final store = PortalScope.of(context);
    final company = store.companyById(widget.company.id) ?? widget.company;
    final companyJobs = widget.allJobs
        .where((job) => job.companyId == company.id)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Profil Perusahaan', style: headingStyle(18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CompanyLogoBox(
                      logoText: company.logoText,
                      logoSubtext: company.logoSubtext,
                      logoColor: company.logoColor,
                      logoImage: company.logoImage,
                      size: 56,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  company.name,
                                  style: headingStyle(19, color: Colors.white),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            company.industry,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFF3D3D8),
                            ),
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
                    _DarkChip(
                      icon: Icons.verified_user_outlined,
                      label: company.badgeLabel,
                      highlight: true,
                    ),
                    if (company.mouNumber.isNotEmpty)
                      _DarkChip(
                        icon: Icons.handshake_outlined,
                        label: 'MoU: ${company.mouNumber}',
                      ),
                    if (company.alumniCount > 0)
                      _DarkChip(
                        icon: Icons.people_outline_rounded,
                        label: '${company.alumniCount} Alumni di PT ini',
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'Alamat Kantor',
                  value: company.address,
                ),
                if (company.employeeCount.trim().isNotEmpty &&
                    company.employeeCount.trim() != '-') ...[
                  const Divider(height: 20, color: AppColors.divider),
                  _InfoRow(
                    icon: Icons.groups_outlined,
                    label: 'Skala Perusahaan',
                    value: company.employeeCount,
                  ),
                ],
                const Divider(height: 20, color: AppColors.divider),
                _InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Berdiri Sejak',
                  value: company.foundedYear,
                ),
                const Divider(height: 20, color: AppColors.divider),
                _InfoRow(
                  icon: Icons.language_rounded,
                  label: 'Situs Resmi',
                  value: company.website,
                  onTap: _hasWebsite(company.website)
                      ? () => _openWebsite(company.website)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Tentang ${company.name}', style: headingStyle(18)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              company.about.trim().isNotEmpty
                  ? company.about
                  : 'Perusahaan mitra PAMAS.',
              style: bodyMutedStyle(size: 13.5, color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Lowongan Aktif (${companyJobs.length})',
            style: headingStyle(18),
          ),
          const SizedBox(height: 4),
          Text(
            'Klik lowongan untuk melihat detail lengkap dan melamar.',
            style: bodyMutedStyle(size: 12.5),
          ),
          const SizedBox(height: 14),
          for (final job in companyJobs) ...[
            JobOpportunityCard(
              job: job,
              isSaved: widget.savedJobIds.contains(job.id),
              onToggleSave: () {
                widget.onToggleSave(job.id);
                setState(() {});
              },
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => JobDetailPage(
                    job: job,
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
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _DarkChip extends StatelessWidget {
  const _DarkChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlight
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(
          color: highlight
              ? Colors.white.withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: onTap != null
                            ? AppColors.blue
                            : AppColors.textPrimary,
                        decoration: onTap != null
                            ? TextDecoration.underline
                            : TextDecoration.none,
                        decorationColor: AppColors.blue,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.open_in_new_rounded,
                      size: 14,
                      color: AppColors.blue,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: content,
      ),
    );
  }
}
