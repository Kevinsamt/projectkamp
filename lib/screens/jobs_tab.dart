import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/my_submissions_page.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_navigation.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

class JobsTab extends StatefulWidget {
  const JobsTab({
    required this.jobs,
    required this.savedJobIds,
    required this.appliedJobIds,
    required this.initialQuery,
    required this.onToggleSave,
    required this.onApplyJob,
    super.key,
  });

  final List<JobItem> jobs;
  final Set<String> savedJobIds;
  final Set<String> appliedJobIds;
  final String initialQuery;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<JobItem> onApplyJob;

  @override
  State<JobsTab> createState() => _JobsTabState();
}

class _JobsTabState extends State<JobsTab> {
  late final TextEditingController _queryController;
  String _selectedFilter = 'Semua';

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant JobsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != _queryController.text) {
      _queryController.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryController.text.trim().toLowerCase();
    final filtered = widget.jobs.where((job) {
      final matchesQuery =
          query.isEmpty ||
          job.title.toLowerCase().contains(query) ||
          job.company.toLowerCase().contains(query) ||
          job.location.toLowerCase().contains(query);
      final matchesFilter = switch (_selectedFilter) {
        'Mitra Resmi' => job.badgeType == JobBadgeType.officialPartner,
        'Alumni Referral' => job.badgeType == JobBadgeType.alumniReferral,
        'Tersimpan' => widget.savedJobIds.contains(job.id),
        _ => true,
      };
      return matchesQuery && matchesFilter;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Row(
          children: [
            Expanded(child: Text('Lowongan Kerja', style: headingStyle(24))),
            OutlinedButton.icon(
              onPressed: () => openCompaniesListPage(
                context: context,
                jobs: widget.jobs,
                savedJobIds: widget.savedJobIds,
                appliedJobIds: widget.appliedJobIds,
                onToggleSave: widget.onToggleSave,
                onApplyJob: widget.onApplyJob,
              ),
              icon: const Icon(Icons.apartment_rounded, size: 16),
              label: const Text('Lihat PT'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accent,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Peluang terverifikasi dari jaringan alumni dan mitra perusahaan.',
          style: bodyMutedStyle(size: 13),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => openSubmitJobForm(context),
            icon: const Icon(Icons.post_add_rounded, size: 18),
            label: const Text('Punya info loker? Ajukan di sini'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.accent,
              padding: EdgeInsets.zero,
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _queryController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari posisi, perusahaan, atau kota...',
            hintStyle: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 13.5,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: AppColors.textMuted,
            ),
            suffixIcon: _queryController.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _queryController.clear();
                      setState(() {});
                    },
                  ),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in const [
                'Semua',
                'Mitra Resmi',
                'Alumni Referral',
                'Tersimpan',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter),
                    selected: _selectedFilter == filter,
                    selectedColor: AppColors.brand,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _selectedFilter == filter
                          ? Colors.white
                          : AppColors.textSecondary,
                    ),
                    side: BorderSide(
                      color: _selectedFilter == filter
                          ? AppColors.brand
                          : AppColors.border,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _selectedFilter = filter),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.work_off_outlined,
                  size: 36,
                  color: AppColors.textMuted,
                ),
                const SizedBox(height: 10),
                Text('Lowongan tidak ditemukan', style: headingStyle(16)),
                const SizedBox(height: 4),
                Text(
                  'Coba kata kunci lain atau ubah filter pencarian.',
                  textAlign: TextAlign.center,
                  style: bodyMutedStyle(size: 12.5),
                ),
              ],
            ),
          )
        else
          for (final job in filtered) ...[
            JobOpportunityCard(
              job: job,
              isSaved: widget.savedJobIds.contains(job.id),
              onToggleSave: () => widget.onToggleSave(job.id),
              onCompanyTap: () => openCompanyDetailPage(
                context: context,
                companyId: job.companyId,
                allJobs: widget.jobs,
                savedJobIds: widget.savedJobIds,
                appliedJobIds: widget.appliedJobIds,
                onToggleSave: widget.onToggleSave,
                onApplyJob: widget.onApplyJob,
              ),
              onTap: () => openJobDetailPage(
                context: context,
                job: job,
                savedJobIds: widget.savedJobIds,
                appliedJobIds: widget.appliedJobIds,
                onToggleSave: widget.onToggleSave,
                onApplyJob: widget.onApplyJob,
              ),
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }
}
