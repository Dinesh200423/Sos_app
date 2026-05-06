import 'package:flutter/material.dart';

class AppColors {
  // Primary SOS Red
  static const Color sosRed = Color(0xFFE53935);
  static const Color sosRedDark = Color(0xFFB71C1C);
  static const Color sosRedLight = Color(0xFFEF9A9A);

  // Safe Green (responder accepted)
  static const Color safeGreen = Color(0xFF43A047);
  static const Color safeGreenLight = Color(0xFFA5D6A7);

  // Warning Orange
  static const Color warning = Color(0xFFFB8C00);

  // Primary Blue (UI)
  static const Color primary = Color(0xFF1565C0);
  static const Color primaryLight = Color(0xFF42A5F5);
  static const Color primaryDark = Color(0xFF0D47A1);

  // Backgrounds
  static const Color background = Color(0xFFF5F5F5);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color darkBackground = Color(0xFF121212);

  // Text
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textWhite = Color(0xFFFFFFFF);

  // Status Colors
  static const Color statusActive = Color(0xFFE53935);
  static const Color statusPending = Color(0xFFFB8C00);
  static const Color statusResolved = Color(0xFF43A047);
  static const Color statusCancelled = Color(0xFF9E9E9E);

  // Gradient for SOS button
  static const LinearGradient sosGradient = LinearGradient(
    colors: [Color(0xFFE53935), Color(0xFFB71C1C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Gradient for background
  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
