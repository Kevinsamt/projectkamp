import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Halaman UMKM PAMAS yang masih dalam tahap penyusunan (`In Building`),
/// menampilkan animasi tower crane chibi dan ringkasan fitur yang disiapkan.
class UmkmTab extends StatelessWidget {
  const UmkmTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const InBuildingPageContent(
      title: 'UMKM PAMAS',
      subtitle: 'Lapak usaha, produk lokal, dan jasa karya alumni serta mitra PAMAS.',
      cardTitle: 'Etalase UMKM Segera Hadir',
      cardDescription:
          'Kami sedang merapikan ruang khusus bagi alumni untuk memajang '
          'produk, daftar harga, dan kontak usaha agar lebih gampang ditemukan '
          'anggota.',
      crateLabel: 'UMKM',
      popupMessages: [
        'Angkat etalase UMKM dulu...',
        'Putar ke rak sebelah kanan!',
        'Menyusun katalog usaha alumni',
        'Ketuk crane untuk info fitur',
      ],
      chips: [
        (icon: Icons.storefront_rounded, label: 'Direktori Usaha Alumni'),
        (icon: Icons.local_offer_rounded, label: 'Info Produk & Harga'),
        (icon: Icons.chat_rounded, label: 'Kontak Penjual Langsung'),
      ],
      dialogTitle: 'UMKM PAMAS',
      dialogSubtitle: 'Masih dalam tahap penyusunan',
      dialogDescription:
          'Sebentar lagi alumni dan mitra PAMAS bisa menampilkan profil '
          'usaha, foto produk, kisaran harga, hingga tautan WhatsApp penjual '
          'langsung di sini.',
      dialogFeatures: [
        (icon: Icons.storefront_rounded, label: 'Direktori Usaha Alumni & Mitra'),
        (icon: Icons.chat_rounded, label: 'Pesan Langsung via WhatsApp'),
      ],
      bannerAction: MascotAction.umkm,
      bannerTitle: 'Dukung Usaha Alumni PAMAS',
      bannerSubtitle:
          'Begitu halaman ini aktif, anggota bisa langsung melihat katalog produk dan menghubungi penjual tanpa perantara.',
    );
  }
}

/// Konten standar halaman tahap pembangunan (`In Building`) lengkap dengan
/// animasi tower crane chibi berputar kiri-kanan dan banner status.
class InBuildingPageContent extends StatelessWidget {
  const InBuildingPageContent({
    required this.title,
    required this.subtitle,
    required this.cardTitle,
    required this.cardDescription,
    required this.crateLabel,
    required this.popupMessages,
    required this.chips,
    required this.dialogTitle,
    required this.dialogSubtitle,
    required this.dialogDescription,
    required this.dialogFeatures,
    required this.bannerAction,
    required this.bannerTitle,
    required this.bannerSubtitle,
    this.extraAction,
    super.key,
  });

  final String title;
  final String subtitle;
  final String cardTitle;
  final String cardDescription;
  final String crateLabel;
  final List<String> popupMessages;
  final List<({IconData icon, String label})> chips;
  final String dialogTitle;
  final String dialogSubtitle;
  final String dialogDescription;
  final List<({IconData icon, String label})> dialogFeatures;
  final MascotAction bannerAction;
  final String bannerTitle;
  final String bannerSubtitle;
  final Widget? extraAction;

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
                        Text(title, style: headingStyle(24)),
                        const SizedBox(height: 4),
                        Text(subtitle, style: bodyMutedStyle(size: 13)),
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
                    _ChibiCraneStage(
                      crateLabel: crateLabel,
                      popupMessages: popupMessages,
                      dialogTitle: dialogTitle,
                      dialogSubtitle: dialogSubtitle,
                      dialogDescription: dialogDescription,
                      dialogFeatures: dialogFeatures,
                      dialogAction: bannerAction,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      cardTitle,
                      textAlign: TextAlign.center,
                      style: headingStyle(19),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Text(
                        cardDescription,
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 13),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final c in chips)
                          _UpcomingChip(icon: c.icon, label: c.label),
                      ],
                    ),
                    if (extraAction != null) ...[
                      const SizedBox(height: 16),
                      extraAction!,
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              MascotStatusBanner(
                action: bannerAction,
                title: bannerTitle,
                subtitle: bannerSubtitle,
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

/// Panggung animasi tower crane yang tiangnya diam di tempat sementara bagian
/// atas (kabin chibi + lengan jib) berputar kanan-kiri pada poros menara sambil
/// menaik-turunkan peti lewat kabel dan memunculkan pop-up status.
class _ChibiCraneStage extends StatefulWidget {
  const _ChibiCraneStage({
    required this.crateLabel,
    required this.popupMessages,
    required this.dialogTitle,
    required this.dialogSubtitle,
    required this.dialogDescription,
    required this.dialogFeatures,
    required this.dialogAction,
  });

  final String crateLabel;
  final List<String> popupMessages;
  final String dialogTitle;
  final String dialogSubtitle;
  final String dialogDescription;
  final List<({IconData icon, String label})> dialogFeatures;
  final MascotAction dialogAction;

  @override
  State<_ChibiCraneStage> createState() => _ChibiCraneStageState();
}

class _ChibiCraneStageState extends State<_ChibiCraneStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _cycleCount = 0;
  double _lastValue = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6200),
    );
    _controller.addListener(() {
      if (_controller.value < _lastValue) {
        _cycleCount += 1;
      }
      _lastValue = _controller.value;
    });
    if (MascotSprite.animationsActive) {
      _controller.repeat();
    } else {
      _controller.value = 0.52;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _showInfoPopup() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: MascotDialogTitle(
          title: widget.dialogTitle,
          subtitle: widget.dialogSubtitle,
          action: widget.dialogAction,
          mascotSize: 50,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.dialogDescription, style: bodyMutedStyle(size: 13)),
            const SizedBox(height: 12),
            for (var i = 0; i < widget.dialogFeatures.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _UpcomingChip(
                icon: widget.dialogFeatures[i].icon,
                label: widget.dialogFeatures[i].label,
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Material(
        color: AppColors.surfaceMuted,
        child: InkWell(
          onTap: _showInfoPopup,
          child: Container(
            height: 256,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stageWidth = constraints.maxWidth;
                const craneAspect = 513.0 / 462.0;
                const maxH = 228.0;
                const mastRatioX = 0.651;
                const slewingRingY = 0.599;
                const jibArmReachRatio = 0.622;
                const floorH = 14.0;

                // Ukuran crane disesuaikan agar saat lengan berputar penuh kiri-kanan
                // terhadap poros menara di tengah panggung tidak terpotong di tepi layar.
                final craneW = math.min(
                  maxH * craneAspect,
                  math.max(140.0, (stageWidth - 20) / (jibArmReachRatio * 2)),
                );
                final craneH = craneW / craneAspect;
                final mastStageX = stageWidth * 0.5;
                final craneLeft = mastStageX - craneW * mastRatioX;
                final craneTopY = 256.0 - floorH - craneH;
                final pivot = Offset(craneW * mastRatioX, craneH * 0.5);
                final localTrolley = Offset(craneW * 0.16, craneH * 0.338);

                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;
                    // Siklus kerja tower crane di tempat:
                    // 0.00..0.16: tarik kabel naik di sisi kiri
                    // 0.16..0.44: putar menara atas dari kiri ke kanan (slew 0 -> pi)
                    // 0.44..0.68: turunkan & tarik lagi di sisi kanan + tampilkan pop-up
                    // 0.68..0.94: putar kembali ke kiri (slew pi -> 0)
                    // 0.94..1.00: turunkan kabel kembali ke posisi awal
                    final double yaw;
                    final double cableLen;
                    final double swayAngle;

                    if (t < 0.16) {
                      final p = Curves.easeInOut.transform(t / 0.16);
                      yaw = 0;
                      cableLen = 76.0 - 52.0 * p;
                      swayAngle = math.sin(p * math.pi) * 0.025;
                    } else if (t < 0.44) {
                      final p = Curves.easeInOutCubic.transform(
                        (t - 0.16) / 0.28,
                      );
                      yaw = math.pi * p;
                      cableLen = 24.0;
                      swayAngle = math.sin(p * math.pi) * 0.15;
                    } else if (t < 0.68) {
                      yaw = math.pi;
                      final sub = (t - 0.44) / 0.24;
                      if (sub < 0.40) {
                        final p = Curves.easeOut.transform(sub / 0.40);
                        cableLen = 24.0 + 44.0 * p;
                      } else if (sub < 0.65) {
                        cableLen = 68.0;
                      } else {
                        final p = Curves.easeIn.transform((sub - 0.65) / 0.35);
                        cableLen = 68.0 - 44.0 * p;
                      }
                      swayAngle = sub < 0.35
                          ? -math.sin((sub / 0.35) * math.pi * 2) *
                              0.09 *
                              (1.0 - sub / 0.35)
                          : math.sin(sub * math.pi * 2) * 0.02;
                    } else if (t < 0.94) {
                      final p = Curves.easeInOutCubic.transform(
                        (t - 0.68) / 0.26,
                      );
                      yaw = math.pi * (1.0 - p);
                      cableLen = 24.0;
                      swayAngle = -math.sin(p * math.pi) * 0.15;
                    } else {
                      final p = Curves.easeInOut.transform((t - 0.94) / 0.06);
                      yaw = 0;
                      cableLen = 24.0 + 52.0 * p;
                      swayAngle = math.sin(p * math.pi) * 0.04;
                    }

                    final yawMatrix = Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(yaw);
                    final projectedRel = MatrixUtils.transformPoint(
                      yawMatrix,
                      localTrolley - pivot,
                    );
                    final trolleyX = mastStageX + projectedRel.dx;
                    final railY = craneTopY + pivot.dy + projectedRel.dy;
                    final edgeTurnFactor =
                        (1.0 - math.cos(yaw).abs()).clamp(0.0, 1.0);

                    final showPopup = t >= 0.44 && t <= 0.72;
                    final messages = widget.popupMessages;
                    final popupMsg = messages.isEmpty
                        ? ''
                        : messages[_cycleCount % messages.length];
                    final beaconAlpha =
                        0.22 + 0.55 * (0.5 + 0.5 * math.sin(t * math.pi * 14));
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
                              size: 24,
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
                        // Cahaya lampu rotator oranye di puncak poros menara.
                        Positioned(
                          left: mastStageX - 14,
                          top: craneTopY + craneH * 0.055 - 14,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFF59E0B).withValues(
                                alpha: beaconAlpha * 0.65,
                              ),
                            ),
                          ),
                        ),
                        // Tiang penopang menara di balik poros putar saat crane menghadap ke samping.
                        if (edgeTurnFactor > 0.05)
                          Positioned(
                            left: mastStageX - craneW * 0.045,
                            top: craneTopY + craneH * 0.10,
                            width: craneW * 0.09,
                            height: craneH * 0.52,
                            child: CustomPaint(
                              painter: _MastCorePainter(alpha: edgeTurnFactor),
                            ),
                          ),
                        // Kaki & tiang bawah tower crane tetap menancap diam di lantai proyek.
                        Positioned(
                          left: craneLeft,
                          bottom: floorH,
                          width: craneW,
                          height: craneH,
                          child: ClipRect(
                            clipper: const _VerticalFractionClipper(
                              top: slewingRingY,
                              bottom: 1.0,
                            ),
                            child: Image.asset(
                              'assets/mascot/chibi_tower_crane.png',
                              width: craneW,
                              height: craneH,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        // Bagian atas crane (kabin chibi + lengan jib) berputar kanan-kiri.
                        Positioned(
                          left: craneLeft,
                          bottom: floorH,
                          width: craneW,
                          height: craneH,
                          child: Transform(
                            alignment: Alignment.topLeft,
                            origin: pivot,
                            transform: yawMatrix,
                            child: ClipRect(
                              clipper: const _VerticalFractionClipper(
                                top: 0.0,
                                bottom: slewingRingY,
                              ),
                              child: Image.asset(
                                'assets/mascot/chibi_tower_crane.png',
                                width: craneW,
                                height: craneH,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        // Kabel hoist naik-turun + peti berayun mengikuti putaran lengan.
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _TowerHoistPainter(
                              trolleyX: trolleyX,
                              railY: railY,
                              cableLength: cableLen,
                              swayAngle: swayAngle,
                              crateLabel: widget.crateLabel,
                            ),
                          ),
                        ),
                        // Pop-up gelembung pesan di ruang terbuka saat peti diputar ke sisi kanan.
                        Positioned(
                          left: 12,
                          top: 12,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 220),
                            opacity: showPopup ? 1 : 0,
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 220),
                              scale: showPopup ? 1 : 0.88,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.brandBorder,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x14000000),
                                      blurRadius: 8,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.campaign_rounded,
                                      size: 15,
                                      color: AppColors.brand,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      popupMsg,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Petunjuk kecil di pojok kanan bawah bahwa area crane bisa diklik.
                        Positioned(
                          right: 10,
                          bottom: floorH + 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Text(
                              'Tap untuk info',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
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
        ),
      ),
    );
  }
}

class _VerticalFractionClipper extends CustomClipper<Rect> {
  const _VerticalFractionClipper({required this.top, required this.bottom});

  final double top;
  final double bottom;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
        0,
        size.height * top,
        size.width,
        size.height * bottom,
      );

  @override
  bool shouldReclip(covariant _VerticalFractionClipper oldClipper) =>
      oldClipper.top != top || oldClipper.bottom != bottom;
}

class _MastCorePainter extends CustomPainter {
  const _MastCorePainter({required this.alpha});

  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = const Color(0xFFD94436).withValues(alpha: 0.85 * alpha);
    final frame = Paint()
      ..color = const Color(0xFF1F2937).withValues(alpha: 0.7 * alpha)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final leftBar = Rect.fromLTWH(size.width * 0.18, 0, 3.2, size.height);
    final rightBar = Rect.fromLTWH(size.width * 0.82 - 3.2, 0, 3.2, size.height);
    canvas.drawRect(leftBar, fill);
    canvas.drawRect(rightBar, fill);
    canvas.drawRect(leftBar, frame);
    canvas.drawRect(rightBar, frame);

    const step = 12.0;
    for (double y = 4; y < size.height - step; y += step) {
      canvas.drawLine(
        Offset(size.width * 0.22, y),
        Offset(size.width * 0.78, y + step),
        frame,
      );
      canvas.drawLine(
        Offset(size.width * 0.78, y),
        Offset(size.width * 0.22, y + step),
        frame,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MastCorePainter old) => old.alpha != alpha;
}

class _TowerHoistPainter extends CustomPainter {
  const _TowerHoistPainter({
    required this.trolleyX,
    required this.railY,
    required this.cableLength,
    required this.swayAngle,
    required this.crateLabel,
  });

  final double trolleyX;
  final double railY;
  final double cableLength;
  final double swayAngle;
  final String crateLabel;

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
      text: TextSpan(
        text: crateLabel,
        style: const TextStyle(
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
      old.swayAngle != swayAngle ||
      old.crateLabel != crateLabel;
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
