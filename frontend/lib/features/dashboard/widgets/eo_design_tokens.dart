import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../models/user_model.dart';
import '../../../services/user_store.dart';
import '../../../widgets/creator_sidebar_menus.dart';
import '../../../widgets/kreavana_image.dart';
import '../../../widgets/upgrade_plan_modal.dart';

/// Minimalist Professional SaaS Design System for kreavana's Event Organizer (EO) workspace.
class EoDesignTokens {
  EoDesignTokens._();

  // ── Core Brand & Surface Palette ───────────────────────────────────────────
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color primaryBlueHover = Color(0xFF1D4ED8);
  static const Color primaryBlueSoft = Color(0xFFEFF6FF);
  static const Color secondaryNavy = Color(0xFF172554);

  static const Color bgOffWhite = Color(0xFFF8FAFC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color borderLight = Color(0xFFE2E8F0);

  // Dark mode balanced SaaS slate surfaces
  static const Color bgDark = Color(0xFF0F172A);
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color surfaceDarkElevated = Color(0xFF0F172A);
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  static const Color borderDark = Color(0xFF334155);

  // Semantic status-only colors
  static const Color statusSuccess = Color(0xFF16A34A);
  static const Color statusSuccessBg = Color(0xFFF0FDF4);
  static const Color statusWarning = Color(0xFFF59E0B);
  static const Color statusWarningBg = Color(0xFFFFFBEB);
  static const Color statusDanger = Color(0xFFDC2626);
  static const Color statusDangerBg = Color(0xFFFEF2F2);

  // Typography
  static const String primaryFontFamily = 'Plus Jakarta Sans';
  static const List<String> fontFallback = [
    'Plus Jakarta Sans',
    'Inter',
    'Roboto',
    'sans-serif',
  ];

  // Radii & Spacing
  static const double radiusCard = 12.0;
  static const double radiusControl = 10.0;
  static const double radiusPill = 20.0;

  static bool isEventOrganizer(UserModel? user) {
    if (user == null) return false;
    final sub = CreatorSidebarMenus.normalizeSubRole(user.subRole);
    return sub == 'event_organizer' || sub == 'eo';
  }

  static Color pageBg(bool isDark) => isDark ? bgDark : bgOffWhite;
  static Color cardBg(bool isDark) => isDark ? surfaceDark : surfaceWhite;
  static Color cardBorder(bool isDark) => isDark ? borderDark : borderLight;
  static Color headingColor(bool isDark) => isDark ? textPrimaryDark : textPrimary;
  static Color mutedColor(bool isDark) => isDark ? textSecondaryDark : textSecondary;

  static BoxDecoration cardDecoration(bool isDark, {bool hovered = false}) {
    return BoxDecoration(
      color: cardBg(isDark),
      borderRadius: BorderRadius.circular(radiusCard),
      border: Border.all(
        color: hovered
            ? primaryBlue.withValues(alpha: isDark ? 0.55 : 0.38)
            : cardBorder(isDark),
        width: 1,
      ),
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: textPrimary.withValues(alpha: hovered ? 0.06 : 0.03),
                blurRadius: hovered ? 14 : 8,
                offset: Offset(0, hovered ? 4 : 2),
              ),
            ],
    );
  }

  static TextStyle headingStyle(
    bool isDark, {
    double size = 16,
    FontWeight weight = FontWeight.w700,
    double? height,
  }) {
    return TextStyle(
      fontFamily: primaryFontFamily,
      fontFamilyFallback: fontFallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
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
      height: height,
      color: color ?? mutedColor(isDark),
    );
  }

  static ButtonStyle primaryButtonStyle({EdgeInsetsGeometry? padding}) {
    return ElevatedButton.styleFrom(
      backgroundColor: primaryBlue,
      foregroundColor: Colors.white,
      elevation: 0,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusControl),
      ),
      textStyle: const TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: fontFallback,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  static ButtonStyle secondaryButtonStyle(
    bool isDark, {
    EdgeInsetsGeometry? padding,
  }) {
    return OutlinedButton.styleFrom(
      foregroundColor: isDark ? Colors.white : primaryBlue,
      backgroundColor: isDark ? surfaceDark : Colors.white,
      side: BorderSide(
        color: isDark ? borderDark : borderLight,
        width: 1,
      ),
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusControl),
      ),
      textStyle: const TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: fontFallback,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Sidebar Paket Pro card tailored cleanly for Event Organizer navigation.
class EoSidebarPaketProCard extends StatelessWidget {
  final UserModel user;
  final bool isDark;

  const EoSidebarPaketProCard({
    super.key,
    required this.user,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveUser = currentUserNotifier.value ?? user;
    final tier = effectiveUser.subscriptionTier.toLowerCase().trim();
    final isProActive = tier == 'pro' || tier == 'super';

    final title = isProActive ? 'Paket Pro Aktif' : 'Upgrade ke Paket Pro';
    final desc = isProActive
        ? 'Nikmati fitur AI EO, kurasi vendor prioritas & pengelolaan event optimal.'
        : 'Aktifkan rekomendasi AI vendor & pengelolaan event berskala penuh.';
    final buttonLabel = isProActive ? 'Kelola Paket' : 'Upgrade ke Pro';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 16, 14, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? EoDesignTokens.surfaceDark : EoDesignTokens.primaryBlueSoft,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusCard),
        border: Border.all(
          color: isDark
              ? EoDesignTokens.borderDark
              : EoDesignTokens.primaryBlue.withValues(alpha: 0.20),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isDark
                      ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: EoDesignTokens.borderLight.withValues(
                      alpha: isDark ? 0.2 : 0.8,
                    ),
                  ),
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: EoDesignTokens.statusWarning,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: EoDesignTokens.headingStyle(isDark, size: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isProActive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: EoDesignTokens.statusSuccess.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                  ),
                  child: const Text(
                    'Aktif',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: EoDesignTokens.statusSuccess,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            desc,
            style: EoDesignTokens.bodyStyle(isDark, size: 11, height: 1.4),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => UpgradePlanModal.show(context, user: effectiveUser),
              style: EoDesignTokens.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(vertical: 9),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark Navy Paket Pro summary card for the EO right sidebar.
class EoRightPaketProCard extends StatelessWidget {
  final UserModel user;

  const EoRightPaketProCard({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveUser = currentUserNotifier.value ?? user;
    final tier = effectiveUser.subscriptionTier.toLowerCase().trim();
    final isProActive = tier == 'pro' || tier == 'super';
    final statusText = isProActive
        ? 'Paket ${tier == 'super' ? 'Super' : 'Pro'} Aktif'
        : (tier == 'plus' ? 'Paket Plus Aktif' : 'Paket Basic');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: EoDesignTokens.secondaryNavy,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusCard),
        border: Border.all(
          color: EoDesignTokens.primaryBlue.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: EoDesignTokens.statusWarning,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Paket Pro',
                  style: TextStyle(
                    fontFamily: EoDesignTokens.primaryFontFamily,
                    fontFamilyFallback: EoDesignTokens.fontFallback,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isProActive
                      ? EoDesignTokens.statusSuccess.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isProActive ? const Color(0xFF86EFAC) : Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isProActive
                ? 'Akses penuh ke Kreavana AI, prioritas kurasi vendor partner, dan manajemen multi-event aktif.'
                : 'Akses rekomendasi AI cerdas, kuota koordinasi vendor prioritas, dan analitik EO lengkap.',
            style: TextStyle(
              fontFamily: EoDesignTokens.primaryFontFamily,
              fontFamilyFallback: EoDesignTokens.fontFallback,
              fontSize: 11.5,
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.82),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => UpgradePlanModal.show(context, user: effectiveUser),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: EoDesignTokens.secondaryNavy,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                ),
              ),
              child: Text(
                isProActive ? 'Kelola Paket' : 'Upgrade Sekarang',
                style: const TextStyle(
                  fontFamily: EoDesignTokens.primaryFontFamily,
                  fontFamilyFallback: EoDesignTokens.fontFallback,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Top-bar user dropdown menu for EO dashboard.
class EoProfileDropdownBadge extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final ValueChanged<String> onSelected;

  const EoProfileDropdownBadge({
    super.key,
    required this.user,
    required this.isDark,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.of(context).size.width < 640;

    return Tooltip(
      message: 'Menu Akun (${user.name})',
      child: PopupMenuButton<String>(
        offset: const Offset(0, 46),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EoDesignTokens.radiusCard),
          side: BorderSide(color: EoDesignTokens.cardBorder(isDark)),
        ),
        color: EoDesignTokens.cardBg(isDark),
        onSelected: onSelected,
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'profil',
            child: _DropdownItemRow(
              icon: Icons.person_outline_rounded,
              label: 'Profil Saya',
              isDark: isDark,
            ),
          ),
          PopupMenuItem(
            value: 'paket',
            child: _DropdownItemRow(
              icon: Icons.workspace_premium_outlined,
              label: 'Kelola Paket Pro',
              isDark: isDark,
            ),
          ),
          PopupMenuItem(
            value: 'pengaturan',
            child: _DropdownItemRow(
              icon: Icons.settings_outlined,
              label: 'Pengaturan',
              isDark: isDark,
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'logout',
            child: _DropdownItemRow(
              icon: Icons.logout_rounded,
              label: 'Keluar Akun',
              isDark: isDark,
              isDanger: true,
            ),
          ),
        ],
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 6 : 10,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: isDark ? EoDesignTokens.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
            border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: EoDesignTokens.primaryBlueSoft,
                child: user.avatarUrl?.isNotEmpty == true
                    ? ClipOval(
                        child: KreavanaImage(
                          url: user.avatarUrl,
                          width: 30,
                          height: 30,
                          isAvatar: true,
                        ),
                      )
                    : const Icon(
                        Icons.person_rounded,
                        size: 16,
                        color: EoDesignTokens.primaryBlue,
                      ),
              ),
              if (!isCompact) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EoDesignTokens.headingStyle(
                          isDark,
                          size: 12,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Event Organizer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EoDesignTokens.bodyStyle(isDark, size: 10),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: EoDesignTokens.mutedColor(isDark),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DropdownItemRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final bool isDanger;

  const _DropdownItemRow({
    required this.icon,
    required this.label,
    required this.isDark,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDanger
        ? EoDesignTokens.statusDanger
        : EoDesignTokens.headingColor(isDark);
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontFamily: EoDesignTokens.primaryFontFamily,
            fontFamilyFallback: EoDesignTokens.fontFallback,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// Reusable AI pill badge for sidebar navigation items.
class KreavanaAiBadge extends StatelessWidget {
  final bool isDark;
  final bool isBlueTheme;

  const KreavanaAiBadge({
    super.key,
    required this.isDark,
    this.isBlueTheme = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isBlueTheme
        ? EoDesignTokens.primaryBlue
        : const Color(0xFF7C3AED);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Text(
        'AI',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : accent,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

/// Confirmation dialog helper for critical EO actions (logout, etc.).
Future<bool> showEoConfirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Lanjutkan',
  bool isDanger = false,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: EoDesignTokens.cardBg(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusCard),
        side: BorderSide(color: EoDesignTokens.cardBorder(isDark)),
      ),
      title: Text(title, style: EoDesignTokens.headingStyle(isDark, size: 16)),
      content: Text(message, style: EoDesignTokens.bodyStyle(isDark, size: 13, height: 1.5)),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          style: EoDesignTokens.secondaryButtonStyle(isDark),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: isDanger
                ? EoDesignTokens.statusDanger
                : EoDesignTokens.primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
            ),
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

/// Helper for route-safe navigation when switching to Grafk/Explore/Kebutuhan/Service.
void navigateEoFeatureRoute(BuildContext context, String route) {
  GoRouter.of(context).go(route);
}
