import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet PAMAS "Crimson Glass": merah merek hangat + aksen teal + permukaan
/// krem lembut, dengan lapisan kaca (glassmorphism) untuk navigasi & hero.
///
/// Ganti kode merah merek cukup di [brand]; seluruh layar memakai token ini.
abstract final class AppColors {
  // Permukaan hangat (Surface #FFF8F7 pada spesifikasi Crimson Glass).
  static const background = Color(0xFFFBF5F5);
  static const surface = Colors.white;
  static const surfaceMuted = Color(0xFFF6EDED);
  static const border = Color(0xFFEBDFDF);
  static const divider = Color(0xFFF2E8E8);

  /// Merah merek Crimson: header, tombol, ikon aktif, tautan.
  static const brand = Color(0xFFA10019);
  static const brandDark = Color(0xFF78000F);

  /// Alias [brand] untuk ikon/tautan/sorotan.
  static const accent = brand;

  /// Latar merah sangat muda (avatar, chip terpilih, pesan info).
  static const brandSoft = Color(0xFFFFF0EF);
  static const brandBorder = Color(0xFFF6D3CF);
  static const bannerDark = brand;
  static const bannerLight = brandSoft;

  /// Aksen teal (Tertiary #005473) untuk detail sekunder & kedalaman.
  static const teal = Color(0xFF005473);
  static const tealSoft = Color(0xFFE1F0F5);
  static const tealBorder = Color(0xFFBFE0EA);

  static const textPrimary = Color(0xFF1F1113);
  static const textSecondary = Color(0xFF6A5759);
  static const textMuted = Color(0xFF917E80);

  static const tagBg = Color(0xFFF4ECEC);
  static const tagText = Color(0xFF4A3A3C);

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

  // --- Lapisan kaca (glassmorphism) ---
  /// Isian tembus pandang untuk panel kaca di atas konten yang menggulir.
  static const glassFill = Color(0xCCFFFFFF);
  /// Sorot tepi atas panel kaca (highlight putih tipis).
  static const glassBorder = Color(0x80FFFFFF);
  /// Bayangan lembut kemerahan untuk panel terangkat.
  static const glassShadow = Color(0x1A5A0C16);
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
            color: Color(0x14000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
          BoxShadow(
            color: Color(0x0A5A0C16),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ]
      : null,
);

/// Dekorasi panel kaca ringan (lapisan tembus pandang + sorot tepi + bayangan),
/// tanpa blur agar hemat render di web.
BoxDecoration portalGlassDecoration({
  double radius = AppRadius.card,
  Color tint = AppColors.glassFill,
  bool elevated = true,
}) => BoxDecoration(
  color: tint,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: AppColors.glassBorder),
  boxShadow: elevated
      ? const [
          BoxShadow(
            color: AppColors.glassShadow,
            blurRadius: 28,
            offset: Offset(0, 14),
          ),
        ]
      : null,
);

BoxDecoration portalHeroDecoration({double radius = AppRadius.card}) =>
    BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFB4042A), AppColors.brand, AppColors.brandDark],
        stops: [0.0, 0.45, 1.0],
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33A10019),
          blurRadius: 26,
          offset: Offset(0, 12),
        ),
      ],
    );

/// Lapisan sheen diagonal untuk ditumpuk di atas hero merah agar tak "polos".
const Gradient kHeroSheen = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0x26FFFFFF), Color(0x00FFFFFF), Color(0x14000000)],
  stops: [0.0, 0.5, 1.0],
);

TextStyle headingStyle(double size, {Color color = AppColors.textPrimary}) =>
    GoogleFonts.mulish(
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      letterSpacing: size >= 24 ? -0.6 : -0.3,
      height: 1.2,
    );

TextStyle bodyMutedStyle({
  double size = 13,
  Color color = AppColors.textSecondary,
}) => TextStyle(fontSize: size, color: color, height: 1.5);
