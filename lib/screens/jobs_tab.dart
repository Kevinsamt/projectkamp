import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/job_form_page.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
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
  static const _allPosition = 'Semua Posisi';
  static const _allCity = 'Semua Kota';
  static const _allWorkType = 'Semua Tipe';
  static const _allWorkMode = 'Semua Sistem';
  static const _allSource = 'Semua Sumber';

  late final TextEditingController _queryController;
  final _searchFocusNode = FocusNode();
  String _selectedPosition = _allPosition;
  String _selectedCity = _allCity;
  String _selectedWorkType = _allWorkType;
  String _selectedWorkMode = _allWorkMode;
  String _selectedSource = _allSource;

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
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _queryController.clear();
    setState(() {
      _selectedPosition = _allPosition;
      _selectedCity = _allCity;
      _selectedWorkType = _allWorkType;
      _selectedWorkMode = _allWorkMode;
      _selectedSource = _allSource;
    });
  }

  @override
  Widget build(BuildContext context) {
    final positions = [
      _allPosition,
      ...{for (final j in widget.jobs) j.title},
    ];
    final cities = [
      _allCity,
      ...{for (final j in widget.jobs) j.location},
    ];
    final workTypes = [
      _allWorkType,
      ...{...jobWorkTypes, for (final j in widget.jobs) j.workType},
    ];
    final workModes = [
      _allWorkMode,
      ...{...jobWorkModes, for (final j in widget.jobs) j.workMode},
    ];
    const sources = [_allSource, 'Mitra Resmi', 'Alumni Referral', 'Tersimpan'];

    final activePosition = positions.contains(_selectedPosition)
        ? _selectedPosition
        : _allPosition;
    final activeCity = cities.contains(_selectedCity)
        ? _selectedCity
        : _allCity;
    final activeWorkType = workTypes.contains(_selectedWorkType)
        ? _selectedWorkType
        : _allWorkType;
    final activeWorkMode = workModes.contains(_selectedWorkMode)
        ? _selectedWorkMode
        : _allWorkMode;
    final activeSource = _selectedSource;

    final hasActiveFilter =
        _queryController.text.trim().isNotEmpty ||
        activePosition != _allPosition ||
        activeCity != _allCity ||
        activeWorkType != _allWorkType ||
        activeWorkMode != _allWorkMode ||
        activeSource != _allSource;

    final query = _queryController.text.trim().toLowerCase();
    final filtered = widget.jobs.where((job) {
      final matchesQuery =
          query.isEmpty ||
          job.title.toLowerCase().contains(query) ||
          job.company.toLowerCase().contains(query) ||
          job.location.toLowerCase().contains(query);
      final matchesPosition =
          activePosition == _allPosition || job.title == activePosition;
      final matchesCity = activeCity == _allCity || job.location == activeCity;
      final matchesWorkType =
          activeWorkType == _allWorkType || job.workType == activeWorkType;
      final matchesWorkMode =
          activeWorkMode == _allWorkMode || job.workMode == activeWorkMode;
      final matchesSource = switch (activeSource) {
        'Mitra Resmi' => job.badgeType == JobBadgeType.officialPartner,
        'Alumni Referral' => job.badgeType == JobBadgeType.alumniReferral,
        'Tersimpan' => widget.savedJobIds.contains(job.id),
        _ => true,
      };
      return matchesQuery &&
          matchesPosition &&
          matchesCity &&
          matchesWorkType &&
          matchesWorkMode &&
          matchesSource;
    }).toList();

    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    final horizontalPad = isDesktop ? 24.0 : 16.0;
    final maxWidth = isDesktop ? 1040.0 : 680.0;
    final desktopRows = (filtered.length + 1) ~/ 2;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: PortalPageFrame(
            maxWidth: maxWidth,
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              isDesktop ? 24 : 18,
              horizontalPad,
              0,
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
                        Text('Lowongan Kerja', style: headingStyle(24)),
                        const SizedBox(height: 4),
                        Text(
                          'Lowongan resmi yang diunggah admin PAMAS.',
                          style: bodyMutedStyle(size: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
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
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.border),
                      backgroundColor: AppColors.surface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              MascotStatusBanner(
                action: MascotAction.umkm,
                title: 'Ayo dukung UMKM & mitra PAMAS!',
                subtitle:
                    'Temukan peluang karier resmi dan kenali produk mitra yang bekerja sama dengan PAMAS.',
                mascotSize: 54,
                trailing: TextButton(
                  onPressed: () => openCompaniesListPage(
                    context: context,
                    jobs: widget.jobs,
                    savedJobIds: widget.savedJobIds,
                    appliedJobIds: widget.appliedJobIds,
                    onToggleSave: widget.onToggleSave,
                    onApplyJob: widget.onApplyJob,
                  ),
                  child: const Text('Lihat Mitra'),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: EdgeInsets.all(isDesktop ? 16 : 12),
                decoration: portalCardDecoration(),
                child: Column(
                  children: [
                    TextField(
                      controller: _queryController,
                      focusNode: _searchFocusNode,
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
                        fillColor: AppColors.background,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (isDesktop) ...[
                      Row(
                        children: [
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-position'),
                              icon: Icons.work_outline_rounded,
                              value: activePosition,
                              defaultValue: _allPosition,
                              items: positions,
                              onChanged: (v) =>
                                  setState(() => _selectedPosition = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-city'),
                              icon: Icons.location_on_outlined,
                              value: activeCity,
                              defaultValue: _allCity,
                              items: cities,
                              onChanged: (v) =>
                                  setState(() => _selectedCity = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-worktype'),
                              icon: Icons.schedule_rounded,
                              value: activeWorkType,
                              defaultValue: _allWorkType,
                              items: workTypes,
                              onChanged: (v) =>
                                  setState(() => _selectedWorkType = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-workmode'),
                              icon: Icons.laptop_mac_rounded,
                              value: activeWorkMode,
                              defaultValue: _allWorkMode,
                              items: workModes,
                              onChanged: (v) =>
                                  setState(() => _selectedWorkMode = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-source'),
                              icon: Icons.verified_user_outlined,
                              value: activeSource,
                              defaultValue: _allSource,
                              items: sources,
                              onChanged: (v) =>
                                  setState(() => _selectedSource = v),
                            ),
                          ),
                          if (hasActiveFilter) ...[
                            const SizedBox(width: 10),
                            TextButton.icon(
                              onPressed: _resetFilters,
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Reset'),
                            ),
                          ] else
                            const Expanded(child: SizedBox()),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-position'),
                              icon: Icons.work_outline_rounded,
                              value: activePosition,
                              defaultValue: _allPosition,
                              items: positions,
                              onChanged: (v) =>
                                  setState(() => _selectedPosition = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-city'),
                              icon: Icons.location_on_outlined,
                              value: activeCity,
                              defaultValue: _allCity,
                              items: cities,
                              onChanged: (v) =>
                                  setState(() => _selectedCity = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-worktype'),
                              icon: Icons.schedule_rounded,
                              value: activeWorkType,
                              defaultValue: _allWorkType,
                              items: workTypes,
                              onChanged: (v) =>
                                  setState(() => _selectedWorkType = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-workmode'),
                              icon: Icons.laptop_mac_rounded,
                              value: activeWorkMode,
                              defaultValue: _allWorkMode,
                              items: workModes,
                              onChanged: (v) =>
                                  setState(() => _selectedWorkMode = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _FilterDropdown(
                              key: const Key('job-filter-source'),
                              icon: Icons.verified_user_outlined,
                              value: activeSource,
                              defaultValue: _allSource,
                              items: sources,
                              onChanged: (v) =>
                                  setState(() => _selectedSource = v),
                            ),
                          ),
                          if (hasActiveFilter) ...[
                            const SizedBox(width: 10),
                            TextButton.icon(
                              onPressed: _resetFilters,
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Reset'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: portalCardDecoration(),
                    child: Column(
                      children: [
                        const MascotSprite(
                          action: MascotAction.janganBersedih,
                          size: 76,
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
                  ),
                ),
            ],
          ),
        ),
        ),
        if (filtered.isNotEmpty)
          SliverList.builder(
            itemCount: isDesktop ? desktopRows : filtered.length,
            itemBuilder: (context, index) {
              final isLast =
                  index == (isDesktop ? desktopRows : filtered.length) - 1;
              final child = isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildJobCard(filtered[index * 2])),
                        const SizedBox(width: 14),
                        Expanded(
                          child: index * 2 + 1 < filtered.length
                              ? _buildJobCard(filtered[index * 2 + 1])
                              : const SizedBox(),
                        ),
                      ],
                    )
                  : _buildJobCard(filtered[index]);
              return PortalPageFrame(
                maxWidth: maxWidth,
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  0,
                  horizontalPad,
                  isLast ? 28 : 14,
                ),
                child: child,
              );
            },
          ),
      ],
    );
  }

  Widget _buildJobCard(JobItem job) => JobOpportunityCard(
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
  );
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.icon,
    required this.value,
    required this.defaultValue,
    required this.items,
    required this.onChanged,
    super.key,
  });

  final IconData icon;
  final String value;
  final String defaultValue;
  final List<String> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final active = value != defaultValue;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? AppColors.brandSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: active ? AppColors.brandBorder : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: active ? AppColors.brand : AppColors.textMuted,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                isDense: true,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: active ? AppColors.brand : AppColors.textSecondary,
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? AppColors.brand : AppColors.textPrimary,
                ),
                dropdownColor: AppColors.surface,
                items: [
                  for (final item in items)
                    DropdownMenuItem<String>(
                      value: item,
                      child: Text(
                        item,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (selected) {
                  if (selected != null) onChanged(selected);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
