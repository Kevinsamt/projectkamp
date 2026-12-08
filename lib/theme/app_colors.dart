import 'package:material_ui/material_ui.dart';

/// Palet PAMAS: satu warna merah merek + abu-abu netral.
///
/// Ganti kode merah merek cukup di [brand]; seluruh layar memakai token ini.
abstract final class AppColors {
  static const background = Color(0xFFF7F8FA);
  static const surface = Colors.white;
  static const surfaceMuted = Color(0xFFF1F3F6);
  static const border = Color(0xFFE2E6EC);
  static const divider = Color(0xFFECEFF3);

  /// Merah merek: header, tombol, ikon aktif, tautan.
  static const brand = Color(0xFFC62828);
  static const brandDark = Color(0xFF991B1B);

  /// Alias [brand] untuk ikon/tautan/sorotan.
  static const accent = brand;

  /// Latar merah sangat muda (avatar, chip terpilih, pesan info).
  static const brandSoft = Color(0xFFFEF2F2);
  static const brandBorder = Color(0xFFFECACA);
  static const bannerDark = brand;
  static const bannerLight = brandSoft;

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF475569);
  static const textMuted = Color(0xFF64748B);

  static const tagBg = Color(0xFFF1F5F9);
  static const tagText = Color(0xFF334155);

  // Warna status (sengaja bukan merah agar tidak tertukar dengan merek).
  static const blue = Color(0xFF1D4ED8);
  static const blueSoft = Color(0xFFEFF6FF);
  static const emerald = Color(0xFF047857);
  static const emeraldSoft = Color(0xFFECFDF5);
  static const purple = Color(0xFF7C3AED);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFFFBEB);
  static const danger = Color(0xFFDC2626);
  static const dangerSoft = Color(0xFFFEF2F2);
  static const teal = Color(0xFF0F766E);

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
}

class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.border,
    required this.divider,
    required this.accent,
    required this.primaryAction,
    required this.sageSoft,
    required this.sageBorder,
    required this.blueSoft,
    required this.emeraldSoft,
    required this.amberSoft,
    required this.tagBg,
    required this.tagText,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
  });

  static const light = AppPalette(
    background: AppColors.background,
    surface: AppColors.surface,
    border: AppColors.border,
    divider: AppColors.divider,
    accent: AppColors.accent,
    primaryAction: AppColors.brand,
    sageSoft: AppColors.brandSoft,
    sageBorder: AppColors.brandBorder,
    blueSoft: AppColors.blueSoft,
    emeraldSoft: AppColors.emeraldSoft,
    amberSoft: AppColors.amberSoft,
    tagBg: AppColors.tagBg,
    tagText: AppColors.tagText,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
  );

  static const dark = AppPalette(
    background: Color(0xFF111318),
    surface: Color(0xFF1C1F26),
    border: Color(0xFF343842),
    divider: Color(0xFF2A2E37),
    accent: Color(0xFFFF7777),
    primaryAction: Color(0xFFC62828),
    sageSoft: Color(0xFF3A2529),
    sageBorder: Color(0xFF63383D),
    blueSoft: Color(0xFF1D2D45),
    emeraldSoft: Color(0xFF17362E),
    amberSoft: Color(0xFF3A3020),
    tagBg: Color(0xFF2B2F38),
    tagText: Color(0xFFE4E4E7),
    textPrimary: Color(0xFFF4F4F5),
    textSecondary: Color(0xFFB4B7C0),
    textMuted: Color(0xFF858A96),
  );

  final Color background;
  final Color surface;
  final Color border;
  final Color divider;
  final Color accent;
  final Color primaryAction;
  final Color sageSoft;
  final Color sageBorder;
  final Color blueSoft;
  final Color emeraldSoft;
  final Color amberSoft;
  final Color tagBg;
  final Color tagText;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  TextStyle headingStyle(double size) => TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: textPrimary,
    letterSpacing: -0.5,
    height: 1.18,
  );

  TextStyle bodyMutedStyle({double size = 13, Color? color}) =>
      TextStyle(fontSize: size, color: color ?? textSecondary, height: 1.45);
}

/// Skala sudut membulat, satu untuk seluruh aplikasi:
/// kontrol (tombol, input, chip, label kecil) 8, kartu dan panel 12,
/// lembar bawah (bottom sheet) 16.
abstract final class AppRadius {
  static const control = 8.0;
  static const card = 12.0;
  static const sheet = 16.0;
}

/// Breakpoint responsif desktop vs mobile/tablet ringkas.
const double kDesktopBreakpoint = 900;

BoxDecoration portalCardDecoration({
  Color color = AppColors.surface,
  Color borderColor = AppColors.border,
  double radius = AppRadius.card,
  bool elevated = false,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: borderColor),
  boxShadow: elevated
      ? const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
          BoxShadow(
            color: Color(0x050F172A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ]
      : null,
);

TextStyle headingStyle(double size, {Color color = AppColors.textPrimary}) =>
    TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
      letterSpacing: size >= 24 ? -0.55 : -0.3,
      height: 1.22,
    );

TextStyle bodyMutedStyle({
  double size = 13,
  Color color = AppColors.textSecondary,
}) => TextStyle(fontSize: size, color: color, height: 1.5);
