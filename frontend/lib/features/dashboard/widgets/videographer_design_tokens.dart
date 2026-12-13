import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../../../widgets/creator_sidebar_menus.dart';

/// Cinema Production Suite Design System for Kreavana's Videographer workspace.
/// 1-Tone Cinema Crimson / REC Red (#BE123C / #E11D48) + Neutral Studio Graphite.
class VideographerDesignTokens {
  VideographerDesignTokens._();

  // Brand & Surface Palette (1-Tone Cinema Crimson + Neutral Studio Slate)
  static const Color primaryAccent = Color(0xFFBE123C); // Cinema Crimson
  static const Color primaryDeep = Color(0xFF881337); // Deep Wine Crimson
  static const Color primaryBright = Color(0xFFE11D48); // REC Indicator Red
  static const Color primarySoft = Color(0xFFFFE4E6); // Soft Rose Tint
  static const Color studioCharcoal = Color(0xFF141216); // Dark Cinema Charcoal
  static const Color studioSlate = Color(0xFF231B20); // Warm Graphite Slate

  static const Color bgLight = Color(0xFFFAF8F9); // Clean Studio Paper
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color innerSurfaceLight = Color(0xFFF6F1F3); // Subtle Rose Stone
  static const Color textPrimaryLight = Color(0xFF181215);
  static const Color textMutedLight = Color(0xFF6B6368);
  static const Color borderLight = Color(0xFFECE2E6);

  static const Color bgDark = Color(0xFF110F13); // Production Suite Dark
  static const Color surfaceDark = Color(0xFF1A161C);
  static const Color innerSurfaceDark = Color(0xFF231D25);
  static const Color textPrimaryDark = Color(0xFFFAF8F9);
  static const Color textMutedDark = Color(0xFFA89EA4);
  static const Color borderDark = Color(0xFF30262E);

  static const Color statusSuccess = Color(0xFF15803D);
  static const Color statusWarning = Color(0xFFD97706);
  static const Color statusDanger = Color(0xFFDC2626);

  static Color accentFor(bool isDark) => isDark ? primaryBright : primaryAccent;
  static Color innerBg(bool isDark) =>
      isDark ? innerSurfaceDark : innerSurfaceLight;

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

  static bool isVideographer(UserModel? user) {
    if (user == null || user.isAdmin || user.isClient) return false;
    final sub = CreatorSidebarMenus.normalizeSubRole(user.subRole);
    return sub == 'videographer' ||
        sub == 'videografer' ||
        sub == 'videografi' ||
        sub == 'video';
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
