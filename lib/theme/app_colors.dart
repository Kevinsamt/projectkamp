import 'package:flutter/material.dart';

/// Palet PAMAS: satu warna merah merek + abu-abu netral.
///
/// Ganti kode merah merek cukup di [brand]; seluruh layar memakai token ini.
abstract final class AppColors {
  static const background = Color(0xFFF4F4F5);
  static const surface = Colors.white;
  static const border = Color(0xFFE4E4E7);
  static const divider = Color(0xFFEEEEF0);

  /// Merah merek: header, tombol, ikon aktif, tautan.
  static const brand = Color(0xFFC62828);

  /// Alias [brand] untuk ikon/tautan/sorotan.
  static const accent = brand;

  /// Latar merah sangat muda (avatar, chip terpilih, pesan info).
  static const brandSoft = Color(0xFFFDECEC);
  static const brandBorder = Color(0xFFF5C9C9);
  static const bannerDark = brand;
  static const bannerLight = brandSoft;

  static const textPrimary = Color(0xFF18181B);
  static const textSecondary = Color(0xFF52525B);
  // #6B6B73: kontras 5,28:1 di putih dan 4,81:1 di abu latar (WCAG AA).
  static const textMuted = Color(0xFF6B6B73);

  static const tagBg = Color(0xFFF4F4F5);
  static const tagText = Color(0xFF3F3F46);

  // Warna status (sengaja bukan merah agar tidak tertukar dengan merek).
  static const blue = Color(0xFF2563EB);
  static const blueSoft = Color(0xFFEFF6FF);
  static const emerald = Color(0xFF059669);
  static const emeraldSoft = Color(0xFFECFDF5);
  static const purple = Color(0xFF8B5CF6);
  static const amber = Color(0xFFD97706);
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

TextStyle headingStyle(double size, {Color color = AppColors.textPrimary}) =>
    TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      letterSpacing: -0.5,
      height: 1.18,
    );

TextStyle bodyMutedStyle({
  double size = 13,
  Color color = AppColors.textSecondary,
}) => TextStyle(fontSize: size, color: color, height: 1.45);
