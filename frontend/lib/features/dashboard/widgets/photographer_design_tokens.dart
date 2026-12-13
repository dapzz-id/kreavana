import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../../../widgets/creator_sidebar_menus.dart';

/// Editorial Visual-Studio Design System for Kreavana's Photographer workspace.
class PhotographerDesignTokens {
  PhotographerDesignTokens._();

  // Brand & Surface Palette (Clean Editorial Studio)
  static const Color primaryAccent = Color(0xFF2563EB); // Crisp Lens Cobalt
  static const Color studioCharcoal = Color(0xFF0F172A);
  static const Color studioSlate = Color(0xFF1E293B);
  static const Color warmAmber = Color(0xFFD97706);

  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textMutedLight = Color(0xFF64748B);
  static const Color borderLight = Color(0xFFE2E8F0);

  static const Color bgDark = Color(0xFF0B1120);
  static const Color surfaceDark = Color(0xFF151E32);
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textMutedDark = Color(0xFF94A3B8);
  static const Color borderDark = Color(0xFF26334D);

  static const Color statusSuccess = Color(0xFF059669);
  static const Color statusWarning = Color(0xFFD97706);
  static const Color statusDanger = Color(0xFFDC2626);

  static const double radiusCard = 14.0;
  static const double radiusControl = 10.0;
  static const double radiusPill = 20.0;

  static const String primaryFontFamily = 'Plus Jakarta Sans';
  static const List<String> fontFallback = [
    'Plus Jakarta Sans',
    'Inter',
    'Roboto',
    'sans-serif',
  ];

  static bool isPhotographer(UserModel? user) {
    if (user == null || user.isAdmin || user.isClient) return false;
    final sub = CreatorSidebarMenus.normalizeSubRole(user.subRole);
    return sub == 'photographer' ||
        sub == 'fotografer' ||
        sub == 'fotografi' ||
        sub == 'foto';
  }

  static Color pageBg(bool isDark) => isDark ? bgDark : bgLight;
  static Color cardBg(bool isDark) => isDark ? surfaceDark : surfaceLight;
  static Color cardBorder(bool isDark) => isDark ? borderDark : borderLight;
  static Color headingColor(bool isDark) =>
      isDark ? textPrimaryDark : textPrimaryLight;
  static Color mutedColor(bool isDark) =>
      isDark ? textMutedDark : textMutedLight;

  static BoxDecoration cardDecoration(bool isDark, {bool highlighted = false}) {
    return BoxDecoration(
      color: cardBg(isDark),
      borderRadius: BorderRadius.circular(radiusCard),
      border: Border.all(
        color: highlighted
            ? primaryAccent.withValues(alpha: isDark ? 0.55 : 0.35)
            : cardBorder(isDark),
        width: 1,
      ),
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: studioCharcoal.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
    );
  }

  static TextStyle headingStyle(
    bool isDark, {
    double size = 16,
    FontWeight weight = FontWeight.w700,
  }) {
    return TextStyle(
      fontFamily: primaryFontFamily,
      fontFamilyFallback: fontFallback,
      fontSize: size,
      fontWeight: weight,
      color: headingColor(isDark),
      letterSpacing: -0.2,
    );
  }

  static TextStyle bodyStyle(
    bool isDark, {
    double size = 13,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: primaryFontFamily,
      fontFamilyFallback: fontFallback,
      fontSize: size,
      fontWeight: weight,
      color: color ?? mutedColor(isDark),
      height: height,
    );
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(2)} GB';
    }
    return '${(bytes / mb).toStringAsFixed(1)} MB';
  }
}
