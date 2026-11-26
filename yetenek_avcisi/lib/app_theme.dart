import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';

/// ==========================================
/// GLASSMORPHISM + DARK MODE TEMA
/// Apple Minimalist Tarz
/// ==========================================

class AppColors {
  // Eski ekranların kullandığı adlar — değerler [ScoutiqColors] tasarım diline bağlı.
  static const Color primary = ScoutiqColors.primary;
  static const Color scaffoldBackground = ScoutiqColors.background;
  static const Color surface = ScoutiqColors.surfaceLight;
  static const Color cardBackground = ScoutiqColors.surface;
  static const Color cardBackgroundLight = ScoutiqColors.surfaceLight;

  static const Color glassWhite = Color(0x14FFFFFF);
  static const Color glassWhiteStrong = Color(0x29FFFFFF);
  static const Color glassDark = Color(0x40000000);
  static const Color glassBorder = ScoutiqColors.borderStrong;

  static const Color accentGreen = ScoutiqColors.primary;
  static const Color accentGreenDark = ScoutiqColors.primaryMuted;
  static const Color accentBlue = ScoutiqColors.sky;
  static const Color accentPurple = ScoutiqColors.secondary;
  static const Color accentOrange = ScoutiqColors.warning;
  static const Color accentRed = ScoutiqColors.error;
  static const Color accentYellow = ScoutiqColors.gold;

  static const Color textPrimary = ScoutiqColors.textPrimary;
  static const Color textSecondary = ScoutiqColors.textSecondary;
  static const Color textMuted = ScoutiqColors.textMuted;

  static const Color success = ScoutiqColors.primary;
  static const Color warning = ScoutiqColors.warning;
  static const Color error = Color(0xFFE5484D);
  static const Color info = ScoutiqColors.sky;

  /// Parlak yeşil / turuncu zeminde okunaklı metin.
  static const Color onAccentGreen = ScoutiqColors.onPrimary;
}

/// SnackBar metin kontrastı — parlak yeşilde koyu metin, koyu zeminde beyaz.
class AppSnackBars {
  static TextStyle _textStyle() => GoogleFonts.inter(
        color: ScoutiqColors.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 14,
        height: 1.35,
      );

  /// Parlak zeminler koyu tonlu karşılığına çevrilir; metin hep açık kalır.
  static Color _container(Color background) {
    if (background == AppColors.success || background == AppColors.accentGreen) {
      return ScoutiqColors.successContainer;
    }
    if (background == AppColors.warning || background == Colors.orange) {
      return ScoutiqColors.warningContainer;
    }
    if (background == AppColors.error ||
        background == ScoutiqColors.error ||
        background == Colors.red ||
        background == Colors.redAccent) {
      return ScoutiqColors.errorContainer;
    }
    return background;
  }

  static bool isLightBackground(Color bg) => false;

  static Color foregroundFor(Color background) => ScoutiqColors.textPrimary;

  static SnackBar _build(
    String message, {
    required Color background,
    required IconData icon,
    required Color iconColor,
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    return SnackBar(
      content: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: _textStyle())),
        ],
      ),
      backgroundColor: background,
      behavior: SnackBarBehavior.floating,
      duration: duration,
      action: action,
    );
  }

  static SnackBar success(
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) =>
      _build(
        message,
        background: ScoutiqColors.successContainer,
        icon: Icons.check_circle_rounded,
        iconColor: ScoutiqColors.primary,
        duration: duration,
        action: action,
      );

  static SnackBar successWithIcon(String message) => success(message);

  static SnackBar custom(
    String message, {
    required Color backgroundColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    final bg = _container(backgroundColor);
    final isError = bg == ScoutiqColors.errorContainer;
    final isWarning = bg == ScoutiqColors.warningContainer;
    return _build(
      message,
      background: bg,
      icon: isError
          ? Icons.error_outline_rounded
          : isWarning
              ? Icons.info_outline_rounded
              : Icons.check_circle_rounded,
      iconColor: isError
          ? ScoutiqColors.error
          : isWarning
              ? ScoutiqColors.warning
              : ScoutiqColors.primary,
      duration: duration,
    );
  }

  static SnackBar error(String message) => _build(
        message,
        background: ScoutiqColors.errorContainer,
        icon: Icons.error_outline_rounded,
        iconColor: ScoutiqColors.error,
      );

  static SnackBar neutral(String message) => _build(
        message,
        background: ScoutiqColors.surfaceHigh,
        icon: Icons.info_outline_rounded,
        iconColor: ScoutiqColors.textSecondary,
      );
}
