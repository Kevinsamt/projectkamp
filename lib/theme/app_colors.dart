import 'package:flutter/material.dart';

/// Palet PAMAS: satu warna merah merek + abu-abu netral.
///
/// Ganti kode merah merek cukup di [brand]; seluruh layar memakai token ini.
abstract final class AppColors {
  static const background = Color(0xFFF4F6F9);
  static const surface = Colors.white;
  static const surfaceMuted = Color(0xFFF1F4F8);
  static const border = Color(0xFFE3E8EF);
  static const divider = Color(0xFFECEFF4);

  /// Merah merek: header, tombol, ikon aktif, tautan.
  static const brand = Color(0xFFC62828);
  static const brandDark = Color(0xFF881313);

  /// Alias [brand] untuk ikon/tautan/sorotan.
  static const accent = brand;

  /// Latar merah sangat muda (avatar, chip terpilih, pesan info).
  static const brandSoft = Color(0xFFFEF2F2);
  static const brandBorder = Color(0xFFFECACA);
  static const bannerDark = brand;
  static const bannerLight = brandSoft;

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF475569);
  static const textMuted = Color(0xFF5E6B7E);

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
            color: Color(0x0D0F172A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Color(0x050F172A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ]
      : null,
);

BoxDecoration portalHeroDecoration({double radius = AppRadius.card}) =>
    BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.brand, AppColors.brandDark],
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [
        BoxShadow(
          color: Color(0x28C62828),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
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
