import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Delapan animasi aksi maskot PAMAS dari sprite sheet `7 kolom x 8 baris`.
enum MascotAction {
  semangatLompat(0, 'Semangat Lompat!'),
  lambai(1, 'Lambai!'),
  pleaseWait(2, 'Please Wait...'),
  janganBersedih(3, 'Jangan Bersedih, Tetap Semangat!'),
  horay(4, 'Horay!'),
  selamatDatang(5, 'Selamat Datang!'),
  umkm(6, 'Ayo Borong UMKM Ini!'),
  yakin(7, 'Yakin??');

  const MascotAction(this.rowIndex, this.caption);

  final int rowIndex;
  final String caption;
}

class _MascotSheetCache {
  static const String assetPath = 'assets/mascot/pamas_mascot_sheet.png';
  static const int columns = 7;
  static const double cellSize = 112;

  static ui.Image? decoded;
  static Future<ui.Image>? _pending;

  static Future<ui.Image?> load() {
    if (decoded != null) return SynchronousFuture<ui.Image?>(decoded);
    _pending ??= _decode();
    return _pending!.then<ui.Image?>((img) => img).catchError((_) => null);
  }

  static Future<ui.Image> _decode() async {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    decoded = frame.image;
    return frame.image;
  }
}

/// Widget ringan yang memutar 7 frame sprite maskot PAMAS untuk [action].
///
/// Texture sprite sheet didekode sekali dan dibagi pakai di seluruh aplikasi.
/// Saat dijalankan di `WidgetTester`, animasi berhenti pada frame representatif
/// agar `pumpAndSettle()` di test tidak timeout (kecuali [forceAnimateInTests]).
class MascotSprite extends StatefulWidget {
  const MascotSprite({
    required this.action,
    this.size = 64,
    this.cycleDuration = const Duration(milliseconds: 910),
    this.loop = true,
    this.staticFrame = 3,
    super.key,
  });

  final MascotAction action;
  final double size;
  final Duration cycleDuration;
  final bool loop;
  final int staticFrame;

  /// Aktifkan khusus di unit test yang menguji perpindahan frame animasi.
  @visibleForTesting
  static bool forceAnimateInTests = false;

  @override
  State<MascotSprite> createState() => _MascotSpriteState();
}

class _MascotSpriteState extends State<MascotSprite>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ui.Image? _sheet = _MascotSheetCache.decoded;

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains(
        'TestWidgetsFlutterBinding',
      );

  bool get _shouldAnimate =>
      !_isWidgetTest || MascotSprite.forceAnimateInTests;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.cycleDuration,
    );
    _startOrPause();
    if (_sheet == null) {
      _MascotSheetCache.load().then((img) {
        if (mounted && img != null) {
          setState(() => _sheet = img);
        }
      });
    }
  }

  void _startOrPause() {
    if (!_shouldAnimate) {
      _controller.value =
          (widget.staticFrame.clamp(0, _MascotSheetCache.columns - 1) + 0.1) /
          _MascotSheetCache.columns;
      return;
    }
    if (widget.loop) {
      _controller.repeat();
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant MascotSprite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cycleDuration != widget.cycleDuration) {
      _controller.duration = widget.cycleDuration;
    }
    if (oldWidget.action != widget.action || oldWidget.loop != widget.loop) {
      _startOrPause();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.action.caption,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final frame = (_controller.value * _MascotSheetCache.columns)
                .floor()
                .clamp(0, _MascotSheetCache.columns - 1);
            return CustomPaint(
              painter: _MascotPainter(
                sheet: _sheet,
                row: widget.action.rowIndex,
                frame: frame,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  const _MascotPainter({
    required this.sheet,
    required this.row,
    required this.frame,
  });

  final ui.Image? sheet;
  final int row;
  final int frame;

  @override
  void paint(Canvas canvas, Size size) {
    final img = sheet;
    if (img == null) return;
    const cell = _MascotSheetCache.cellSize;
    final src = Rect.fromLTWH(frame * cell, row * cell, cell, cell);
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.sheet != sheet ||
      oldDelegate.row != row ||
      oldDelegate.frame != frame;
}

/// Judul dialog standar disertai maskot PAMAS beranimasi (mis. `Yakin??`).
class MascotDialogTitle extends StatelessWidget {
  const MascotDialogTitle({
    required this.title,
    this.action = MascotAction.yakin,
    this.subtitle,
    this.mascotSize = 46,
    super.key,
  });

  final String title;
  final MascotAction action;
  final String? subtitle;
  final double mascotSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: mascotSize + 8,
          height: mascotSize + 8,
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brandBorder),
          ),
          alignment: Alignment.center,
          child: MascotSprite(action: action, size: mascotSize),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: headingStyle(17)),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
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

/// Strip/kartu status ringkas dengan animasi maskot untuk banner, UMKM, & tunggu.
class MascotStatusBanner extends StatelessWidget {
  const MascotStatusBanner({
    required this.action,
    required this.title,
    this.subtitle,
    this.trailing,
    this.mascotSize = 54,
    this.backgroundColor = AppColors.brandSoft,
    this.borderColor = AppColors.brandBorder,
    super.key,
  });

  final MascotAction action;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final double mascotSize;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          MascotSprite(action: action, size: mascotSize),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: headingStyle(14)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: bodyMutedStyle(size: 12)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}
