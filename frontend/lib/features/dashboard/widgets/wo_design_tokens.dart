import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../../../widgets/creator_sidebar_menus.dart';

/// Botanical Sage Teal Design System for Kreavana's Wedding Organizer Atelier workspace.
/// 1-Tone Botanical Sage Teal (#0F766E / #115E59) + Warm Champagne Ivory.
class WoDesignTokens {
  WoDesignTokens._();

  // Brand & Surface Palette (1-Tone Botanical Sage Teal + Warm Champagne Ivory)
  static const Color primaryAccent = Color(0xFF0F766E); // Botanical Sage Teal
  static const Color primaryDeep = Color(0xFF115E59); // Deep Evergreen Sage
  static const Color primaryBright = Color(0xFF14B8A6); // Luminous Sage Teal
  static const Color primarySoft = Color(0xFFCCFBF1); // Soft Mint Ivory
  static const Color atelierDark = Color(0xFF0E1B1A); // Deep Botanical Slate
  static const Color atelierSlate = Color(0xFF162A28); // Editorial Evergreen

  static const Color bgLight = Color(0xFFF7FAF9); // Warm Champagne Ivory
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color innerSurfaceLight = Color(0xFFF0F6F5); // Soft Sage Mist
  static const Color textPrimaryLight = Color(0xFF10201E);
  static const Color textMutedLight = Color(0xFF5C6F6C);
  static const Color borderLight = Color(0xFFDDEAE7);

  static const Color bgDark = Color(0xFF0D1413); // Botanical Night
  static const Color surfaceDark = Color(0xFF131E1D);
  static const Color innerSurfaceDark = Color(0xFF1A2826);
  static const Color textPrimaryDark = Color(0xFFF3FAF8);
  static const Color textMutedDark = Color(0xFF94ABA7);
  static const Color borderDark = Color(0xFF233835);

  static const Color statusSuccess = Color(0xFF15803D);
  static const Color statusWarning = Color(0xFFD97706);
  static const Color statusDanger = Color(0xFFDC2626);

  static Color accentFor(bool isDark) => isDark ? primaryBright : primaryAccent;
  static Color innerBg(bool isDark) =>
      isDark ? innerSurfaceDark : innerSurfaceLight;

  static const double radiusCard = 14.0;
  static const double radiusControl = 10.0;

  static const String primaryFontFamily = 'Plus Jakarta Sans';
  static const List<String> fontFallback = [
    'Plus Jakarta Sans',
    'Inter',
    'Roboto',
    'sans-serif',
  ];

  static bool isWeddingOrganizer(UserModel? user) {
    if (user == null || user.isAdmin || user.isClient) return false;
    final sub = CreatorSidebarMenus.normalizeSubRole(user.subRole);
    return sub == 'wedding_organizer' ||
        sub == 'wo' ||
        sub == 'wedding_planner';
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
                color: atelierDark.withValues(alpha: 0.03),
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
}
