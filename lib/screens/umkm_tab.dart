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

/// Panggung animasi chibi mengendarai truk crane bolak-balik di area proyek.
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
      duration: const Duration(milliseconds: 5200),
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
        height: 220,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF7ED), Color(0xFFFFF0EF)],
          ),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.brandBorder),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stageWidth = constraints.maxWidth;
            const truckW = 210.0;
            const truckH = 167.0;
            final travel = math.max(0.0, stageWidth - truckW - 24);

            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                // Ping-pong horizontal drive: 0..0.5 ke kanan, 0.5..1 ke kiri.
                final goingRight = t < 0.5;
                final progress = goingRight ? (t * 2) : ((1 - t) * 2);
                final eased = Curves.easeInOut.transform(progress);
                final dx = 12 + travel * eased;
                // Getaran mesin & suspensi truk crane.
                final bounceY = math.sin(t * math.pi * 16).abs() * 3.5;
                final tilt = math.sin(t * math.pi * 8) * 0.018;
                // Efek kedipan lampu rotator crane.
                final beaconAlpha = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(t * math.pi * 14));
                final gearAngle = t * math.pi * 4;

                return Stack(
                  children: [
                    // Ikon gear proyek berputar di latar.
                    Positioned(
                      left: 18,
                      top: 16,
                      child: Transform.rotate(
                        angle: gearAngle,
                        child: Icon(
                          Icons.settings_rounded,
                          size: 28,
                          color: AppColors.amber.withValues(alpha: 0.38),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 20,
                      top: 18,
                      child: Transform.rotate(
                        angle: -gearAngle * 0.8,
                        child: Icon(
                          Icons.settings_rounded,
                          size: 22,
                          color: AppColors.brand.withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                    // Garis pembatas proyek kuning-hitam di dasar jalan.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 16,
                      child: CustomPaint(painter: _HazardStripePainter()),
                    ),
                    // Bayangan tanah di bawah crane.
                    Positioned(
                      left: dx + 26,
                      bottom: 18,
                      child: Container(
                        width: truckW - 52,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    // Kepulan debu kecil di belakang roda.
                    Positioned(
                      left: goingRight ? dx - 6 : dx + truckW - 14,
                      bottom: 24 + bounceY * 0.5,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    // Chibi mengendarai crane + cahaya rotator berkedip.
                    Positioned(
                      left: dx,
                      bottom: 18 + bounceY,
                      child: Transform.rotate(
                        angle: tilt,
                        child: Transform.flip(
                          flipX: !goingRight,
                          child: SizedBox(
                            width: truckW,
                            height: truckH,
                            child: Stack(
                              children: [
                                Positioned(
                                  left: truckW * 0.56,
                                  top: truckH * 0.20,
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          const Color(0xFFF59E0B)
                                              .withValues(alpha: beaconAlpha),
                                          const Color(0xFFF59E0B)
                                              .withValues(alpha: 0),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Image.asset(
                                  'assets/mascot/chibi_crane.png',
                                  width: truckW,
                                  height: truckH,
                                  fit: BoxFit.contain,
                                ),
                              ],
                            ),
                          ),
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
