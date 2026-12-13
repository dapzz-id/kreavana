import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../../../widgets/creator_sidebar_menus.dart';

/// Post-Production Amethyst Violet Design System for Kreavana's Editor workspace.
/// 1-Tone Amethyst Violet (#7E22CE / #9333EA) + Cool Suite Mist.
class EditorDesignTokens {
  EditorDesignTokens._();

  // Brand & Surface Palette (1-Tone Post-Production Amethyst Violet)
  static const Color primaryAccent = Color(0xFF7E22CE); // Post-Pro Amethyst
  static const Color primaryDeep = Color(0xFF581C87); // Deep Grading Plum
  static const Color primaryBright = Color(0xFFA855F7); // Luminous Violet
  static const Color primarySoft = Color(0xFFF3E8FF); // Soft Lavender Tint
  static const Color suiteDark = Color(0xFF130E1A); // Post-Pro Suite Charcoal
  static const Color suiteSlate = Color(0xFF211730); // Darkroom Violet Slate

  static const Color bgLight = Color(0xFFFAF8FC); // Clean Suite Mist
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color innerSurfaceLight = Color(0xFFF4EFF9); // Soft Violet Paper
  static const Color textPrimaryLight = Color(0xFF1A1423);
  static const Color textMutedLight = Color(0xFF675D75);
  static const Color borderLight = Color(0xFFE7DDF2);

  static const Color bgDark = Color(0xFF100D16); // Post-Production Darkroom
  static const Color surfaceDark = Color(0xFF181422);
  static const Color innerSurfaceDark = Color(0xFF221C30);
  static const Color textPrimaryDark = Color(0xFFFAF8FC);
  static const Color textMutedDark = Color(0xFFA59AB5);
  static const Color borderDark = Color(0xFF312844);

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

  static bool isEditor(UserModel? user) {
    if (user == null || user.isAdmin || user.isClient) return false;
    final sub = CreatorSidebarMenus.normalizeSubRole(user.subRole);
    return sub == 'editor' ||
        sub == 'video_editor' ||
        sub == 'photo_editor' ||
        sub == 'audio_editor' ||
        sub == 'colorist' ||
        sub == 'retoucher';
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
                color: suiteDark.withValues(alpha: 0.03),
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
