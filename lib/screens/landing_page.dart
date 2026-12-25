import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sambung_app/screens/about_pamas_page.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Tab portal yang dituju dari halaman informasi.
enum PortalEntry { beranda, lowongan }

// ---------------------------------------------------------------------------
// Token desain — disalin persis dari desain "PAMAS Connect · Landing page".
// ---------------------------------------------------------------------------
const _brand = Color(0xFFA10019);
const _brandDark = Color(0xFF78000F);
const _ink = Color(0xFF0F172A);
const _slate = Color(0xFF475569);
const _slate700 = Color(0xFF334155);
const _line = Color(0xFFE2E8F0);
const _page = Color(0xFFF7F8FA);
const _pink = Color(0xFFFFF1F2);
const _pinkLine = Color(0xFFFBD5DA);
const _footerBg = Color(0xFF4A0A12);
const _footerText = Color(0xFFFFE1E5);

const _kMaxWidth = 1200.0;
const _kGutter = 24.0;

TextStyle _t(
  double size, {
  FontWeight w = FontWeight.w400,
  Color c = _ink,
  double? h,
  double? ls,
}) => GoogleFonts.mulish(
  fontSize: size,
  fontWeight: w,
  color: c,
  height: h,
  letterSpacing: ls,
);

/// Jumlah kolom ala CSS `repeat(auto-fit, minmax(min, 1fr))`.
int _autoCols(double width, double minItem, double gap, int count) {
  final cols = ((width + gap) / (minItem + gap)).floor();
  return math.max(1, math.min(cols, math.max(1, count)));
}

/// Grid tanpa overflow: Row + Expanded per baris.
Widget _grid(
  List<Widget> items,
  int cols,
  double gap, {
  bool equalHeight = true,
}) {
  final rows = <Widget>[];
  for (var i = 0; i < items.length; i += cols) {
    final cells = <Widget>[];
    for (var c = 0; c < cols; c++) {
      if (c > 0) cells.add(SizedBox(width: gap));
      final idx = i + c;
      cells.add(
        Expanded(child: idx < items.length ? items[idx] : const SizedBox()),
      );
    }
    if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
    final row = Row(
      crossAxisAlignment: equalHeight
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: cells,
    );
    rows.add(equalHeight ? IntrinsicHeight(child: row) : row);
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
}

/// Halaman informasi PAMAS untuk versi **web**, sebelum masuk ke Beranda.
/// Aplikasi Android tidak menampilkan halaman ini (langsung ke Beranda).
class LandingPage extends StatefulWidget {
  const LandingPage({required this.onEnter, super.key});

  /// Masuk ke portal pada tab tertentu.
  final ValueChanged<PortalEntry> onEnter;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _lowonganKey = GlobalKey();
  final _kabarKey = GlobalKey();
  final _bergabungKey = GlobalKey();
  final _tentangKey = GlobalKey();

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Pengunjung dapat membuka Beranda & UMKM sebagai tamu; fitur lain
  /// tetap khusus anggota dan membuka layar login.
  Future<void> _signIn() => openLoginScreen(context);

  void _enter() => widget.onEnter(PortalEntry.beranda);

  void _openAbout() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AboutPamasPage()));
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    // Pengunjung hanya menerima jumlah dari server, bukan isi portal.
    final jobsCount = store.publicJobCount;
    final postsCount = store.publicPostCount;

    return Scaffold(
      backgroundColor: _page,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = constraints.maxWidth;
          final content = math.min(viewport, _kMaxWidth) - _kGutter * 2;
          final links = <(String, VoidCallback)>[
            ('Lowongan', () => _scrollTo(_lowonganKey)),
            ('Kabar Pasukan', () => _scrollTo(_kabarKey)),
            ('Cara bergabung', () => _scrollTo(_bergabungKey)),
            ('Tentang', () => _scrollTo(_tentangKey)),
          ];
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  showNav: viewport >= 900,
                  compact: content < 420,
                  links: links,
                  onSignIn: _signIn,
                ),
              ),
              SliverToBoxAdapter(
                child: _Hero(
                  content: content,
                  jobsCount: jobsCount,
                  postsCount: postsCount,
                  onSignIn: _signIn,
                  onEnter: _enter,
                ),
              ),
              SliverToBoxAdapter(child: _Features(content: content)),
              SliverToBoxAdapter(
                child: _LatestJobs(
                  key: _lowonganKey,
                  content: content,
                  jobsCount: jobsCount,
                  onSignIn: _signIn,
                ),
              ),
              SliverToBoxAdapter(
                child: _LatestPosts(
                  key: _kabarKey,
                  content: content,
                  postsCount: postsCount,
                  onSignIn: _signIn,
                ),
              ),
              SliverToBoxAdapter(
                child: _JoinAndAbout(
                  content: content,
                  joinKey: _bergabungKey,
                  aboutKey: _tentangKey,
                  onSignIn: _signIn,
                  onOpenAbout: _openAbout,
                ),
              ),
              SliverToBoxAdapter(child: _Inspiration(content: content)),
              SliverToBoxAdapter(
                child: _Footer(content: content, links: links),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Komponen dasar
// ---------------------------------------------------------------------------

class _Bounded extends StatelessWidget {
  const _Bounded({required this.child, this.top = 0, this.bottom = 0});

  final Widget child;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _kMaxWidth),
        child: Padding(
          padding: EdgeInsets.fromLTRB(_kGutter, top, _kGutter, bottom),
          child: child,
        ),
      ),
    );
  }
}

/// Logo 4 kelopak PAMAS beranimasi (memakai [PamasLogoEmblem] bersama,
/// dan tetap tenang untuk watermark dekoratif berukuran besar).
class _PamasMark extends StatelessWidget {
  const _PamasMark({required this.size, this.white = false});

  final double size;
  final bool white;

  @override
  Widget build(BuildContext context) {
    return PamasLogoEmblem(size: size, onDark: white, animate: size < 200);
  }
}

ButtonStyle _filledStyle({
  required double height,
  double radius = 12,
  double fontSize = 16,
  FontWeight weight = FontWeight.w800,
  double hPad = 24,
}) => FilledButton.styleFrom(
  backgroundColor: _brand,
  foregroundColor: Colors.white,
  elevation: 0,
  minimumSize: Size(0, height),
  padding: EdgeInsets.symmetric(horizontal: hPad),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
  textStyle: _t(fontSize, w: weight),
);

ButtonStyle _outlinedStyle({
  required double height,
  required Color color,
  required Color border,
  double fontSize = 16,
  FontWeight weight = FontWeight.w800,
  double hPad = 24,
}) => OutlinedButton.styleFrom(
  foregroundColor: color,
  backgroundColor: Colors.transparent,
  minimumSize: Size(0, height),
  padding: EdgeInsets.symmetric(horizontal: hPad),
  side: BorderSide(color: border, width: 1.5),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  textStyle: _t(fontSize, w: weight),
);

class _TextLink extends StatelessWidget {
  const _TextLink({
    required this.label,
    required this.onTap,
    this.vertical = 10,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: vertical),
        child: Text(
          label,
          style: _t(15, w: FontWeight.w800, c: _brand),
        ),
      ),
    );
  }
}

/// Ikon garis (stroke 1.9, ujung bulat) — path disalin dari SVG desain.
enum _Glyph { briefcase, chat, cap, shop, lock, check }

class _LineIcon extends StatelessWidget {
  const _LineIcon(this.glyph, {required this.color, this.size = 22});

  final _Glyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _LineIconPainter(glyph, color)),
    );
  }
}

class _LineIconPainter extends CustomPainter {
  const _LineIconPainter(this.glyph, this.color);

  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas
      ..save()
      ..scale(s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p = Path();
    switch (glyph) {
      case _Glyph.briefcase:
        p
          ..addRRect(RRect.fromLTRBR(3, 7, 21, 20, const Radius.circular(2)))
          ..moveTo(9, 7)
          ..lineTo(9, 5)
          ..arcToPoint(const Offset(11, 3), radius: const Radius.circular(2))
          ..lineTo(13, 3)
          ..arcToPoint(const Offset(15, 5), radius: const Radius.circular(2))
          ..lineTo(15, 7)
          ..moveTo(3, 13)
          ..lineTo(21, 13);
      case _Glyph.chat:
        p
          ..moveTo(4, 5)
          ..lineTo(20, 5)
          ..lineTo(20, 16)
          ..lineTo(9, 16)
          ..lineTo(4, 20)
          ..close();
      case _Glyph.cap:
        p
          ..moveTo(2, 9)
          ..lineTo(12, 4)
          ..lineTo(22, 9)
          ..lineTo(12, 14)
          ..close()
          ..moveTo(6, 11)
          ..lineTo(6, 16)
          ..cubicTo(6, 17.7, 8.7, 19, 12, 19)
          ..cubicTo(15.3, 19, 18, 17.7, 18, 16)
          ..lineTo(18, 11)
          ..moveTo(22, 9)
          ..lineTo(22, 15);
      case _Glyph.shop:
        p
          ..moveTo(4, 9)
          ..lineTo(5.5, 4)
          ..lineTo(18.5, 4)
          ..lineTo(20, 9)
          ..moveTo(4, 9)
          ..lineTo(4, 20)
          ..lineTo(20, 20)
          ..lineTo(20, 9)
          ..moveTo(4, 9)
          ..cubicTo(4, 10.7, 5.8, 12, 8, 12)
          ..cubicTo(10.2, 12, 12, 10.7, 12, 9)
          ..cubicTo(12, 10.7, 13.8, 12, 16, 12)
          ..cubicTo(18.2, 12, 20, 10.7, 20, 9)
          ..moveTo(10, 20)
          ..lineTo(10, 15)
          ..lineTo(14, 15)
          ..lineTo(14, 20);
      case _Glyph.lock:
        p
          ..addRRect(RRect.fromLTRBR(5, 11, 19, 21, const Radius.circular(2)))
          ..moveTo(8, 11)
          ..lineTo(8, 8)
          ..arcToPoint(const Offset(16, 8), radius: const Radius.circular(4))
          ..lineTo(16, 11);
      case _Glyph.check:
        p
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9))
          ..moveTo(8, 12.5)
          ..lineTo(10.5, 15)
          ..lineTo(16, 9.5);
    }
    canvas
      ..drawPath(p, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_LineIconPainter old) =>
      old.glyph != glyph || old.color != color;
}

class _IconBox extends StatelessWidget {
  const _IconBox({
    required this.icon,
    required this.bg,
    required this.fg,
    this.size = 44,
    this.radius = 12,
    this.iconSize = 22,
    this.circle = false,
  });

  final _Glyph icon;
  final Color bg;
  final Color fg;
  final double size;
  final double radius;
  final double iconSize;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
      child: _LineIcon(icon, size: iconSize, color: fg),
    );
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({
    required this.title,
    required this.subtitle,
    required this.compact,
    this.action,
  });

  final String title;
  final String subtitle;
  final bool compact;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: _t(compact ? 26 : 32, w: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(subtitle, style: _t(16, c: _slate, h: 1.5)),
      ],
    );
    // Seperti flex-wrap di desain: layar sempit → link turun ke bawah judul.
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          if (action != null) ...[const SizedBox(height: 4), action!],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: heading),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({
    required this.showNav,
    required this.compact,
    required this.links,
    required this.onSignIn,
  });

  final bool showNav;
  final bool compact;
  final List<(String, VoidCallback)> links;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: topInset > 0
              ? BorderSide.none
              : const BorderSide(color: _brand, width: 3),
          bottom: BorderSide(
            color: topInset > 0 ? _brand : _line,
            width: topInset > 0 ? 2 : 1,
          ),
        ),
      ),
      child: _Bounded(
        top: 14 + topInset,
        bottom: 14,
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  _PamasMark(size: compact ? 30 : 42),
                  SizedBox(width: compact ? 8 : 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'PAMAS ',
                                  style: _t(
                                    compact ? 17 : 22,
                                    w: FontWeight.w900,
                                    c: _brandDark,
                                    h: 1,
                                  ),
                                ),
                                TextSpan(
                                  text: 'Connect',
                                  style: _t(
                                    compact ? 17 : 22,
                                    w: FontWeight.w800,
                                    c: _brand,
                                    h: 1,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(height: 2),
                          Text(
                            'PERSATUAN ALUMNI DAN MAHASISWA ASPIRASI',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _t(
                              10.5,
                              w: FontWeight.w800,
                              c: _brand,
                              ls: 1.26,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (showNav) ...[
              for (final (label, onTap) in links)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        label,
                        style: _t(15, w: FontWeight.w600, c: _slate700),
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 17),
            ],
            OutlinedButton(
              key: const Key('landing-enter-header'),
              onPressed: onSignIn,
              style: _outlinedStyle(
                height: compact ? 36 : 44,
                color: _ink,
                border: _line,
                fontSize: compact ? 13 : 15,
                weight: FontWeight.w700,
                hPad: compact ? 14 : 20,
              ),
              child: const Text('Masuk'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hero
// ---------------------------------------------------------------------------

class _Hero extends StatelessWidget {
  const _Hero({
    required this.content,
    required this.jobsCount,
    required this.postsCount,
    required this.onSignIn,
    required this.onEnter,
  });

  final double content;
  final int jobsCount;
  final int postsCount;
  final VoidCallback onSignIn;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    // flex: 1 1 520px (teks) + flex: 1 1 460px (visual), gap 48px.
    final sideBySide = content >= 520 + 460 + 48;
    final copy = _HeroCopy(
      compact: content < 640,
      jobsCount: jobsCount,
      postsCount: postsCount,
      onSignIn: onSignIn,
      onEnter: onEnter,
    );

    final Widget body;
    if (sideBySide) {
      final extra = (content - 48 - 980) / 2;
      body = Row(
        children: [
          SizedBox(width: 520 + extra, child: copy),
          const SizedBox(width: 48),
          _HeroVisual(
            width: 460 + extra,
            jobsCount: jobsCount,
            onSignIn: onSignIn,
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          copy,
          const SizedBox(height: 48),
          Center(
            child: _HeroVisual(
              width: math.min(content, 560),
              jobsCount: jobsCount,
              onSignIn: onSignIn,
            ),
          ),
        ],
      );
    }
    // Latar gradasi lembut (merah muda → putih) + cahaya marun tipis di
    // belakang visual agar hero tidak terasa putih polos.
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFFFF1F3), Color(0xFFFBDDE3)],
          stops: [0, 0.5, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.7, -0.1),
            radius: 0.9,
            colors: [Color(0x26A10019), Color(0x00A10019)],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.95, -0.9),
              radius: 0.7,
              colors: [Color(0x33FBD5DA), Color(0x00FBD5DA)],
            ),
          ),
          child: _Bounded(top: 56, bottom: 72, child: body),
        ),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({
    required this.compact,
    required this.jobsCount,
    required this.postsCount,
    required this.onSignIn,
    required this.onEnter,
  });

  final bool compact;
  final int jobsCount;
  final int postsCount;
  final VoidCallback onSignIn;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final h1 = compact ? 32.0 : 52.0;
    final ctaButtons = compact
        ? Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('landing-jobs'),
                  onPressed: onSignIn,
                  style: _filledStyle(
                    height: 46,
                    radius: 8,
                    fontSize: 14,
                    hPad: 12,
                  ),
                  child: const Text(
                    'Masuk anggota',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  key: const Key('landing-enter'),
                  onPressed: onEnter,
                  style: _outlinedStyle(
                    height: 46,
                    color: _brand,
                    border: _brand,
                    fontSize: 14,
                    hPad: 12,
                  ),
                  child: const Text(
                    'Buka Beranda',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          )
        : Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                key: const Key('landing-jobs'),
                onPressed: onSignIn,
                style: _filledStyle(height: 50, radius: 8, fontSize: 15),
                icon: const _LineIcon(_Glyph.lock, color: Colors.white),
                label: const Text('Masuk sebagai anggota'),
              ),
              OutlinedButton(
                key: const Key('landing-enter'),
                onPressed: onEnter,
                style: _outlinedStyle(
                  height: 50,
                  color: _brand,
                  border: _brand,
                  fontSize: 15,
                ),
                child: const Text('Buka Beranda'),
              ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                color: _brand,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'PORTAL RESMI PAMAS · SOFYAN TAN',
                style: _t(11.5, w: FontWeight.w800, c: _brand, ls: 0.9),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Lowongan resmi dan kabar sesama anggota '),
              TextSpan(
                text: 'PAMAS',
                style: _t(h1, w: FontWeight.w900, c: _brand, h: 1.08),
              ),
            ],
          ),
          // -0.03em (desain -0.02em): metrik Mulish Black di Flutter sedikit
          // lebih lebar, ini menjaga patah baris sama dengan desain.
          style: _t(h1, w: FontWeight.w900, h: 1.08, ls: -0.03 * h1),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'Lowongan kerja diunggah langsung oleh admin dari perusahaan '
            'mitra, disertai ruang berbagi kabar sesama alumni dan '
            'mahasiswa. Beranda kabar dan UMKM dapat dilihat langsung, '
            'sedangkan lowongan dan fitur anggota terkunci sebelum masuk.',
            style: _t(compact ? 15 : 17.5, c: _slate, h: 1.6),
          ),
        ),
        const SizedBox(height: 22),
        ctaButtons,
        const SizedBox(height: 22),
        _HeroStatsBar(
          compact: compact,
          jobsCount: jobsCount,
          postsCount: postsCount,
        ),
      ],
    );
  }
}

class _HeroStatsBar extends StatelessWidget {
  const _HeroStatsBar({
    required this.compact,
    required this.jobsCount,
    required this.postsCount,
  });

  final bool compact;
  final int jobsCount;
  final int postsCount;

  @override
  Widget build(BuildContext context) {
    Widget cell(String value, String label, {bool accent = false}) => Expanded(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 18,
          vertical: compact ? 12 : 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(
                compact ? 18 : 22,
                w: FontWeight.w800,
                c: accent ? _brand : _ink,
                h: 1.1,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(compact ? 11.5 : 13, w: FontWeight.w600, c: _slate),
            ),
          ],
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _line),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell('$jobsCount', 'Lowongan aktif', accent: true),
            const VerticalDivider(width: 1, thickness: 1, color: _line),
            cell('$postsCount', 'Kabar Pasukan'),
          ],
        ),
      ),
    );
  }
}

/// Visual hero: panel marun + laptop (depan) + ponsel (belakang) + kartu
/// lowongan melayang.
class _HeroVisual extends StatelessWidget {
  const _HeroVisual({
    required this.width,
    required this.jobsCount,
    required this.onSignIn,
  });

  /// Lebar kolom yang tersedia.
  final double width;
  final int jobsCount;
  final VoidCallback onSignIn;

  static const _height = 600.0;
  static const _minWidth = 500.0;

  @override
  Widget build(BuildContext context) {
    final w = math.max(width, _minWidth);
    final stage = SizedBox(
      width: w,
      height: _height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 40,
            right: 0,
            top: 40,
            bottom: 30,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: const ColoredBox(
                color: _brand,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      right: -90,
                      top: -70,
                      width: 380,
                      height: 380,
                      child: Opacity(
                        opacity: 0.1,
                        child: _PamasMark(size: 380, white: true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // HP di belakang (kanan atas), laptop di depan.
          const Positioned(
            right: 10,
            top: 0,
            width: 250,
            height: 485,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 290,
                height: 562,
                child: _BerandaPhoneMockup(),
              ),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 64,
            width: math.min(w - 30, 480),
            child: const _LaptopFrame(
              semanticLabel: 'Pratinjau Beranda PAMAS Connect di laptop',
              child: _BerandaDesktopScreen(),
            ),
          ),
          Positioned(
            left: 0,
            top: 8,
            width: 250,
            child: _FloatingJobsCard(jobsCount: jobsCount, onSignIn: onSignIn),
          ),
        ],
      ),
    );
    if (width >= _minWidth) return stage;
    return SizedBox(
      width: width,
      child: FittedBox(fit: BoxFit.scaleDown, child: stage),
    );
  }
}

class _FloatingJobsCard extends StatelessWidget {
  const _FloatingJobsCard({required this.jobsCount, required this.onSignIn});

  final int jobsCount;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E280008),
            blurRadius: 40,
            offset: Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Lowongan terbaru',
                  style: _t(15, w: FontWeight.w700),
                ),
              ),
              const _LineIcon(_Glyph.lock, color: _brand),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            jobsCount > 0
                ? 'Ada $jobsCount lowongan aktif'
                : 'Lowongan resmi PAMAS',
            style: _t(20, w: FontWeight.w900, c: _brand),
          ),
          const SizedBox(height: 10),
          Text(
            'Masuk dulu untuk melihat detail dan melamar.',
            style: _t(13.5, c: _slate, h: 1.5),
          ),
          const SizedBox(height: 10),
          FilledButton(
            key: const Key('landing-jobs-locked'),
            onPressed: onSignIn,
            style: _filledStyle(
              height: 44,
              radius: 10,
              fontSize: 14.5,
              weight: FontWeight.w700,
              hPad: 12,
            ),
            child: const Text('Masuk sebagai anggota'),
          ),
        ],
      ),
    );
  }
}

class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child, required this.semanticLabel});

  final Widget child;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: const Color(0xFF1E293B), width: 2.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x330F172A),
              blurRadius: 28,
              offset: Offset(0, 14),
            ),
          ],
        ),
        padding: const EdgeInsets.all(9),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            color: _page,
            child: Column(
              children: [
                Container(
                  height: 18,
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: Container(
                    width: 64,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bingkai laptop: layar 16:10 berbezel gelap + alas keyboard perak.
class _LaptopFrame extends StatelessWidget {
  const _LaptopFrame({required this.child, required this.semanticLabel});

  /// Isi layar, digambar pada ukuran desain 560×350 lalu diskalakan.
  final Widget child;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final total = constraints.maxWidth;
          final lid = total / 1.1;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: lid,
                padding: const EdgeInsets.fromLTRB(9, 14, 9, 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                    bottom: Radius.circular(4),
                  ),
                  border: Border.all(color: const Color(0xFF1E293B), width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x400F172A),
                      blurRadius: 36,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: FittedBox(
                          fit: BoxFit.fill,
                          child: SizedBox(
                            width: 560,
                            height: 350,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                    // Kamera depan.
                    Positioned(
                      top: -9,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: Color(0xFF334155),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Alas keyboard.
              Container(
                width: total,
                height: 13,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFF1F5F9),
                      Color(0xFFCBD5E1),
                      Color(0xFF94A3B8),
                    ],
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(2),
                    bottom: Radius.circular(12),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x330F172A),
                      blurRadius: 18,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                alignment: Alignment.topCenter,
                child: Container(
                  width: total * 0.16,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Color(0xFF94A3B8),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Beranda PAMAS Connect versi web/desktop di layar laptop (560×350).
class _BerandaDesktopScreen extends StatelessWidget {
  const _BerandaDesktopScreen();

  @override
  Widget build(BuildContext context) {
    Widget card({required Widget child, EdgeInsets? padding}) => Container(
      padding: padding ?? const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: child,
    );

    Widget navItem(String label, {bool active = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: _t(
              10.5,
              w: active ? FontWeight.w800 : FontWeight.w600,
              c: active ? _brand : _slate,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 22,
            height: 2,
            color: active ? _brand : Colors.transparent,
          ),
        ],
      ),
    );

    Widget jobRow(String initial, String title, String meta, Color tint) =>
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  initial,
                  style: _t(10, w: FontWeight.w900, c: tint),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(9.5, w: FontWeight.w700),
                    ),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(8, c: _slate),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.lock_outline_rounded, size: 11, color: _slate),
            ],
          ),
        );

    return ColoredBox(
      color: _page,
      child: Column(
        children: [
          Container(height: 3, color: _brand),
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: _line)),
            ),
            child: Row(
              children: [
                const PamasLogoEmblem(size: 22),
                const SizedBox(width: 7),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: 'PAMAS',
                        style: _t(12.5, w: FontWeight.w800, c: _brandDark),
                      ),
                      TextSpan(
                        text: ' Connect',
                        style: _t(12.5, w: FontWeight.w700, c: _ink),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          navItem('Beranda', active: true),
                          navItem('Lowongan'),
                          navItem('Pelatihan'),
                          navItem('UMKM'),
                        ],
                      ),
                    ),
                  ),
                ),
                const Icon(
                  Icons.notifications_none_rounded,
                  size: 16,
                  color: _slate,
                ),
                const SizedBox(width: 10),
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _pink,
                    shape: BoxShape.circle,
                    border: Border.all(color: _pinkLine),
                  ),
                  child: Text(
                    'KS',
                    style: _t(8.5, w: FontWeight.w800, c: _brand),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRect(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          card(
                            child: Row(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _pink,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _pinkLine),
                                  ),
                                  child: Text(
                                    'KS',
                                    style: _t(9, w: FontWeight.w800, c: _brand),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _page,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: _line),
                                    ),
                                    child: Text(
                                      'Bagikan kabar untuk sesama anggota...',
                                      style: _t(9.5, c: _slate),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const MascotSprite(
                                  action: MascotAction.semangatLompat,
                                  size: 26,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        color: _pink,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        'KP',
                                        style: _t(
                                          8.5,
                                          w: FontWeight.w800,
                                          c: _brand,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Kabar Pasukan',
                                            style: _t(10, w: FontWeight.w700),
                                          ),
                                          Text(
                                            'Alumni · Baru saja',
                                            style: _t(8, c: _slate),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _pink,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        'Info Loker',
                                        style: _t(
                                          7.5,
                                          w: FontWeight.w700,
                                          c: _brand,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  'Dibuka lowongan Staf Admin & Magang Kampus '
                                  'untuk anggota PAMAS wilayah Medan dan Jakarta.',
                                  style: _t(9.2, c: _slate700, h: 1.4),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  height: 118,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [_brand, _brandDark],
                                    ),
                                  ),
                                  child: Stack(
                                    children: [
                                      const Positioned(
                                        right: -18,
                                        bottom: -24,
                                        child: Opacity(
                                          opacity: 0.18,
                                          child: _PamasMark(
                                            size: 120,
                                            white: true,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Text(
                                              'Job Fair PAMAS 2026',
                                              style: _t(
                                                13,
                                                w: FontWeight.w900,
                                                c: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Ide · Karya · Karier · Jejaring',
                                              style: _t(
                                                8.5,
                                                w: FontWeight.w600,
                                                c: _footerText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Lowongan terbaru',
                                        style: _t(10.5, w: FontWeight.w800),
                                      ),
                                    ),
                                    Text(
                                      'Lihat semua',
                                      style: _t(
                                        8,
                                        w: FontWeight.w700,
                                        c: _brand,
                                      ),
                                    ),
                                  ],
                                ),
                                jobRow(
                                  'M',
                                  'Staf Admin Keuangan',
                                  'Mitra PAMAS · Medan',
                                  _brand,
                                ),
                                jobRow(
                                  'K',
                                  'Magang Kampus',
                                  'Mitra PAMAS · Jakarta',
                                  const Color(0xFF0369A1),
                                ),
                                jobRow(
                                  'D',
                                  'Desainer Grafis',
                                  'Mitra PAMAS · Remote',
                                  const Color(0xFF7C3AED),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          card(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 9,
                            ),
                            child: const Row(
                              children: [
                                Expanded(
                                  child: _MiniShortcutChip(
                                    icon: Icons.assignment_turned_in_outlined,
                                    label: 'Lamaran',
                                    color: _brand,
                                    bg: _pink,
                                  ),
                                ),
                                Expanded(
                                  child: _MiniShortcutChip(
                                    icon: Icons.school_outlined,
                                    label: 'Pelatihan',
                                    color: Color(0xFF7C3AED),
                                    bg: Color(0xFFF3E8FF),
                                  ),
                                ),
                                Expanded(
                                  child: _MiniShortcutChip(
                                    icon: Icons.storefront_outlined,
                                    label: 'UMKM',
                                    color: Color(0xFFB45309),
                                    bg: Color(0xFFFEF3C7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          card(
                            child: Row(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3E8FF),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: const Icon(
                                    Icons.school_outlined,
                                    size: 14,
                                    color: Color(0xFF7C3AED),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Pelatihan CV & Wawancara',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _t(9.5, w: FontWeight.w700),
                                      ),
                                      Text(
                                        'Sabtu ini · Daring',
                                        style: _t(8, c: _slate),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BerandaPhoneMockup extends StatelessWidget {
  const _BerandaPhoneMockup();

  @override
  Widget build(BuildContext context) {
    return _PhoneFrame(
      semanticLabel: 'Pratinjau langsung Beranda PAMAS Connect di ponsel',
      child: Column(
        children: [
          Container(height: 2.5, color: _brand),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: _line)),
            ),
            child: Row(
              children: [
                const PamasLogoEmblem(size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: 'PAMAS',
                              style: _t(12, w: FontWeight.w800, c: _brandDark),
                            ),
                            TextSpan(
                              text: ' Connect',
                              style: _t(12, w: FontWeight.w700, c: _ink),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'Pasukan Alumni & Mahasiswa',
                        style: _t(8.5, w: FontWeight.w500, c: _slate),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.info_outline_rounded, size: 15, color: _slate),
                const SizedBox(width: 8),
                const Icon(
                  Icons.notifications_none_rounded,
                  size: 16,
                  color: _slate,
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _line),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _pink,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _pinkLine),
                                  ),
                                  child: Text(
                                    'KS',
                                    style: _t(
                                      9.5,
                                      w: FontWeight.w800,
                                      c: _brand,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _page,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: _line),
                                    ),
                                    child: Text(
                                      'Mulai posting...',
                                      style: _t(10, c: _slate),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const MascotSprite(
                                  action: MascotAction.semangatLompat,
                                  size: 26,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Divider(height: 1, color: _line),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _MiniComposerBtn(
                                  icon: Icons.edit_note_rounded,
                                  label: 'Tulis',
                                  color: _brand,
                                ),
                                Container(width: 1, height: 14, color: _line),
                                _MiniComposerBtn(
                                  icon: Icons.work_outline_rounded,
                                  label: 'Cari loker',
                                  color: const Color(0xFF0369A1),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _line),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                              child: _MiniShortcutChip(
                                icon: Icons.assignment_turned_in_outlined,
                                label: 'Lamaran',
                                color: _brand,
                                bg: _pink,
                              ),
                            ),
                            Expanded(
                              child: _MiniShortcutChip(
                                icon: Icons.school_outlined,
                                label: 'Pelatihan',
                                color: Color(0xFF7C3AED),
                                bg: Color(0xFFF3E8FF),
                              ),
                            ),
                            Expanded(
                              child: _MiniShortcutChip(
                                icon: Icons.storefront_outlined,
                                label: 'UMKM',
                                color: Color(0xFFB45309),
                                bg: Color(0xFFFEF3C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: _pink,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    'KP',
                                    style: _t(
                                      8.5,
                                      w: FontWeight.w800,
                                      c: _brand,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Kabar Pasukan',
                                        style: _t(
                                          10,
                                          w: FontWeight.w700,
                                          c: _ink,
                                        ),
                                      ),
                                      Text(
                                        'Alumni · Baru saja',
                                        style: _t(8, c: _slate),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _pink,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Info Loker',
                                    style: _t(
                                      7.5,
                                      w: FontWeight.w700,
                                      c: _brand,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Text(
                              'Dibuka lowongan Staf Admin & Magang Kampus untuk anggota PAMAS wilayah Medan dan Jakarta.',
                              style: _t(9.2, c: _slate700, h: 1.4),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _pinkLine),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x260F172A),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const MascotSprite(
                          action: MascotAction.lambai,
                          size: 22,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'AI · Admin',
                          style: _t(8.5, w: FontWeight.w800, c: _brand),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: _line)),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: _MiniNavItem(
                    icon: Icons.home_rounded,
                    label: 'Beranda',
                    active: true,
                  ),
                ),
                Expanded(
                  child: _MiniNavItem(
                    icon: Icons.work_outline_rounded,
                    label: 'Lowongan',
                    active: false,
                  ),
                ),
                Expanded(
                  child: _MiniNavItem(
                    icon: Icons.person_outline_rounded,
                    label: 'Profil',
                    active: false,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniComposerBtn extends StatelessWidget {
  const _MiniComposerBtn({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: _t(9, w: FontWeight.w700, c: _slate700),
          ),
        ],
      ),
    );
  }
}

class _MiniShortcutChip extends StatelessWidget {
  const _MiniShortcutChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.bg,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: _t(8.2, w: FontWeight.w700, c: _ink),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _MiniNavItem extends StatelessWidget {
  const _MiniNavItem({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = active ? _brand : _slate;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(height: 2),
        Text(
          label,
          style: _t(8, w: active ? FontWeight.w800 : FontWeight.w600, c: c),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Kenapa PAMAS Connect
// ---------------------------------------------------------------------------

class _Features extends StatelessWidget {
  const _Features({required this.content});

  final double content;

  static const _items = [
    (
      _Glyph.briefcase,
      _pink,
      _brand,
      'Lowongan resmi',
      'Diunggah langsung oleh admin dari perusahaan mitra, lalu bisa '
          'dilamar dari satu tempat.',
    ),
    (
      _Glyph.chat,
      Color(0xFFE1F0F5),
      Color(0xFF005473),
      'Kabar Pasukan',
      'Ruang berbagi info dan peluang antara alumni, mahasiswa, dan admin '
          'PAMAS.',
    ),
    (
      _Glyph.cap,
      Color(0xFFF3EEFF),
      Color(0xFF7C3AED),
      'Pelatihan',
      'Ikut pelatihan untuk menambah keterampilan dan naik kelas di dunia '
          'kerja.',
    ),
    (
      _Glyph.shop,
      Color(0xFFFDF3E4),
      Color(0xFFB45309),
      'UMKM anggota',
      'Kenalkan usaha milik anggota supaya didukung sesama alumni.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final compact = content < 640;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: _line),
          bottom: BorderSide(color: _line),
        ),
      ),
      child: _Bounded(
        top: 72,
        bottom: 72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Kenapa PAMAS Connect',
                      style: _t(14, w: FontWeight.w800, c: _brand),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Semua yang anggota butuhkan, di satu tempat',
                      style: _t(
                        compact ? 28 : 36,
                        w: FontWeight.w900,
                        h: 1.15,
                        ls: compact ? -0.28 : -0.36,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 36),
            _grid(
              [
                for (final it in _items)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _IconBox(
                          icon: it.$1,
                          bg: it.$2,
                          fg: it.$3,
                          size: 52,
                          radius: 16,
                          iconSize: 26,
                        ),
                        const SizedBox(height: 12),
                        Text(it.$4, style: _t(19, w: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Text(it.$5, style: _t(15, c: _slate, h: 1.6)),
                      ],
                    ),
                  ),
              ],
              _autoCols(content, 240, 18, _items.length),
              18,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Lowongan terbaru (terkunci untuk tamu)
// ---------------------------------------------------------------------------

class _LatestJobs extends StatelessWidget {
  const _LatestJobs({
    required this.content,
    required this.jobsCount,
    required this.onSignIn,
    super.key,
  });

  final double content;
  final int jobsCount;
  final VoidCallback onSignIn;

  static const _tints = [
    (Color(0xFFE1F0F5), Color(0xFFE1F0F5), 0.70, 0.45, 96.0, 80.0, 120.0),
    (Color(0xFFFFF1F2), Color(0xFFFDF3E4), 0.60, 0.40, 80.0, 104.0, 110.0),
    (Color(0xFFF3EEFF), Color(0xFFE8F7F1), 0.65, 0.50, 90.0, 72.0, 130.0),
  ];

  @override
  Widget build(BuildContext context) {
    final skeletons = _grid(
      [
        for (final t in _tints)
          _SkeletonJobCard(
            logoTint: t.$1,
            pillTint: t.$2,
            titleFactor: t.$3,
            metaFactor: t.$4,
            pillA: t.$5,
            pillB: t.$6,
            salary: t.$7,
          ),
      ],
      _autoCols(content, 300, 18, _tints.length),
      18,
      equalHeight: false,
    );

    return _Bounded(
      top: 72,
      bottom: 72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHead(
            title: 'Lowongan terbaru',
            subtitle: 'Detail lowongan hanya untuk anggota yang sudah masuk.',
            compact: content < 640,
            action: _TextLink(
              label: 'Masuk untuk melihat semua',
              onTap: onSignIn,
            ),
          ),
          const SizedBox(height: 28),
          _LockedPreview(
            content: content,
            skeletons: skeletons,
            title: jobsCount > 0
                ? '$jobsCount lowongan aktif menunggu kamu'
                : 'Lowongan resmi menunggu kamu',
            subtitle: 'Daftar lowongan hanya bisa dilihat oleh anggota.',
            onSignIn: onSignIn,
          ),
        ],
      ),
    );
  }
}

/// Pratinjau terkunci: kartu tiruan yang diburamkan dengan kartu ajakan
/// masuk di tengahnya. Isi asli (lowongan, kabar) tidak pernah dikirim ke
/// pengunjung yang belum login.
class _LockedPreview extends StatelessWidget {
  const _LockedPreview({
    required this.content,
    required this.skeletons,
    required this.title,
    required this.subtitle,
    required this.onSignIn,
  });

  final double content;
  final Widget skeletons;
  final String title;
  final String subtitle;
  final VoidCallback onSignIn;

  /// Isi kartu ajakan masuk: sebaris di layar lebar, bertumpuk di layar sempit.
  Widget _body() {
    const lock = _IconBox(
      icon: _Glyph.lock,
      bg: _pink,
      fg: _brand,
      size: 52,
      iconSize: 26,
      circle: true,
    );
    final message = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _t(18, w: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(subtitle, style: _t(14.5, c: _slate, h: 1.5)),
      ],
    );
    final button = FilledButton(
      onPressed: onSignIn,
      style: _filledStyle(height: 46, fontSize: 15, hPad: 20),
      child: const Text('Masuk sebagai anggota'),
    );
    if (content >= 680) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          lock,
          const SizedBox(width: 20),
          Flexible(child: message),
          const SizedBox(width: 20),
          button,
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        lock,
        const SizedBox(height: 16),
        message,
        const SizedBox(height: 16),
        button,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      // Kedua anak tidak diposisikan: kartu ajakan di tengah area blur,
      // dan area ikut memanjang bila kartunya lebih tinggi.
      child: Stack(
        alignment: Alignment.center,
        children: [
          ExcludeSemantics(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Opacity(opacity: 0.75, child: skeletons),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _line),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F0F172A),
                      blurRadius: 40,
                      offset: Offset(0, 16),
                    ),
                  ],
                ),
                child: _body(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonJobCard extends StatelessWidget {
  const _SkeletonJobCard({
    required this.logoTint,
    required this.pillTint,
    required this.titleFactor,
    required this.metaFactor,
    required this.pillA,
    required this.pillB,
    required this.salary,
  });

  final Color logoTint;
  final Color pillTint;
  final double titleFactor;
  final double metaFactor;
  final double pillA;
  final double pillB;
  final double salary;

  Widget _bar(double height, Color color, {double? width, double r = 6}) =>
      Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(r),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _bar(48, logoTint, width: 48, r: 12),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: titleFactor,
                      child: _bar(14, const Color(0xFFCBD5E1)),
                    ),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: metaFactor,
                      child: _bar(11, _line),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _bar(28, const Color(0xFFF1F5F9), width: pillA, r: 999),
              const SizedBox(width: 8),
              _bar(28, pillTint, width: pillB, r: 999),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _bar(14, const Color(0xFFCBD5E1), width: salary),
              _bar(40, _brand, width: 88, r: 10),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kabar Pasukan
// ---------------------------------------------------------------------------

class _LatestPosts extends StatelessWidget {
  const _LatestPosts({
    required this.content,
    required this.postsCount,
    required this.onSignIn,
    super.key,
  });

  final double content;
  final int postsCount;
  final VoidCallback onSignIn;

  static const _tints = [
    (Color(0xFFFFF1F2), 0.55, [1.0, 0.92, 0.6]),
    (Color(0xFFF3EEFF), 0.45, [1.0, 0.8]),
    (Color(0xFFE1F0F5), 0.6, [0.95, 1.0, 0.7]),
  ];

  @override
  Widget build(BuildContext context) {
    final skeletons = _grid(
      [
        for (final t in _tints)
          _SkeletonPostCard(avatarTint: t.$1, nameFactor: t.$2, lines: t.$3),
      ],
      _autoCols(content, 300, 18, _tints.length),
      18,
      equalHeight: false,
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: _line),
          bottom: BorderSide(color: _line),
        ),
      ),
      child: _Bounded(
        top: 72,
        bottom: 72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHead(
              title: 'Kabar Pasukan',
              subtitle: 'Pembaruan terbaru dari anggota dan admin PAMAS.',
              compact: content < 640,
              action: _TextLink(
                key: const Key('landing-feed'),
                label: 'Masuk untuk membaca',
                onTap: onSignIn,
              ),
            ),
            const SizedBox(height: 28),
            _LockedPreview(
              content: content,
              skeletons: skeletons,
              title: postsCount > 0
                  ? '$postsCount kabar dari sesama anggota'
                  : 'Kabar Pasukan khusus anggota',
              subtitle: 'Kabar dan diskusi hanya bisa dibaca setelah masuk.',
              onSignIn: onSignIn,
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonPostCard extends StatelessWidget {
  const _SkeletonPostCard({
    required this.avatarTint,
    required this.nameFactor,
    required this.lines,
  });

  final Color avatarTint;
  final double nameFactor;
  final List<double> lines;

  Widget _bar(double height, Color color, {double r = 6}) => Container(
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(r),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: avatarTint,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: nameFactor,
                      child: _bar(14, const Color(0xFFCBD5E1)),
                    ),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: nameFactor * 0.8,
                      child: _bar(11, _line),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final w in lines) ...[
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: w,
              child: _bar(12, const Color(0xFFF1F5F9)),
            ),
            const SizedBox(height: 9),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cara bergabung + Tentang PAMAS
// ---------------------------------------------------------------------------

class _JoinAndAbout extends StatelessWidget {
  const _JoinAndAbout({
    required this.content,
    required this.joinKey,
    required this.aboutKey,
    required this.onSignIn,
    required this.onOpenAbout,
  });

  final double content;
  final Key joinKey;
  final Key aboutKey;
  final VoidCallback onSignIn;
  final VoidCallback onOpenAbout;

  @override
  Widget build(BuildContext context) {
    final compact = content < 640;
    final join = _Join(key: joinKey, compact: compact, onSignIn: onSignIn);
    final about = _AboutCard(key: aboutKey, onOpenAbout: onOpenAbout);
    // flex: 1 1 520px + flex: 1 1 420px, gap 40px, align-items: stretch.
    final sideBySide = content >= 520 + 420 + 40;
    if (sideBySide) {
      final extra = (content - 40 - 940) / 2;
      return _Bounded(
        top: 72,
        bottom: 72,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 520 + extra, child: join),
              const SizedBox(width: 40),
              SizedBox(width: 420 + extra, child: about),
            ],
          ),
        ),
      );
    }
    return _Bounded(
      top: 72,
      bottom: 72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [join, const SizedBox(height: 40), about],
      ),
    );
  }
}

class _Join extends StatelessWidget {
  const _Join({required this.compact, required this.onSignIn, super.key});

  final bool compact;
  final VoidCallback onSignIn;

  static const _steps = [
    ('Daftar akun', 'Isi data diri sebagai alumni atau mahasiswa PAMAS.'),
    (
      'Verifikasi oleh staf',
      'Staf PAMAS memeriksa data supaya portal tetap khusus anggota.',
    ),
    (
      'Mulai melamar dan berbagi',
      'Lihat lowongan, ikut pelatihan, dan tulis kabar untuk sesama anggota.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cara bergabung',
          style: _t(compact ? 26 : 32, w: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          'Pendaftaran dibuka untuk alumni dan mahasiswa PAMAS, lalu '
          'diverifikasi staf sebelum akun aktif.',
          style: _t(16, c: _slate, h: 1.6),
        ),
        const SizedBox(height: 24),
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: _brand,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: _t(18, w: FontWeight.w900, c: Colors.white),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_steps[i].$1, style: _t(17, w: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(_steps[i].$2, style: _t(15, c: _slate, h: 1.55)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('landing-sign-in'),
          onPressed: onSignIn,
          style: _filledStyle(height: 50),
          child: const Text('Daftar sebagai anggota'),
        ),
      ],
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({required this.onOpenAbout, super.key});

  final VoidCallback onOpenAbout;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _PamasMark(size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tentang PAMAS', style: _t(26, w: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text(
                      'Persatuan Alumni dan Mahasiswa Aspirasi',
                      style: _t(14, c: _slate),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'PAMAS adalah wadah bagi alumni dan mahasiswa binaan untuk saling '
            'membantu: mencari kerja, berbagi info lowongan, mengikuti '
            'pelatihan, dan mengembangkan usaha.',
            style: _t(15.5, c: _slate700, h: 1.65),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _pink,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Makna logo',
                  style: _t(15, w: FontWeight.w700, c: _brandDark),
                ),
                const SizedBox(height: 6),
                Text(
                  'Empat kelopak motif kawung dari arah berbeda bertemu di satu '
                  'titik pusat: anggota yang beragam, bertemu dan saling '
                  'menyambungkan.',
                  style: _t(14.5, c: _footerBg, h: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _TextLink(
            label: 'Baca selengkapnya',
            onTap: onOpenAbout,
            vertical: 6,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Semangat pembauran
// ---------------------------------------------------------------------------

class _Inspiration extends StatelessWidget {
  const _Inspiration({required this.content});

  final double content;

  static const _values = [
    ('Kebinekaan', 'Berbeda latar belakang, satu tujuan.'),
    ('Gotong royong', 'Yang sudah bekerja membantu yang sedang mencari.'),
    ('Saling menyambungkan', 'Info peluang dibagikan, tidak disimpan sendiri.'),
    ('Tumbuh bersama', 'Belajar lewat pelatihan, berkembang lewat usaha.'),
  ];

  @override
  Widget build(BuildContext context) {
    final compact = content < 640;
    // Foto di samping teks bila cukup lebar; di layar kecil foto di atas.
    final wide = content >= 860;
    final heading = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Semangat pembauran',
            style: _t(14, w: FontWeight.w800, c: const Color(0xFFFFC9D0)),
          ),
          const SizedBox(height: 14),
          Text(
            'Terinspirasi dari dr. Sofyan Tan, yang pada 1987 '
            'mendirikan Sekolah Sultan Iskandar Muda di Medan '
            'dengan asas pembauran: anak dari berbagai suku '
            'dan agama belajar bersama.',
            style: _t(
              compact ? 24 : 34,
              w: FontWeight.w800,
              c: Colors.white,
              h: 1.3,
            ),
          ),
        ],
      ),
    );
    return ClipRect(
      child: ColoredBox(
        color: _brand,
        child: Stack(
          children: [
            const Positioned(
              right: -120,
              bottom: -160,
              width: 560,
              height: 560,
              child: Opacity(
                opacity: 0.08,
                child: _PamasMark(size: 560, white: true),
              ),
            ),
            _Bounded(
              top: 80,
              bottom: 80,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: heading,
                          ),
                        ),
                        const SizedBox(width: 56),
                        const _SofyanPortrait(width: 330),
                      ],
                    )
                  else ...[
                    Center(
                      child: _SofyanPortrait(width: math.min(content, 300)),
                    ),
                    const SizedBox(height: 36),
                    Align(alignment: Alignment.centerLeft, child: heading),
                  ],
                  const SizedBox(height: 40),
                  _grid(
                    [
                      for (final v in _values)
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: const Color(0x1AFFFFFF),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0x38FFFFFF)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v.$1,
                                style: _t(
                                  18,
                                  w: FontWeight.w700,
                                  c: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                v.$2,
                                style: _t(15, c: _footerText, h: 1.55),
                              ),
                            ],
                          ),
                        ),
                    ],
                    _autoCols(content, 220, 16, _values.length),
                    16,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Potret dr. Sofyan Tan berbingkai lengkung dengan latar merah muda lembut
/// (agar kemeja merahnya tidak menyatu dengan latar marun) + label nama.
class _SofyanPortrait extends StatelessWidget {
  const _SofyanPortrait({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * 1.12;
    final radius = BorderRadius.vertical(
      top: Radius.circular(width / 2),
      bottom: const Radius.circular(24),
    );
    return Semantics(
      image: true,
      label: 'Foto dr. Sofyan Tan',
      child: SizedBox(
        width: width,
        height: height + 26,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 26,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40280008),
                      blurRadius: 40,
                      offset: Offset(0, 22),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: const Color(0x59FFFFFF), width: 2),
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, -0.35),
                        radius: 0.95,
                        colors: [
                          Color(0xFFFFFBFB),
                          Color(0xFFFBDDE3),
                          Color(0xFFF4B9C3),
                        ],
                        stops: [0, 0.6, 1],
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          right: -width * 0.18,
                          top: width * 0.08,
                          width: width * 0.62,
                          height: width * 0.62,
                          child: Opacity(
                            opacity: 0.12,
                            child: _PamasMark(size: width * 0.62),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Image.asset(
                            'assets/landing/sofyan_tan.webp',
                            width: width * 0.98,
                            fit: BoxFit.fitWidth,
                            alignment: Alignment.bottomCenter,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33280008),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'dr. Sofyan Tan',
                        style: _t(16, w: FontWeight.w800, c: _brandDark),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pendiri Perguruan Sultan Iskandar Muda',
                        textAlign: TextAlign.center,
                        style: _t(11.5, w: FontWeight.w600, c: _slate),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------

class _Footer extends StatelessWidget {
  const _Footer({required this.content, required this.links});

  final double content;
  final List<(String, VoidCallback)> links;

  @override
  Widget build(BuildContext context) {
    final brand = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _PamasMark(size: 40, white: true),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'PAMAS Connect',
                style: _t(22, w: FontWeight.w900, c: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Portal karier dan komunitas Persatuan Alumni dan Mahasiswa '
          'Aspirasi.',
          style: _t(14.5, c: _footerText, h: 1.6),
        ),
      ],
    );

    final menu = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Menu',
          style: _t(15, w: FontWeight.w700, c: Colors.white),
        ),
        for (final (label, onTap) in links) ...[
          const SizedBox(height: 10),
          InkWell(
            onTap: onTap,
            child: Text(label, style: _t(14.5, c: _footerText)),
          ),
        ],
      ],
    );

    final contact = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kontak',
          style: _t(15, w: FontWeight.w700, c: Colors.white),
        ),
        const SizedBox(height: 10),
        Text('Email: [EMAIL PAMAS]', style: _t(14.5, c: _footerText)),
        const SizedBox(height: 10),
        Text('Instagram: [AKUN INSTAGRAM]', style: _t(14.5, c: _footerText)),
        const SizedBox(height: 10),
        Text(
          'Sekretariat: [ALAMAT SEKRETARIAT], Medan',
          style: _t(14.5, c: _footerText),
        ),
      ],
    );

    // flex: 1 1 300px / 160px / 220px, gap 56px.
    final Widget columns;
    if (content >= 300 + 160 + 220 + 56 * 2) {
      final extra = (content - 112 - 680) / 3;
      columns = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 300 + extra, child: brand),
          const SizedBox(width: 56),
          SizedBox(width: 160 + extra, child: menu),
          const SizedBox(width: 56),
          SizedBox(width: 220 + extra, child: contact),
        ],
      );
    } else {
      columns = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          brand,
          const SizedBox(height: 32),
          menu,
          const SizedBox(height: 32),
          contact,
        ],
      );
    }

    final copyright = Text(
      '© ${DateTime.now().year} PAMAS · Career Connect',
      style: _t(13.5, c: _footerText),
    );
    final legal = Text(
      'Syarat & Ketentuan · Kebijakan Privasi',
      style: _t(13.5, c: _footerText),
    );

    return ColoredBox(
      color: _footerBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Bounded(top: 48, bottom: 32, child: columns),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kMaxWidth),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                  child: content >= 560
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [copyright, legal],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            copyright,
                            const SizedBox(height: 8),
                            legal,
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
