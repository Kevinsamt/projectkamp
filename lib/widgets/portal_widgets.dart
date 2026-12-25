import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/notifications_page.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

/// Kartu panel bersih (kompatibel sebagai pembungkus ringkasan di dashboard).
class GlassHeroCard extends StatelessWidget {
  const GlassHeroCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: portalCardDecoration(),
      padding: padding,
      child: child,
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

/// Emblem bunga 4 kelopak diagonal PAMAS Connect yang beranimasi halus:
/// kelopak mekar-menguncup bergelombang dan titik pusat berdenyut lembut
/// tanpa berputar penuh seperti baling-baling.
class PamasLogoEmblem extends StatefulWidget {
  const PamasLogoEmblem({
    this.size = 36,
    this.onDark = false,
    this.animate = true,
    super.key,
  });

  final double size;
  final bool onDark;
  final bool animate;

  @override
  State<PamasLogoEmblem> createState() => _PamasLogoEmblemState();
}

class _PamasLogoEmblemState extends State<PamasLogoEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
    if (widget.animate && MascotSprite.animationsActive) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PamasLogoEmblem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldRun = widget.animate && MascotSprite.animationsActive;
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _PamasLogoPainter(
            progress: _controller.value,
            onDark: widget.onDark,
          ),
        ),
      ),
    );
  }
}

class _PamasLogoPainter extends CustomPainter {
  const _PamasLogoPainter({required this.progress, required this.onDark});

  final double progress;
  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final center = Offset(size.width / 2, size.height / 2);

    // Kelopak kawung tetap tegak simetris (tidak berputar 360°), bernafas
    // mekar-kuncup berurutan lembut disertai denyut halus titik pusat.
    final breathe = 0.5 - 0.5 * math.cos(progress * math.pi * 2);
    final bloomOffset = 0.026 * breathe;
    final dotScale = 1.0 + 0.16 * breathe;

    final baseLight = onDark ? Colors.white : const Color(0xFFB80A25);
    final glowLight = onDark ? Colors.white : const Color(0xFFE11D48);
    final baseDark = onDark ? const Color(0xCCFFFFFF) : const Color(0xFF6E0215);
    final glowDark = onDark ? Colors.white : const Color(0xFF9F1239);
    final dotPaint = Paint()
      ..color = onDark ? Colors.white : const Color(0xFFA60822);
    final haloPaint = Paint()
      ..color = (onDark ? Colors.white : const Color(0xFFA60822)).withValues(
        alpha: 0.18 * (1.0 - breathe),
      );

    canvas.save();
    canvas.translate(center.dx, center.dy);

    const angles = [
      -3 * math.pi / 4,
      -math.pi / 4,
      math.pi / 4,
      3 * math.pi / 4,
    ];

    for (var i = 0; i < 4; i++) {
      final wave = 0.5 + 0.5 * math.sin((progress - i * 0.25) * math.pi * 2);
      final petalScale = progress == 0 ? 1.0 : (0.98 + 0.065 * wave);
      final petalColor = progress == 0
          ? (i.isEven ? baseLight : baseDark)
          : Color.lerp(
              i.isEven ? baseLight : baseDark,
              i.isEven ? glowLight : glowDark,
              wave * 0.65,
            )!;
      final petalPaint = Paint()..color = petalColor;

      canvas.save();
      canvas.rotate(angles[i]);
      canvas.scale(petalScale);

      final innerX = (0.118 + bloomOffset * (0.5 + 0.5 * wave)) * s;
      final outerX = innerX + 0.352 * s;
      final midX = innerX + 0.215 * s;
      final halfW = 0.124 * s;

      final path = Path()
        ..moveTo(innerX, 0)
        ..cubicTo(innerX, -0.055 * s, midX - 0.08 * s, -halfW, midX, -halfW)
        ..cubicTo(midX + 0.095 * s, -halfW, outerX, -0.085 * s, outerX, 0)
        ..cubicTo(outerX, 0.085 * s, midX + 0.095 * s, halfW, midX, halfW)
        ..cubicTo(midX - 0.08 * s, halfW, innerX, 0.055 * s, innerX, 0)
        ..close();

      canvas.drawPath(path, petalPaint);
      canvas.restore();
    }

    if (progress != 0) {
      canvas.drawCircle(Offset.zero, (0.082 + 0.065 * breathe) * s, haloPaint);
    }
    canvas.drawCircle(Offset.zero, 0.082 * s * dotScale, dotPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PamasLogoPainter old) =>
      old.progress != progress || old.onDark != onDark;
}

/// Animasi loading PAMAS Connect: 4 unsur (Ide, Karya, Karier, Jejaring)
/// bergerak dari empat penjuru dan menyatu menjadi emblem PAMAS Connect.
class PamasConvergingLoader extends StatefulWidget {
  const PamasConvergingLoader({this.message = 'Memuat data PAMAS…', super.key});

  final String message;

  @override
  State<PamasConvergingLoader> createState() => _PamasConvergingLoaderState();
}

class _PamasConvergingLoaderState extends State<PamasConvergingLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _nodes =
      <({String label, IconData icon, Offset offset, Color color})>[
        (
          label: 'Ide',
          icon: Icons.lightbulb_outline_rounded,
          offset: Offset(-50, -46),
          color: AppColors.brand,
        ),
        (
          label: 'Karya',
          icon: Icons.layers_outlined,
          offset: Offset(50, -46),
          color: AppColors.teal,
        ),
        (
          label: 'Karier',
          icon: Icons.work_outline_rounded,
          offset: Offset(-50, 46),
          color: AppColors.brandDark,
        ),
        (
          label: 'Jejaring',
          icon: Icons.hub_outlined,
          offset: Offset(50, 46),
          color: AppColors.emerald,
        ),
      ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    );
    if (MascotSprite.animationsActive) {
      _controller.repeat();
    } else {
      // Saat animasi dimatikan (mis. test), tampilkan fase logo menyatu utuh.
      _controller.value = 0.72;
    }
  }

  @override
  void didUpdateWidget(covariant PamasConvergingLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (MascotSprite.animationsActive && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!MascotSprite.animationsActive && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        // Fase 0.14..0.48: 4 unsur meluncur ke pusat; 0.30..0.54: logo mekar menyatu.
        final convergeT = ((t - 0.14) / 0.34).clamp(0.0, 1.0);
        final easeConverge = Curves.easeInOutCubic.transform(convergeT);
        final nodeOpacity = t < 0.14
            ? 1.0
            : t <= 0.48
            ? (1.0 - ((t - 0.32) / 0.16).clamp(0.0, 1.0))
            : 0.0;
        final nodeScale = 1.0 - 0.62 * easeConverge;

        final uniteT = ((t - 0.28) / 0.26).clamp(0.0, 1.0);
        final logoOpacity = t < 0.28
            ? 0.0
            : t > 0.88
            ? (1.0 - ((t - 0.88) / 0.12)).clamp(0.0, 1.0)
            : Curves.easeOutCubic.transform(uniteT);
        final logoScale = t < 0.28
            ? 0.25
            : t < 0.56
            ? 0.25 + 0.85 * Curves.easeOutBack.transform(uniteT)
            : (1.10 - 0.10 * ((t - 0.56) / 0.20).clamp(0.0, 1.0));

        final ringT = ((t - 0.38) / 0.34).clamp(0.0, 1.0);
        final ringOpacity = t >= 0.38 && t <= 0.72
            ? math.sin(ringT * math.pi) * 0.45
            : 0.0;
        final ringScale = 0.35 + 0.9 * ringT;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 210,
              height: 168,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (ringOpacity > 0)
                    Opacity(
                      opacity: ringOpacity,
                      child: Transform.scale(
                        scale: ringScale,
                        child: Container(
                          width: 108,
                          height: 108,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.brandSoft.withValues(alpha: 0.7),
                            border: Border.all(
                              color: AppColors.brandBorder,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  for (final n in _nodes)
                    if (nodeOpacity > 0)
                      Transform.translate(
                        offset: Offset.lerp(
                          n.offset,
                          Offset.zero,
                          easeConverge,
                        )!,
                        child: Transform.scale(
                          scale: nodeScale,
                          child: Opacity(
                            opacity: nodeOpacity,
                            child: Semantics(
                              label: n.label,
                              child: Container(
                                width: 48,
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: n.color.withValues(alpha: 0.28),
                                    width: 1.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x1F0F172A),
                                      blurRadius: 12,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Icon(n.icon, size: 25, color: n.color),
                              ),
                            ),
                          ),
                        ),
                      ),
                  Opacity(
                    opacity: logoOpacity,
                    child: Transform.scale(
                      scale: logoScale,
                      child: const PamasLogoEmblem(size: 78, animate: false),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 18, letterSpacing: -0.3),
                children: [
                  TextSpan(
                    text: 'PAMAS ',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandDark,
                    ),
                  ),
                  TextSpan(
                    text: 'Connect',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.brand,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 176,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: const LinearProgressIndicator(
                  minHeight: 4,
                  color: AppColors.brand,
                  backgroundColor: AppColors.brandSoft,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.message,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Tanda merek PAMAS Connect: emblem 4 kelopak beranimasi + wordmark + slogan.
class PamasBrandMark extends StatelessWidget {
  const PamasBrandMark({
    this.onDark = false,
    this.compact = false,
    this.emblemSize,
    super.key,
  });

  final bool onDark;
  final bool compact;
  final double? emblemSize;

  @override
  Widget build(BuildContext context) {
    final primaryFg = onDark ? Colors.white : const Color(0xFF780217);
    final accentFg = onDark ? const Color(0xFFE2E8F0) : const Color(0xFFB30924);
    final subFg = onDark ? const Color(0xCCFFFFFF) : const Color(0xFF7A1C2A);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PamasLogoEmblem(
          size: emblemSize ?? (compact ? 34 : 46),
          onDark: onDark,
        ),
        SizedBox(width: compact ? 8 : 11),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: compact ? 16 : 19,
                    letterSpacing: -0.3,
                    color: primaryFg,
                    height: 1.05,
                  ),
                  children: [
                    const TextSpan(
                      text: 'PAMAS ',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text: 'Connect',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: accentFg,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (!compact) ...[
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'PERSATUAN ALUMNI DAN MAHASISWA ASPIRASI',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: subFg,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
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

    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (topInset > 0)
              SizedBox(height: topInset)
            else
              Container(height: 2.5, color: AppColors.brand),
            PortalPageFrame(
              padding: EdgeInsets.fromLTRB(
                16,
                topInset > 0 ? 8 : 10,
                12,
                bottom == null ? 10 : 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  barRow,
                  if (bottom != null) ...[const SizedBox(height: 10), bottom!],
                ],
              ),
            ),
            if (topInset > 0) Container(height: 2, color: AppColors.brand),
          ],
        ),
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
      final payload = (trimmed.startsWith('data:') && comma >= 0)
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

/// Label batas pendaftaran untuk kartu: "Ditutup", "Tutup hari ini", atau
/// "Tutup N hari lagi" (hanya bila <= 7 hari). null bila tidak perlu tampil.
String? deadlineLabel(JobItem job, {DateTime? now}) {
  if (job.deadlineMs <= 0) return null;
  if (job.isClosed) return 'Ditutup';
  final today = now ?? DateTime.now();
  final end = DateTime.fromMillisecondsSinceEpoch(job.deadlineMs);
  final days = DateTime(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (days <= 0) return 'Tutup hari ini';
  if (days <= 7) return 'Tutup $days hari lagi';
  return null;
}

/// Chip kecil berwarna dengan ikon (status lowongan).
class JobStatusChip extends StatelessWidget {
  const JobStatusChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.background,
    super.key,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Cocok untukmu" (hijau) atau "Belum sesuai: jurusan" (abu) pada lowongan.
class JobMatchChip extends StatelessWidget {
  const JobMatchChip({required this.match, super.key});

  final JobMatch match;

  @override
  Widget build(BuildContext context) {
    return match.isMatch
        ? const JobStatusChip(
            key: Key('job-match-yes'),
            label: 'Cocok untukmu',
            icon: Icons.auto_awesome_rounded,
            color: AppColors.emerald,
            background: AppColors.emeraldSoft,
          )
        : JobStatusChip(
            key: const Key('job-match-no'),
            label: match.gapLabel,
            icon: Icons.info_outline_rounded,
            color: AppColors.textSecondary,
            background: AppColors.surfaceMuted,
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
    this.match,
    super.key,
  });

  final JobItem job;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;
  final VoidCallback? onCompanyTap;
  final double? width;

  /// Kecocokan syarat utama dengan profil anggota (null = tidak ditampilkan).
  final JobMatch? match;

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
                if (job.minEducation.isNotEmpty)
                  PortalTagChip(label: 'Min. ${job.minEducation}'),
                if (deadlineLabel(job) case final label?)
                  JobStatusChip(
                    label: label,
                    icon: Icons.event_busy_rounded,
                    color: job.isClosed ? AppColors.danger : AppColors.amber,
                    background: job.isClosed
                        ? AppColors.dangerSoft
                        : AppColors.amberSoft,
                  ),
              ],
            ),
            if (match case final m? when m.hasCriteria) ...[
              const SizedBox(height: 8),
              JobMatchChip(match: m),
            ],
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
              height: 140,
              width: double.infinity,
              color: isDark ? AppColors.brand : AppColors.brandSoft,
              child: Stack(
                children: [
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: Icon(
                      Icons.menu_book_rounded,
                      size: 40,
                      color: (isDark ? Colors.white : AppColors.accent)
                          .withValues(alpha: 0.25),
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
                        final progress = (progressOverride ?? training.progress)
                            .clamp(0.0, 1.0);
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
