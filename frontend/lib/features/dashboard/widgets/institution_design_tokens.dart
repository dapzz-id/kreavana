import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../../../widgets/creator_sidebar_menus.dart';

/// Academic Indigo Design System for Kreavana's Education Institution Portal.
/// 1-Tone Academic Royal Indigo (#4338CA / #3730A3) + Clean Ivory Slate.
class InstitutionDesignTokens {
  InstitutionDesignTokens._();

  // Brand & Surface Palette (1-Tone Academic Indigo + Ivory Slate)
  static const Color primaryAccent = Color(0xFF4338CA); // Academic Indigo
  static const Color primaryDeep = Color(0xFF312E81); // Deep Collegiate Indigo
  static const Color primaryBright = Color(0xFF6366F1); // Luminous Indigo
  static const Color primarySoft = Color(0xFFE0E7FF); // Soft Indigo Wash
  static const Color portalDark = Color(0xFF111326); // Academic Midnight
  static const Color portalSlate = Color(0xFF1E2244); // Collegiate Slate

  static const Color bgLight = Color(0xFFF8F9FC); // Clean Ivory Slate
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color innerSurfaceLight = Color(0xFFF1F3FA); // Subtle Indigo Mist
  static const Color textPrimaryLight = Color(0xFF111827);
  static const Color textMutedLight = Color(0xFF5B6478);
  static const Color borderLight = Color(0xFFE2E6F2);

  static const Color bgDark = Color(0xFF0E101A); // Academic Night
  static const Color surfaceDark = Color(0xFF151828);
  static const Color innerSurfaceDark = Color(0xFF1D2136);
  static const Color textPrimaryDark = Color(0xFFF5F7FF);
  static const Color textMutedDark = Color(0xFF9CA3BC);
  static const Color borderDark = Color(0xFF282E4A);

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

  static bool isInstitution(UserModel? user) {
    if (user == null || user.isAdmin) return false;
    final sub = CreatorSidebarMenus.normalizeSubRole(user.subRole);
    final verif = (user.verificationType ?? '').toLowerCase().trim();
    final uname = user.username.toLowerCase().trim();
    return sub == 'institution' ||
        sub == 'institusi' ||
        sub == 'school' ||
        sub == 'education' ||
        sub == 'campus' ||
        sub == 'sekolah' ||
        sub == 'kampus' ||
        sub == 'smk' ||
        sub == 'universitas' ||
        verif == 'institution' ||
        uname.contains('institution') ||
        uname.contains('sekolah') ||
        uname.contains('smk');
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
                color: portalDark.withValues(alpha: 0.03),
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
