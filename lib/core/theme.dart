import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warna dan gaya INVENTRA (Biru laut), sama dengan mockup di canvas.
class AppColors {
  static const navy = Color(0xFF1E3A8A);
  static const blue = Color(0xFF2563EB);
  static const sky = Color(0xFF0EA5E9);
  static const bg = Color(0xFFF4F7FC);
  static const text = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);

  static const aman = Color(0xFF15803D);
  static const amanBg = Color(0xFFDCFCE7);
  static const menipis = Color(0xFFB45309);
  static const menipisBg = Color(0xFFFEF3C7);
  static const habis = Color(0xFFB91C1C);
  static const habisBg = Color(0xFFFEE2E2);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, blue, sky],
    stops: [0, 0.55, 1],
  );
}

ThemeData buildTheme() {
  // Font dipasang lewat fontFamily (bukan GoogleFonts...TextTheme) agar tidak bentrok
  // dengan versi TextTheme dari paket lain.
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.navy, primary: AppColors.navy),
    scaffoldBackgroundColor: AppColors.bg,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
    ),
  );
}

/// Bayangan lembut untuk kartu putih.
const cardShadow = [
  BoxShadow(color: Color(0x0F0F172A), blurRadius: 16, offset: Offset(0, 4)),
];
