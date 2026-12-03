import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Top brand bar with Pasukan Alumni logo and user initials avatar.
class PortalTopBar extends StatelessWidget {
  const PortalTopBar({this.onAvatarTap, this.initials, super.key});

  final VoidCallback? onAvatarTap;

  /// `null` = ambil dari pengguna yang login; tamu melihat tombol "Masuk".
  final String? initials;

  @override
  Widget build(BuildContext context) {
    final initials =
        this.initials ?? PortalScope.of(context).currentUser?.initials;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.school_rounded,
              color: Colors.white,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 17,
                      letterSpacing: -0.4,
                      color: AppColors.navy,
                    ),
                    children: [
                      TextSpan(
                        text: 'pasukan',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text: 'alumni',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 1),
                const Text(
                  'CAREER CONNECT',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (initials == null)
            FilledButton.icon(
              onPressed: () => openLoginScreen(context),
              icon: const Icon(Icons.login_rounded, size: 16),
              label: const Text('Masuk'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.navy,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            InkWell(
              onTap: onAvatarTap,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.sageSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD5E4DB)),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.teal,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Section title, subtitle, and circular arrow action button.
class PortalSectionHeader extends StatelessWidget {
  const PortalSectionHeader({
    required this.title,
    required this.subtitle,
    this.onActionTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: headingStyle(20)),
              const SizedBox(height: 4),
              Text(subtitle, style: bodyMutedStyle(size: 12.5)),
            ],
          ),
        ),
        if (onActionTap != null) ...[
          const SizedBox(width: 12),
          InkWell(
            onTap: onActionTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                size: 17,
                color: AppColors.teal,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Reusable square badge showing company initials/subtext.
class CompanyLogoBox extends StatelessWidget {
  const CompanyLogoBox({
    required this.logoText,
    required this.logoSubtext,
    required this.logoColor,
    this.size = 44,
    super.key,
  });

  final String logoText;
  final String logoSubtext;
  final Color logoColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scale = size / 44.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12 * scale),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            logoText,
            style: TextStyle(
              fontSize: (logoText.length > 1 ? 13 : 16) * scale,
              fontWeight: FontWeight.w900,
              color: logoColor,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            logoSubtext,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: 6.5 * scale,
              fontWeight: FontWeight.w700,
              color: logoColor,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tag chip for work mode / job metadata.
class PortalTagChip extends StatelessWidget {
  const PortalTagChip({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.tagBg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: AppColors.tagText,
        ),
      ),
    );
  }
}

/// Job card used in both horizontal carousels and full job lists.
class JobOpportunityCard extends StatelessWidget {
  const JobOpportunityCard({
    required this.job,
    required this.isSaved,
    required this.onToggleSave,
    required this.onTap,
    this.onCompanyTap,
    this.width,
    super.key,
  });

  final JobItem job;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;
  final VoidCallback? onCompanyTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final isOfficial = job.badgeType == JobBadgeType.officialPartner;
    final badgeBg = isOfficial ? AppColors.blueSoft : AppColors.emeraldSoft;
    final badgeFg = isOfficial ? AppColors.blue : AppColors.emerald;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onCompanyTap,
                  borderRadius: BorderRadius.circular(12),
                  child: CompanyLogoBox(
                    logoText: job.logoText,
                    logoSubtext: job.logoSubtext,
                    logoColor: job.logoColor,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: onToggleSave,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 20,
                      color: isSaved ? AppColors.teal : AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              job.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            InkWell(
              onTap: onCompanyTap,
              borderRadius: BorderRadius.circular(6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      job.company,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: onCompanyTap != null
                            ? AppColors.teal
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (job.verified) ...[
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 14,
                      color: AppColors.blue,
                    ),
                  ],
                  if (onCompanyTap != null) ...[
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 15,
                      color: AppColors.teal,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    job.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
              spacing: 6,
              runSpacing: 6,
              children: [
                PortalTagChip(label: job.workType),
                PortalTagChip(label: job.workMode),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.divider),
            const SizedBox(height: 10),
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isOfficial
                              ? Icons.verified_user_outlined
                              : Icons.people_outline_rounded,
                          size: 12,
                          color: badgeFg,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            job.badgeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  job.postedAgo,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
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

/// Training card with Pasukan Alumni Class graphic banner and bottom metadata.
class TrainingBannerCard extends StatelessWidget {
  const TrainingBannerCard({
    required this.training,
    required this.onTap,
    this.width,
    this.showProgress = false,
    super.key,
  });

  final TrainingItem training;
  final VoidCallback onTap;
  final double? width;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final isDark = training.darkBanner;
    final bannerBg = isDark ? AppColors.bannerTeal : AppColors.bannerSage;
    final headlineColor = isDark ? Colors.white : AppColors.navy;
    final eyebrowColor = isDark ? const Color(0xFFB5E4DA) : AppColors.teal;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 152,
              width: double.infinity,
              color: bannerBg,
              child: Stack(
                children: [
                  Positioned(
                    right: -24,
                    bottom: -24,
                    child: Container(
                      width: 132,
                      height: 132,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (isDark ? Colors.white : AppColors.teal)
                              .withValues(alpha: 0.12),
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 14,
                    bottom: 20,
                    child: Transform.rotate(
                      angle: 0.16,
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : AppColors.teal)
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: (isDark ? Colors.white : AppColors.teal)
                                .withValues(alpha: 0.18),
                          ),
                        ),
                        child: Icon(
                          isDark
                              ? Icons.auto_awesome_outlined
                              : Icons.bar_chart_rounded,
                          size: 32,
                          color: (isDark ? Colors.white : AppColors.teal)
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'PASUKAN ALUMNI CLASS',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.9,
                                  color: eyebrowColor,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : AppColors.teal)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      (isDark ? Colors.white : AppColors.teal)
                                          .withValues(alpha: 0.28),
                                ),
                              ),
                              child: Text(
                                training.badgeLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white : AppColors.teal,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          training.bannerHeadline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: headlineColor,
                            height: 1.15,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: List.generate(
                            3,
                            (index) => Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : AppColors.teal)
                                    .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    training.category,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: AppColors.tealLight,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    training.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${training.instructor} · ${training.duration}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (showProgress) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: training.progress,
                        minHeight: 6,
                        backgroundColor: AppColors.tagBg,
                        color: AppColors.tealLight,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${(training.progress * 100).round()}% selesai',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.teal,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showPortalSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
      ),
    );
}
