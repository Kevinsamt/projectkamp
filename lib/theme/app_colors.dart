import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet institusional PAMAS: latar netral terang (#F7F8FA), kartu putih bersih
/// dengan garis tepi tipis, dan merah PAMAS (#A10019) tanpa gradien maupun efek kaca.
abstract final class AppColors {
  // Permukaan netral bersih (kontras AA terjaga di semua teks).
  static const background = Color(0xFFF7F8FA);
  static const surface = Colors.white;
  static const surfaceMuted = Color(0xFFF1F5F9);
  static const border = Color(0xFFE2E8F0);
  static const divider = Color(0xFFE8EDF3);

  /// Merah merek PAMAS: header, tombol utama, ikon aktif, tautan.
  static const brand = Color(0xFFA10019);
  static const brandDark = Color(0xFF78000F);

  /// Alias [brand] untuk ikon/tautan/sorotan.
  static const accent = brand;

  /// Latar merah sangat muda (avatar, chip terpilih, pesan info).
  static const brandSoft = Color(0xFFFFF1F2);
  static const brandBorder = Color(0xFFFECDD3);
  static const bannerDark = brand;
  static const bannerLight = brandSoft;

  /// Aksen teal untuk kategori pelatihan & detail sekunder.
  static const teal = Color(0xFF005473);
  static const tealSoft = Color(0xFFE1F0F5);
  static const tealBorder = Color(0xFFBFE0EA);

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF475569);
  static const textMuted = Color(0xFF5A6472);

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
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ]
      : null,
);

/// Dekorasi banner solid PAMAS tanpa gradien.
BoxDecoration portalHeroDecoration({double radius = AppRadius.card}) =>
    BoxDecoration(
      color: AppColors.brand,
      borderRadius: BorderRadius.circular(radius),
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
