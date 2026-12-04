import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/job_form_page.dart';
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
  static const _allPosition = 'Semua Posisi';
  static const _allCity = 'Semua Kota';
  static const _allWorkType = 'Semua Tipe';
  static const _allWorkMode = 'Semua Sistem';
  static const _allSource = 'Semua Sumber';

  late final TextEditingController _queryController;
  final _searchFocusNode = FocusNode();
  final _listingsAnchorKey = GlobalKey();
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

  void _scrollToListings() {
    final anchorContext = _listingsAnchorKey.currentContext;
    if (anchorContext != null) {
      Scrollable.ensureVisible(
        anchorContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    _searchFocusNode.requestFocus();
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
    final positions = [_allPosition, ...{for (final j in widget.jobs) j.title}];
    final cities = [_allCity, ...{for (final j in widget.jobs) j.location}];
    final workTypes = [
      _allWorkType,
      ...{...jobWorkTypes, for (final j in widget.jobs) j.workType},
    ];
    final workModes = [
      _allWorkMode,
      ...{...jobWorkModes, for (final j in widget.jobs) j.workMode},
    ];
    const sources = [
      _allSource,
      'Mitra Resmi',
      'Alumni Referral',
      'Tersimpan',
    ];

    final activePosition =
        positions.contains(_selectedPosition) ? _selectedPosition : _allPosition;
    final activeCity =
        cities.contains(_selectedCity) ? _selectedCity : _allCity;
    final activeWorkType =
        workTypes.contains(_selectedWorkType) ? _selectedWorkType : _allWorkType;
    final activeWorkMode =
        workModes.contains(_selectedWorkMode) ? _selectedWorkMode : _allWorkMode;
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
      final matchesCity =
          activeCity == _allCity || job.location == activeCity;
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
          'Lowongan resmi yang diunggah admin PAMAS.',
          style: bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 16),
        _AlumniHero(onTap: _scrollToListings),
        const SizedBox(height: 16),
        TextField(
          key: _listingsAnchorKey,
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
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _FilterDropdown(
                key: const Key('job-filter-position'),
                icon: Icons.work_outline_rounded,
                value: activePosition,
                defaultValue: _allPosition,
                items: positions,
                onChanged: (v) => setState(() => _selectedPosition = v),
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
                onChanged: (v) => setState(() => _selectedCity = v),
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
                onChanged: (v) => setState(() => _selectedWorkType = v),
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
                onChanged: (v) => setState(() => _selectedWorkMode = v),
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
                onChanged: (v) => setState(() => _selectedSource = v),
              ),
            ),
            if (hasActiveFilter) ...[
              const SizedBox(width: 10),
              TextButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Reset'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ],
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

class _AlumniHero extends StatelessWidget {
  const _AlumniHero({required this.onTap});

  final VoidCallback onTap;

  static const _navy = Color(0xFF0D2944);
  static const _navyLight = Color(0xFF193C5B);
  static const _mint = Color(0xFF68E3C0);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final photoWidth = constraints.maxWidth * (compact ? 0.37 : 0.31);
          return Container(
            constraints: const BoxConstraints(minHeight: 330),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_navy, _navyLight],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -44,
                  bottom: -66,
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      color: _mint.withValues(alpha: 0.045),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  right: compact ? -4 : 8,
                  bottom: compact ? 52 : 16,
                  width: photoWidth,
                  height: photoWidth * 1.49,
                  child: Image.asset(
                    'assets/images/hero_alumni.png',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                  child: LayoutBuilder(
                    builder: (context, contentConstraints) {
                      final contentWidth =
                          contentConstraints.maxWidth * (compact ? 0.62 : 0.65);
                      return SizedBox(
                        width: contentWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: _mint,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                const Expanded(
                                  child: Text(
                                    'TERHUBUNG. BERTUMBUH. BERDAMPAK.',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Color(0xFFA8B9C9),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            const Text.rich(
                              TextSpan(
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                  height: 1.17,
                                  letterSpacing: -0.7,
                                ),
                                children: [
                                  TextSpan(text: 'Bukan sekadar alumni.\n'),
                                  TextSpan(text: 'Kita adalah '),
                                  TextSpan(
                                    text: 'masa depan.',
                                    style: TextStyle(color: _mint),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Temukan pekerjaan yang tepat, tingkatkan '
                              'keahlian, dan wujudkan potensi terbaikmu '
                              'bersama kami.',
                              style: TextStyle(
                                color: Color(0xFFC5D1DC),
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              key: const Key('hero-find-opportunities'),
                              onPressed: onTap,
                              iconAlignment: IconAlignment.end,
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: const Text('Temukan Peluangmu'),
                              style: FilledButton.styleFrom(
                                backgroundColor: _mint,
                                foregroundColor: _navy,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            const _AlumniCommunity(),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AlumniCommunity extends StatelessWidget {
  const _AlumniCommunity();

  static const _avatarColors = [
    Color(0xFFFFD75E),
    Color(0xFF9DEED4),
    Color(0xFFE0E7F0),
    Color(0xFF1E3A5F),
  ];

  @override
  Widget build(BuildContext context) {
    const initials = ['RA', 'DN', 'PZ', '+'];
    return Row(
      children: [
        SizedBox(
          width: 92,
          height: 30,
          child: Stack(
            children: [
              for (var index = 0; index < initials.length; index++)
                Positioned(
                  left: index * 21,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _avatarColors[index],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF12314F),
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials[index],
                      style: TextStyle(
                        color: index == 3
                            ? Colors.white
                            : const Color(0xFF17324D),
                        fontSize: index == 3 ? 15 : 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text.rich(
            TextSpan(
              style: TextStyle(color: Color(0xFFC5D1DC), fontSize: 12),
              children: [
                TextSpan(text: 'Bersama '),
                TextSpan(
                  text: '1.200+',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextSpan(text: ' alumni yang terus bertumbuh'),
              ],
            ),
          ),
        ),
      ],
    );
  }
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
        borderRadius: BorderRadius.circular(12),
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
