import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/notifications_page.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

/// Kartu hero "glass": latar gradien merek→teal dengan glow radial lembut, lalu
/// panel putih transparan (faux-glass, tanpa BackdropFilter agar ringan di web).
/// Isinya tetap terbaca karena tint putih ~0.86. Dipakai di dashboard.
class GlassHeroCard extends StatelessWidget {
  const GlassHeroCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  // Glow radial lembut (tepi memudar) sebagai pengganti blur — murah di web.
  Widget _blob(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    final inner = BorderRadius.circular(AppRadius.card - 3);
    // Tanpa BackdropFilter: gradien + glow radial + panel putih transparan.
    // Tampilan "glass" dipertahankan, tapi jauh lebih ringan di-render.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33A10019),
            blurRadius: 26,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFB4042A), AppColors.brand, Color(0xFF6E0320)],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -30,
              top: -34,
              child: _blob(130, AppColors.teal.withValues(alpha: 0.7)),
            ),
            Positioned(
              left: -28,
              bottom: -30,
              child: _blob(110, Colors.white.withValues(alpha: 0.22)),
            ),
            Padding(
              padding: const EdgeInsets.all(7),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.86),
                  borderRadius: inner,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.65)),
                ),
                padding: padding,
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tautan kembali ke halaman informasi PAMAS (hanya versi web). Bila ada,
/// [PortalTopBar] menampilkan tombol info di samping notifikasi.
class PortalInfoLink extends InheritedWidget {
  const PortalInfoLink({required this.onTap, required super.child, super.key});

  final VoidCallback onTap;

  static VoidCallback? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PortalInfoLink>()?.onTap;

  @override
  bool updateShouldNotify(PortalInfoLink oldWidget) => onTap != oldWidget.onTap;
}

/// Tanda merek geometris PAMAS: monogram P di kotak merah + wordmark bersih.
class PamasBrandMark extends StatelessWidget {
  const PamasBrandMark({this.onDark = false, this.compact = false, super.key});

  final bool onDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final badgeBg = onDark ? Colors.white : AppColors.brand;
    final badgeFg = onDark ? AppColors.brand : Colors.white;
    final primaryFg = onDark ? Colors.white : AppColors.textPrimary;
    final secondaryFg = onDark
        ? const Color(0xCCFFFFFF)
        : AppColors.textSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 30 : 34,
          height: compact ? 30 : 34,
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          alignment: Alignment.center,
          child: Text(
            'P',
            style: TextStyle(
              fontSize: compact ? 16 : 18,
              fontWeight: FontWeight.w800,
              color: badgeFg,
              height: 1,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: TextStyle(
                    fontSize: compact ? 16 : 17,
                    letterSpacing: -0.4,
                    color: primaryFg,
                    height: 1.1,
                  ),
                  children: [
                    const TextSpan(
                      text: 'PAMAS',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text: ' · Karier',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: secondaryFg,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact)
                Text(
                  'Pasukan Alumni Sofyan Tan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: secondaryFg,
                    height: 1.2,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Pembungkus lebar maksimal agar halaman di layar desktop tetap proporsional
/// dan tidak melar memenuhi layar penuh.
class PortalPageFrame extends StatelessWidget {
  const PortalPageFrame({
    required this.child,
    this.maxWidth = 1120,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Bar atas bersih PAMAS dengan garis aksen merah tipis di atas dan pembatas
/// bawah. Pada layar lebar kontennya otomatis rata tengah maksimal 1120px.
class PortalTopBar extends StatelessWidget {
  const PortalTopBar({
    this.onAvatarTap,
    this.onNotificationsTap,
    this.initials,
    this.bottom,
    this.center,
    this.extraActions = const [],
    super.key,
  });

  final VoidCallback? onAvatarTap;
  final VoidCallback? onNotificationsTap;

  /// Diisi = tampilkan avatar (panel admin); `null` = ikon notifikasi.
  final String? initials;
  final Widget? bottom;
  final Widget? center;
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final onInfo = initials == null ? PortalInfoLink.maybeOf(context) : null;
    final compact = MediaQuery.sizeOf(context).width < 600;

    final trailing = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...extraActions,
        if (onInfo != null)
          IconButton(
            key: const Key('top-bar-info'),
            tooltip: 'Tentang PAMAS',
            onPressed: onInfo,
            icon: const Icon(
              Icons.info_outline_rounded,
              color: AppColors.textSecondary,
              size: 21,
            ),
          ),
        if (initials == null)
          NotificationBell(
            onTap: onNotificationsTap ?? () {},
            color: AppColors.textSecondary,
          )
        else
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: InkWell(
              key: const Key('top-bar-avatar'),
              onTap: onAvatarTap,
              customBorder: const CircleBorder(),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.brandSoft,
                child: Text(
                  initials!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    // Tiga zona seimbang: merek (kiri) · navigasi (tengah) · aksi (kanan).
    final barRow = center != null
        ? Row(
            children: [
              PamasBrandMark(compact: compact),
              Expanded(child: Center(child: center!)),
              trailing,
            ],
          )
        : Row(
            children: [
              PamasBrandMark(compact: compact),
              const Spacer(),
              trailing,
            ],
          );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFFFF7F7)],
        ),
        border: Border(bottom: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0F5A0C16),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Garis aksen tipis merek→teal (identitas Crimson Glass).
          Container(
            height: 2.5,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.brand, Color(0xFFE23D57), AppColors.teal],
              ),
            ),
          ),
          PortalPageFrame(
            padding: EdgeInsets.fromLTRB(16, 10, 12, bottom == null ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                barRow,
                if (bottom != null) ...[const SizedBox(height: 10), bottom!],
              ],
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
            borderRadius: BorderRadius.circular(AppRadius.card),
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
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Reusable square badge showing uploaded company logo or initials/subtext.
class CompanyLogoBox extends StatelessWidget {
  const CompanyLogoBox({
    required this.logoText,
    required this.logoSubtext,
    required this.logoColor,
    this.logoImage = '',
    this.size = 44,
    super.key,
  });

  final String logoText;
  final String logoSubtext;
  final Color logoColor;
  final String logoImage;
  final double size;

  static final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};

  static Uint8List? _decodeLogo(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final cached = _decodedCache[trimmed];
    if (cached != null) return cached;
    try {
      final comma = trimmed.indexOf(',');
      final payload =
          (trimmed.startsWith('data:') && comma >= 0)
          ? trimmed.substring(comma + 1)
          : trimmed;
      final bytes = base64Decode(payload);
      if (_decodedCache.length > 60) _decodedCache.clear();
      _decodedCache[trimmed] = bytes;
      return bytes;
    } on Object {
      return null;
    }
  }

  Widget _fallback(double scale) => Column(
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
  );

  @override
  Widget build(BuildContext context) {
    final scale = size / 44.0;
    final radius = 12 * scale;
    final bytes = _decodeLogo(logoImage);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.border),
      ),
      child: bytes != null
          ? Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(scale),
            )
          : _fallback(scale),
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
        borderRadius: BorderRadius.circular(AppRadius.control),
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
        padding: const EdgeInsets.all(18),
        decoration: portalCardDecoration(elevated: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: onCompanyTap,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: CompanyLogoBox(
                    logoText: job.logoText,
                    logoSubtext: job.logoSubtext,
                    logoColor: job.logoColor,
                    logoImage: job.logoImage,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: onToggleSave,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 20,
                      color: isSaved ? AppColors.accent : AppColors.textMuted,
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
              borderRadius: BorderRadius.circular(AppRadius.control),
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
                            ? AppColors.accent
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
                      color: AppColors.accent,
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
                      borderRadius: BorderRadius.circular(AppRadius.control),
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
    this.progressOverride,
    super.key,
  });

  final TrainingItem training;
  final VoidCallback onTap;
  final double? width;
  final bool showProgress;
  final double? progressOverride;

  @override
  Widget build(BuildContext context) {
    final isDark = training.darkBanner;
    final headlineColor = isDark ? Colors.white : AppColors.brand;
    final eyebrowColor = isDark ? const Color(0xFFF9C9CF) : AppColors.accent;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: portalCardDecoration(elevated: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 152,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [AppColors.brand, AppColors.brandDark]
                      : const [Color(0xFFFFF4F4), Color(0xFFFFE5E7)],
                ),
              ),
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
                          color: (isDark ? Colors.white : AppColors.accent)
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
                          color: (isDark ? Colors.white : AppColors.accent)
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          border: Border.all(
                            color: (isDark ? Colors.white : AppColors.accent)
                                .withValues(alpha: 0.18),
                          ),
                        ),
                        child: Icon(
                          isDark
                              ? Icons.auto_awesome_outlined
                              : Icons.bar_chart_rounded,
                          size: 32,
                          color: (isDark ? Colors.white : AppColors.accent)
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
                                'Kelas PAMAS',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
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
                                color:
                                    (isDark ? Colors.white : AppColors.accent)
                                        .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.control,
                                ),
                                border: Border.all(
                                  color:
                                      (isDark ? Colors.white : AppColors.accent)
                                          .withValues(alpha: 0.28),
                                ),
                              ),
                              child: Text(
                                training.badgeLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.accent,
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
                                color:
                                    (isDark ? Colors.white : AppColors.accent)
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
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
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
                    Builder(
                      builder: (context) {
                        final progress =
                            (progressOverride ?? training.progress).clamp(
                              0.0,
                              1.0,
                            );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadius.control,
                              ),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 6,
                                backgroundColor: AppColors.tagBg,
                                color: AppColors.accent,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${(progress * 100).round()}% selesai',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        );
                      },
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

MascotAction _inferSnackMascot(String message) {
  final lower = message.toLowerCase();
  if (lower.contains('berhasil') ||
      lower.contains('tersimpan') ||
      lower.contains('dikirim') ||
      lower.contains('ditambahkan') ||
      lower.contains('diterima') ||
      lower.contains('disetujui') ||
      lower.contains('selesai')) {
    return MascotAction.horay;
  }
  if (lower.contains('gagal') ||
      lower.contains('ditolak') ||
      lower.contains('melewati') ||
      lower.contains('tidak') ||
      lower.contains('batal') ||
      lower.contains('hapus') ||
      lower.contains('wajib') ||
      lower.contains('salah')) {
    return MascotAction.janganBersedih;
  }
  return MascotAction.semangatLompat;
}

void showPortalSnackBar(
  BuildContext context,
  String message, {
  MascotAction? mascot,
}) {
  final action = mascot ?? _inferSnackMascot(message);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(10),
              ),
              child: MascotSprite(action: action, size: 36),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.brand,
      ),
    );
}
