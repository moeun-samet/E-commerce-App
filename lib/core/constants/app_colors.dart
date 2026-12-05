import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF1F435A);
  static const Color primaryLight = Color(0xFF39777A);
  static const Color primaryDark = Color(0xFF12354A);

  static const Color accent = Color(0xFFC8A459);
  static const Color success = Color(0xFF34805F);
  static const Color warning = Color(0xFFC68C28);
  static const Color danger = Color(0xFFB64C41);
  static const Color info = Color(0xFF407AA1);

  static const Color background = Color(0xFFF7F3EA);
  static const Color surface = Colors.white;
  static const Color cardBg = Colors.white;

  static const Color textPrimary = Color(0xFF1E2C2D);
  static const Color textSecondary = Color(0xFF657373);
  static const Color textMuted = Color(0xFF8F9A95);

  static const Color border = Color(0xFFE4DDCF);
  static const Color borderLight = Color(0xFFF0EBE1);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF1F435A), Color(0xFF39777A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient emeraldGradient = LinearGradient(
    colors: [Color(0xFF34805F), Color(0xFF63A476)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color primaryOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF38BDF8) : primary;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? Colors.white : textPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFD1D5DB) : textSecondary;

  static Color textMutedOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF9CA3AF) : textMuted;
}
