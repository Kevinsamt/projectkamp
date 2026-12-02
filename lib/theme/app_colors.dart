import 'package:flutter/material.dart';

/// Color tokens and typography helpers matching the Pasukan Alumni Career Connect UI.
abstract final class AppColors {
  static const background = Color(0xFFF8FAFC);
  static const surface = Colors.white;
  static const border = Color(0xFFE6ECF2);
  static const divider = Color(0xFFEEF2F6);

  static const navy = Color(0xFF0D253F);
  static const navyLight = Color(0xFF143659);
  static const teal = Color(0xFF0F766E);
  static const tealLight = Color(0xFF0D9488);
  static const mint = Color(0xFF6EE7C0);
  static const mintBright = Color(0xFF2DD4BF);
  static const sageSoft = Color(0xFFE6EFEA);
  static const bannerTeal = Color(0xFF104943);
  static const bannerSage = Color(0xFFE4EFE6);

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);
  static const textMuted = Color(0xFF94A3B8);

  static const tagBg = Color(0xFFF1F5F9);
  static const tagText = Color(0xFF475569);

  static const blue = Color(0xFF2563EB);
  static const blueSoft = Color(0xFFEFF6FF);
  static const emerald = Color(0xFF059669);
  static const emeraldSoft = Color(0xFFECFDF5);
  static const purple = Color(0xFF8B5CF6);
  static const amber = Color(0xFFD97706);
  static const amberSoft = Color(0xFFFFFBEB);
}

TextStyle headingStyle(double size, {Color color = AppColors.navy}) =>
    TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      letterSpacing: -0.5,
      height: 1.18,
    );

TextStyle bodyMutedStyle({double size = 13, Color color = AppColors.textSecondary}) =>
    TextStyle(
      fontSize: size,
      color: color,
      height: 1.45,
    );
