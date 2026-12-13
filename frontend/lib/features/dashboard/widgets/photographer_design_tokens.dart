import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../../../widgets/creator_sidebar_menus.dart';

/// Editorial Visual-Studio Design System for Kreavana's Photographer workspace.
/// 1-Tone Golden Hour Bronze (#B45309) + Warm Studio Neutral Stone.
class PhotographerDesignTokens {
  PhotographerDesignTokens._();

  // Brand & Surface Palette (1-Tone Golden Hour Bronze + Warm Studio Stone)
  static const Color primaryAccent = Color(0xFFB45309); // Golden Hour Bronze
  static const Color primaryDeep = Color(0xFF92400E); // Deep Umber Bronze
  static const Color primarySoft = Color(0xFFFEF3C7); // Warm Cream Tint
  static const Color studioCharcoal = Color(0xFF1C1917); // Warm Stone Charcoal
  static const Color studioSlate = Color(0xFF292524); // Warm Espresso Slate
  static const Color warmAmber = Color(0xFFD97706); // Highlight Amber

  static const Color bgLight = Color(0xFFFAF8F5); // Warm Studio Paper
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color innerSurfaceLight = Color(0xFFF6F2EC); // Soft Sand Surface
  static const Color textPrimaryLight = Color(0xFF1C1917);
  static const Color textMutedLight = Color(0xFF78716C);
  static const Color borderLight = Color(0xFFEAE3D9); // Warm Sand Border

  static const Color bgDark = Color(0xFF141210); // Darkroom Charcoal
  static const Color surfaceDark = Color(0xFF1C1917); // Warm Dark Stone
  static const Color innerSurfaceDark = Color(0xFF24201D);
  static const Color textPrimaryDark = Color(0xFFFAF8F5);
  static const Color textMutedDark = Color(0xFFA8A29E);
  static const Color borderDark = Color(0xFF2E2925);

  static const Color statusSuccess = Color(0xFF15803D);
  static const Color statusWarning = Color(0xFFB45309);
  static const Color statusDanger = Color(0xFFDC2626);

  static Color accentFor(bool isDark) => isDark ? warmAmber : primaryAccent;
  static Color innerBg(bool isDark) => isDark ? innerSurfaceDark : innerSurfaceLight;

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
