import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Halaman UMKM PAMAS yang saat ini masih dalam tahap pembangunan (`In Building`),
/// menampilkan animasi maskot chibi mengendarai crane serta banner dukungan UMKM.
class UmkmTab extends StatelessWidget {
  const UmkmTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 820,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 24 : 16,
            28,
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
                        Text('UMKM PAMAS', style: headingStyle(24)),
                        const SizedBox(height: 4),
                        Text(
                          'Etalase produk dan usaha karya alumni serta mitra PAMAS.',
                          style: bodyMutedStyle(size: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.construction_rounded,
                          size: 14,
                          color: AppColors.amber,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'IN BUILDING',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.amber,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: EdgeInsets.all(isDesktop ? 24 : 18),
                decoration: portalCardDecoration(elevated: true),
                child: Column(
                  children: [
                    const _ChibiCraneStage(),
                    const SizedBox(height: 18),
                    Text(
                      'Halaman UMKM Sedang Dibangun',
                      textAlign: TextAlign.center,
                      style: headingStyle(19),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Text(
                        'Tim dan maskot PAMAS lagi ngebut menyiapkan katalog '
                        'usaha alumni, produk lokal, dan kontak penjual UMKM. '
                        'Nantikan peluncurannya segera!',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 13),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _UpcomingChip(
                          icon: Icons.storefront_rounded,
                          label: 'Etalase UMKM Alumni',
                        ),
                        _UpcomingChip(
                          icon: Icons.local_offer_rounded,
                          label: 'Promo Khusus Anggota',
                        ),
                        _UpcomingChip(
                          icon: Icons.chat_rounded,
                          label: 'Hubungi Penjual Langsung',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const MascotStatusBanner(
                action: MascotAction.umkm,
                title: 'Ayo Borong UMKM Ini!',
                subtitle:
                    'Segera hadir ruang khusus untuk dukung dan belanja produk usaha alumni serta mitra PAMAS.',
                mascotSize: 56,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UpcomingChip extends StatelessWidget {
  const _UpcomingChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.brand),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Panggung animasi tower crane yang dioperasikan maskot chibi di area proyek.
class _ChibiCraneStage extends StatefulWidget {
  const _ChibiCraneStage();

  @override
  State<_ChibiCraneStage> createState() => _ChibiCraneStageState();
}

class _ChibiCraneStageState extends State<_ChibiCraneStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5600),
    );
    if (MascotSprite.animationsActive) {
      _controller.repeat();
    } else {
      _controller.value = 0.25;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        height: 256,
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stageWidth = constraints.maxWidth;
            const craneAspect = 513.0 / 462.0;
            const maxH = 228.0;
            final craneW = math.min(maxH * craneAspect, stageWidth - 16);
            final craneH = craneW / craneAspect;
            final craneLeft = (stageWidth - craneW) / 2;
            const floorH = 14.0;

            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final angle = t * math.pi * 2;
                // Trolley meluncur halus bolak-balik di lengan kiri tower crane.
                final trolleyProgress = 0.5 - 0.5 * math.cos(angle);
                final trolleyX =
                    craneLeft + craneW * (0.09 + 0.34 * trolleyProgress);
                final jibY = 256.0 - floorH - craneH * (1.0 - 0.338);
                // Kabel hoist naik-turun sambil mengangkat peti "UMKM".
                final cableLen = 28.0 + 40.0 * (0.5 + 0.5 * math.sin(angle));
                final sway = math.sin(angle) * 0.08;
                final beaconAlpha =
                    0.22 + 0.55 * (0.5 + 0.5 * math.sin(t * math.pi * 12));
                final gearAngle = t * math.pi * 4;

                return Stack(
                  children: [
                    // Ikon gear proyek berputar pelan di latar.
                    Positioned(
                      left: 16,
                      top: 16,
                      child: Transform.rotate(
                        angle: gearAngle,
                        child: Icon(
                          Icons.settings_rounded,
                          size: 26,
                          color: AppColors.amber.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 18,
                      top: 18,
                      child: Transform.rotate(
                        angle: -gearAngle * 0.8,
                        child: Icon(
                          Icons.settings_rounded,
                          size: 20,
                          color: AppColors.brand.withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                    // Garis pembatas proyek kuning-hitam di dasar.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: floorH,
                      child: CustomPaint(painter: _HazardStripePainter()),
                    ),
                    // Cahaya lampu rotator oranye di puncak tower crane.
                    Positioned(
                      left: craneLeft + craneW * 0.652 - 14,
                      bottom: floorH + craneH * (1.0 - 0.055) - 14,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFF59E0B)
                              .withValues(alpha: beaconAlpha * 0.65),
                        ),
                      ),
                    ),
                    // Gambar tower crane dengan chibi operator di dalam kabin.
                    Positioned(
                      left: craneLeft,
                      bottom: floorH,
                      child: Image.asset(
                        'assets/mascot/chibi_crane.png',
                        width: craneW,
                        height: craneH,
                        fit: BoxFit.contain,
                      ),
                    ),
                    // Trolley bergerak, kabel hoist, kait, & peti "UMKM".
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TowerHoistPainter(
                          trolleyX: trolleyX,
                          railY: jibY,
                          cableLength: cableLen,
                          swayAngle: sway,
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _TowerHoistPainter extends CustomPainter {
  const _TowerHoistPainter({
    required this.trolleyX,
    required this.railY,
    required this.cableLength,
    required this.swayAngle,
  });

  final double trolleyX;
  final double railY;
  final double cableLength;
  final double swayAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Paint()
      ..color = const Color(0xFF1F2937)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    // Trolley kuning yang meluncur di rel lengan crane.
    final trolleyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(trolleyX, railY + 2), width: 22, height: 9),
      const Radius.circular(3),
    );
    canvas.drawRRect(trolleyRect, Paint()..color = const Color(0xFFFBBF24));
    canvas.drawRRect(trolleyRect, outline);

    // Kabel baja + kait + peti kayu UMKM berayun halus.
    canvas.save();
    canvas.translate(trolleyX, railY + 6);
    canvas.rotate(swayAngle);

    final cablePaint = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 1.8;
    canvas.drawLine(Offset.zero, Offset(0, cableLength), cablePaint);

    // Blok katrol kecil.
    final hookBlock = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, cableLength + 4), width: 10, height: 10),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(hookBlock, Paint()..color = const Color(0xFFF59E0B));
    canvas.drawRRect(hookBlock, outline);

    // Tali penyangga peti.
    final crateTop = cableLength + 16;
    canvas.drawLine(Offset(0, cableLength + 9), Offset(-14, crateTop), cablePaint);
    canvas.drawLine(Offset(0, cableLength + 9), Offset(14, crateTop), cablePaint);

    // Peti kayu berlabel "UMKM".
    final crateRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(-18, crateTop, 36, 28),
      const Radius.circular(4),
    );
    canvas.drawRRect(crateRect, Paint()..color = const Color(0xFFD99B52));
    canvas.drawRRect(crateRect, outline);
    canvas.drawLine(
      Offset(-18, crateTop + 6),
      Offset(18, crateTop + 6),
      outline..strokeWidth = 1.1,
    );

    final tp = TextPainter(
      text: const TextSpan(
        text: 'UMKM',
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: Color(0xFF291D0E),
          letterSpacing: 0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, crateTop + 11));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TowerHoistPainter old) =>
      old.trolleyX != trolleyX ||
      old.railY != railY ||
      old.cableLength != cableLength ||
      old.swayAngle != swayAngle;
}

class _HazardStripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFFFACC15);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final stripePaint = Paint()..color = const Color(0xFF1F2937);
    const step = 24.0;
    for (double x = -size.height; x < size.width + size.height; x += step) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + 12, size.height)
        ..lineTo(x + 12 + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, stripePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
