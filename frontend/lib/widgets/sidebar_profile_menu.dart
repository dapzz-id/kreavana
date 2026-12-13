import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../app/subrole_theme_engine.dart';
import '../app/theme.dart';
import '../features/auth/services/auth_service.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/app_router.dart';
import '../services/multi_account_service.dart';
import '../services/user_store.dart';
import 'app_sweet_alert.dart';
import 'upgrade_plan_modal.dart';

/// Sidebar bottom profile trigger + ChatGPT-style upward popup menu
/// dengan fitur Profil Saya, Kelola Paket, Pengaturan, Keluar Akun,
/// serta Multi-Account Login (maksimal 2 akun).
class SidebarProfileMenu extends StatefulWidget {
  final UserModel user;
  final bool isDark;
  final bool isCollapsed;
  final bool closeParentDrawer;
  final ValueChanged<String>? onNavigateRoute;
  final VoidCallback? onOpenUpgrade;

  const SidebarProfileMenu({
    super.key,
    required this.user,
    required this.isDark,
    this.isCollapsed = false,
    this.closeParentDrawer = false,
    this.onNavigateRoute,
    this.onOpenUpgrade,
  });

  @override
  State<SidebarProfileMenu> createState() => _SidebarProfileMenuState();
}

class _SidebarProfileMenuState extends State<SidebarProfileMenu> {
  final GlobalKey _triggerKey = GlobalKey();
  bool _isHovered = false;
  bool _isMenuOpen = false;
  bool _isSwitching = false;

  void _navigate(BuildContext navContext, String route) {
    if (widget.onNavigateRoute != null) {
      widget.onNavigateRoute!(route);
      return;
    }
    if (!navContext.mounted) return;
    navContext.go(route);
  }

  String _roleDisplayLabel(UserModel u) {
    if (u.isAdmin) return 'Administrator';
    if (u.isInstitution) {
      return u.isInstitutionStaff ? 'Staf Institusi' : 'Institusi';
    }
    if (u.isCorporate) return 'Corporate';
    if (u.isGovernment) return 'Pemerintah';
    final rawSub = (u.subRole ?? '').trim();
    if (rawSub.isNotEmpty) {
      return rawSub
          .split('_')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');
    }
    return u.role == 'creator' ? 'Kreator' : 'Klien';
  }

  String _packageMenuLabel(UserModel u) {
    final tier = u.subscriptionTier.trim().toLowerCase();
    switch (tier) {
      case 'super':
        return 'Kelola Paket Super';
      case 'pro':
        return 'Kelola Paket Pro';
      case 'plus':
        return 'Kelola Paket Plus';
      default:
        return 'Upgrade Paket';
    }
  }

  String _profileRouteFor(UserModel u) {
    if (u.isAdmin) return AppRoutes.profil;
    if (u.isInstitutionStaff) return AppRoutes.profilAkun;
    if (u.isInstitution || u.isGovernment) return AppRoutes.profilInstitusi;
    return AppRoutes.profil;
  }

  String _settingsRouteFor(UserModel u) {
    if (u.isAdmin) return AppRoutes.adminSystemSettings;
    return AppRoutes.pengaturan;
  }

  String _homeRouteFor(UserModel u) {
    return u.isAdmin ? AppRoutes.adminDashboard : AppRoutes.beranda;
  }

  Widget _buildAvatar(UserModel u, Color accentColor, {double radius = 18}) {
    final hasUrl = u.avatarUrl != null && u.avatarUrl!.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: widget.isDark
          ? const Color(0xFF2D2A3E)
          : accentColor.withValues(alpha: 0.14),
      backgroundImage: hasUrl
          ? CachedNetworkImageProvider(
              ApiService.resolveAssetUrl(u.avatarUrl!),
            )
          : null,
      child: hasUrl
          ? null
          : Icon(
              Icons.person_rounded,
              color: accentColor,
              size: radius * 1.05,
            ),
    );
  }

  Future<void> _openUpwardMenu(UserModel activeUser, Color accentColor) async {
    if (_isSwitching) return;

    final box = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    final offset = box.localToGlobal(Offset.zero);
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final screenHeight = media.size.height;

    const double menuWidth = 264.0;
    final double computedLeft = widget.isCollapsed
        ? (offset.dx + 8).clamp(8.0, (screenWidth - menuWidth - 8).clamp(8.0, screenWidth))
        : offset.dx.clamp(8.0, (screenWidth - menuWidth - 8).clamp(8.0, screenWidth));
    final double bottomDistance =
        (screenHeight - offset.dy + 8).clamp(16.0, screenHeight - 120.0);

    setState(() => _isMenuOpen = true);

    final action = await showGeneralDialog<_ProfileMenuAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup menu profil',
      barrierColor: Colors.black.withValues(alpha: 0.14),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogCtx, anim, secondaryAnim) {
        return Stack(
          children: [
            Positioned(
              left: computedLeft,
              bottom: bottomDistance,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: menuWidth,
                  maxWidth: menuWidth,
                  maxHeight: (offset.dy - media.padding.top - 16)
                      .clamp(220.0, screenHeight * 0.78),
                ),
                child: _UpwardProfilePopupCard(
                  activeUser: activeUser,
                  isDark: widget.isDark,
                  accentColor: accentColor,
                  roleLabelBuilder: _roleDisplayLabel,
                  packageLabel: _packageMenuLabel(activeUser),
                  avatarBuilder: (u, r) => _buildAvatar(u, accentColor, radius: r),
                  onSelect: (selected) => Navigator.of(dialogCtx).pop(selected),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (dialogCtx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );

    if (mounted) {
      setState(() => _isMenuOpen = false);
    }
    if (action == null || !mounted) return;

    await _handleMenuAction(action, activeUser);
  }

  Future<void> _handleMenuAction(
    _ProfileMenuAction action,
    UserModel activeUser,
  ) async {
    // Jika berada di dalam mobile drawer, tutup drawer sebelum navigasi/modal
    final parentCtx = context;
    if (widget.closeParentDrawer && Navigator.of(parentCtx).canPop()) {
      Navigator.of(parentCtx).pop();
    }

    switch (action.type) {
      case _ProfileMenuActionType.profile:
        _navigate(parentCtx, _profileRouteFor(activeUser));
        break;
      case _ProfileMenuActionType.upgrade:
        if (widget.onOpenUpgrade != null) {
          widget.onOpenUpgrade!();
        } else if (parentCtx.mounted) {
          UpgradePlanModal.show(parentCtx, user: activeUser);
        }
        break;
      case _ProfileMenuActionType.settings:
        _navigate(parentCtx, _settingsRouteFor(activeUser));
        break;
      case _ProfileMenuActionType.addAccount:
        if (MultiAccountService.instance.canAddAccount) {
          _navigate(parentCtx, AppRoutes.addAccount);
        } else if (parentCtx.mounted) {
          await _showMaxAccountsLimitDialog(parentCtx, activeUser);
        }
        break;
      case _ProfileMenuActionType.switchAccount:
        final targetId = action.targetUserId;
        if (targetId != null && targetId.isNotEmpty) {
          await _performSwitchAccount(parentCtx, targetId);
        }
        break;
      case _ProfileMenuActionType.logoutSpecificAccount:
        final targetId = action.targetUserId;
        if (targetId != null && targetId.isNotEmpty) {
          await _confirmAndLogoutSpecificAccount(parentCtx, targetId);
        }
        break;
      case _ProfileMenuActionType.logoutActive:
        await _confirmAndLogoutActive(parentCtx, activeUser);
        break;
    }
  }

  Future<void> _performSwitchAccount(
    BuildContext navContext,
    String targetUserId,
  ) async {
    if (_isSwitching) return;
    if (mounted) setState(() => _isSwitching = true);
    try {
      final result = await MultiAccountService.instance.switchAccount(targetUserId);
      if (!navContext.mounted) return;
      if (result.success && result.user != null) {
        _navigate(navContext, _homeRouteFor(result.user!));
      } else {
        AppSweetAlert.warning(
          navContext,
          result.message ?? 'Gagal beralih akun. Silakan login kembali.',
          title: 'Tidak Dapat Beralih Akun',
        );
      }
    } finally {
      if (mounted) setState(() => _isSwitching = false);
    }
  }

  Future<void> _confirmAndLogoutSpecificAccount(
    BuildContext navContext,
    String targetUserId,
  ) async {
    final saved = MultiAccountService.instance.accounts
        .where((a) => a.userId == targetUserId)
        .toList();
    final targetName = saved.isNotEmpty ? saved.first.user.name : 'akun ini';

    final confirmed = await showDialog<bool>(
      context: navContext,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Keluar dari Akun'),
        content: Text(
          'Apakah Anda yakin ingin keluar dari sesi "$targetName"? Sesi akun aktif Anda saat ini tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Keluar',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await MultiAccountService.instance.logoutAccount(targetUserId);
    if (navContext.mounted) {
      AppSweetAlert.info(
        navContext,
        'Akun "$targetName" telah dikeluarkan. Slot tersedia untuk menambahkan akun baru.',
        title: 'Akun Dikeluarkan',
      );
    }
  }

  Future<void> _confirmAndLogoutActive(
    BuildContext navContext,
    UserModel activeUser,
  ) async {
    final accounts = MultiAccountService.instance.accounts;
    final otherAccounts =
        accounts.where((a) => a.userId != activeUser.id).toList();
    final otherName =
        otherAccounts.isNotEmpty ? otherAccounts.first.user.name : null;

    final confirmed = await showDialog<bool>(
      context: navContext,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Keluar Akun'),
        content: Text(
          otherName != null
              ? 'Apakah Anda yakin ingin keluar dari "${activeUser.name}"? Anda akan otomatis beralih ke akun "$otherName".'
              : 'Apakah Anda yakin ingin keluar dari Kreavana?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Keluar',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final result = await AuthService.logout();
    if (!navContext.mounted) return;
    if (result.switchedToAnotherAccount && result.activeUser != null) {
      _navigate(navContext, _homeRouteFor(result.activeUser!));
    } else {
      _navigate(navContext, AppRoutes.login);
    }
  }

  /// Modal ChatGPT-style saat sudah 2 akun login dan user mencoba klik "Tambah Akun".
  /// Memaksa user logout salah satu akun terlebih dahulu sebelum menambah akun baru.
  Future<void> _showMaxAccountsLimitDialog(
    BuildContext navContext,
    UserModel activeUser,
  ) async {
    final isDark = Theme.of(navContext).brightness == Brightness.dark;
    final accentColor = SubRoleThemeEngine.getAccentColorForUser(activeUser);
    final accounts = MultiAccountService.instance.accounts;

    final selectedToLogoutId = await showDialog<String>(
      context: navContext,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppTheme.cardDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.group_off_rounded,
                color: Colors.amber,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Batas Maksimal 2 Akun',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Maksimal ${MultiAccountService.maxAccounts} akun dapat masuk secara bersamaan. Untuk menambahkan akun baru, silakan keluarkan (logout) salah satu akun berikut terlebih dahulu:',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 14),
              ...accounts.map((acc) {
                final isCurrent = acc.userId == activeUser.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppTheme.inputBorder
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildAvatar(acc.user, accentColor, radius: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    acc.user.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (isCurrent) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accentColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Aktif',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '@${acc.user.username} • ${_roleDisplayLabel(acc.user)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? Colors.white60
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(acc.userId),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: BorderSide(
                            color: Colors.redAccent.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Keluar',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );

    if (selectedToLogoutId == null || !navContext.mounted) return;

    await MultiAccountService.instance.logoutAccount(selectedToLogoutId);
    if (!navContext.mounted) return;
    if (MultiAccountService.instance.canAddAccount) {
      _navigate(navContext, AppRoutes.addAccount);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        MultiAccountService.instance,
        currentUserNotifier,
      ]),
      builder: (context, _) {
        final effectiveUser = currentUserNotifier.value ?? widget.user;
        final accentColor =
            SubRoleThemeEngine.getAccentColorForUser(effectiveUser);
        final savedCount = MultiAccountService.instance.accountCount;

        if (widget.isCollapsed) {
          return Container(
            key: _triggerKey,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            alignment: Alignment.center,
            child: Tooltip(
              message:
                  'Menu Akun • ${effectiveUser.name} (@${effectiveUser.username})',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _isHovered = true),
                onExit: (_) => setState(() => _isHovered = false),
                child: InkWell(
                  onTap: () => _openUpwardMenu(effectiveUser, accentColor),
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: (_isHovered || _isMenuOpen)
                          ? accentColor.withValues(
                              alpha: widget.isDark ? 0.18 : 0.1,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (_isHovered || _isMenuOpen)
                            ? accentColor.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _buildAvatar(effectiveUser, accentColor, radius: 17),
                        if (savedCount >= 2)
                          Positioned(
                            right: -3,
                            bottom: -3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: widget.isDark
                                      ? AppTheme.cardDark
                                      : Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                '$savedCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          key: _triggerKey,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openUpwardMenu(effectiveUser, accentColor),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: (_isHovered || _isMenuOpen)
                        ? (widget.isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : const Color(0xFFF1F5F9))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isMenuOpen
                          ? accentColor.withValues(alpha: 0.45)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _buildAvatar(effectiveUser, accentColor, radius: 18),
                          if (savedCount >= 2)
                            Positioned(
                              right: -3,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: widget.isDark
                                        ? AppTheme.cardDark
                                        : Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  '$savedCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              effectiveUser.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: widget.isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '@${effectiveUser.username}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: widget.isDark
                                          ? Colors.grey.shade400
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                if (_SubscriptionTierBadge.isUpgraded(
                                  effectiveUser.subscriptionTier,
                                )) ...[
                                  const SizedBox(width: 6),
                                  _SubscriptionTierBadge(
                                    tier: effectiveUser.subscriptionTier,
                                    isDark: widget.isDark,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (_isSwitching)
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accentColor,
                          ),
                        )
                      else
                        AnimatedRotation(
                          turns: _isMenuOpen ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: Icon(
                            Icons.keyboard_arrow_up_rounded,
                            size: 20,
                            color: widget.isDark
                                ? Colors.white60
                                : Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

enum _ProfileMenuActionType {
  profile,
  upgrade,
  settings,
  addAccount,
  switchAccount,
  logoutSpecificAccount,
  logoutActive,
}

class _ProfileMenuAction {
  final _ProfileMenuActionType type;
  final String? targetUserId;

  const _ProfileMenuAction(this.type, {this.targetUserId});
}

class _UpwardProfilePopupCard extends StatelessWidget {
  final UserModel activeUser;
  final bool isDark;
  final Color accentColor;
  final String Function(UserModel) roleLabelBuilder;
  final String packageLabel;
  final Widget Function(UserModel, double) avatarBuilder;
  final ValueChanged<_ProfileMenuAction> onSelect;

  const _UpwardProfilePopupCard({
    required this.activeUser,
    required this.isDark,
    required this.accentColor,
    required this.roleLabelBuilder,
    required this.packageLabel,
    required this.avatarBuilder,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final multiService = MultiAccountService.instance;
    final savedList = multiService.accounts.isNotEmpty
        ? multiService.accounts
        : [
            SavedAccount(
              userId: activeUser.id ?? '',
              user: activeUser,
              savedAt: DateTime.now(),
            ),
          ];
    final isFull = savedList.length >= MultiAccountService.maxAccounts;
    final showPackageItem =
        !activeUser.isAdmin && !activeUser.isInstitutionStaff;
    final borderColor =
        isDark ? AppTheme.inputBorder : const Color(0xFFE2E8F0);
    final mutedColor = isDark ? Colors.white60 : const Color(0xFF64748B);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1A172B) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Multi-Account Section Header ────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'AKUN TERHUBUNG',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: mutedColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isFull
                              ? Colors.amber.withValues(alpha: 0.16)
                              : accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${savedList.length}/${MultiAccountService.maxAccounts}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isFull ? Colors.amber.shade700 : accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Saved Accounts List ─────────────────────────────────────
                ...savedList.map((acc) {
                  final isActive = acc.userId == activeUser.id;
                  final displayUser = isActive ? activeUser : acc.user;
                  final showTierBadge = _SubscriptionTierBadge.isUpgraded(
                    displayUser.subscriptionTier,
                  );
                  return InkWell(
                    onTap: isActive
                        ? null
                        : () => onSelect(
                              _ProfileMenuAction(
                                _ProfileMenuActionType.switchAccount,
                                targetUserId: acc.userId,
                              ),
                            ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      color: isActive
                          ? accentColor.withValues(alpha: isDark ? 0.14 : 0.07)
                          : Colors.transparent,
                      child: Row(
                        children: [
                          avatarBuilder(displayUser, 15),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  displayUser.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        roleLabelBuilder(displayUser),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: mutedColor,
                                        ),
                                      ),
                                    ),
                                    if (showTierBadge) ...[
                                      const SizedBox(width: 6),
                                      _SubscriptionTierBadge(
                                        tier: displayUser.subscriptionTier,
                                        isDark: isDark,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (isActive)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: accentColor,
                            )
                          else
                            Tooltip(
                              message: 'Keluar dari akun ini',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => onSelect(
                                  _ProfileMenuAction(
                                    _ProfileMenuActionType.logoutSpecificAccount,
                                    targetUserId: acc.userId,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.logout_rounded,
                                    size: 16,
                                    color: Colors.redAccent.withValues(
                                      alpha: 0.85,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),

                // ── Tambah Akun (Max 2) ─────────────────────────────────────
                _PopupMenuActionRow(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Tambah Akun',
                  isDark: isDark,
                  trailing: isFull
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Maks. 2',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.amber.shade300
                                  : Colors.amber.shade800,
                            ),
                          ),
                        )
                      : null,
                  onTap: () => onSelect(
                    const _ProfileMenuAction(_ProfileMenuActionType.addAccount),
                  ),
                ),

                Divider(height: 12, thickness: 1, color: borderColor),

                // ── Menu Profil (Dipindahkan dari Topbar Beranda) ───────────
                _PopupMenuActionRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Profil Saya',
                  isDark: isDark,
                  onTap: () => onSelect(
                    const _ProfileMenuAction(_ProfileMenuActionType.profile),
                  ),
                ),
                if (showPackageItem)
                  _PopupMenuActionRow(
                    icon: Icons.workspace_premium_outlined,
                    label: packageLabel,
                    isDark: isDark,
                    onTap: () => onSelect(
                      const _ProfileMenuAction(_ProfileMenuActionType.upgrade),
                    ),
                  ),
                _PopupMenuActionRow(
                  icon: Icons.settings_outlined,
                  label: 'Pengaturan',
                  isDark: isDark,
                  onTap: () => onSelect(
                    const _ProfileMenuAction(_ProfileMenuActionType.settings),
                  ),
                ),

                Divider(height: 12, thickness: 1, color: borderColor),

                // ── Keluar Akun Aktif ───────────────────────────────────────
                _PopupMenuActionRow(
                  icon: Icons.logout_rounded,
                  label: 'Keluar Akun',
                  isDark: isDark,
                  isDanger: true,
                  onTap: () => onSelect(
                    const _ProfileMenuAction(
                      _ProfileMenuActionType.logoutActive,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubscriptionTierBadge extends StatelessWidget {
  final String tier;
  final bool isDark;

  const _SubscriptionTierBadge({
    required this.tier,
    required this.isDark,
  });

  static String _normalize(String raw) => raw.trim().toLowerCase();

  /// Hanya menampilkan badge untuk paket berbayar (Plus / Pro / Super).
  /// Paket Basic / Free sengaja tidak ditampilkan agar tampilan tetap bersih.
  static bool isUpgraded(String rawTier) {
    final t = _normalize(rawTier);
    return t == 'plus' || t == 'pro' || t == 'super';
  }

  @override
  Widget build(BuildContext context) {
    final t = _normalize(tier);
    if (!isUpgraded(t)) return const SizedBox.shrink();

    final String label;
    final IconData icon;
    final Color primary;

    switch (t) {
      case 'super':
        label = 'SUPER';
        icon = Icons.auto_awesome_rounded;
        primary = const Color(0xFFD97706); // Amber Gold
        break;
      case 'pro':
        label = 'PRO';
        icon = Icons.workspace_premium_rounded;
        primary = const Color(0xFF7C3AED); // Royal Violet
        break;
      default:
        label = 'PLUS';
        icon = Icons.bolt_rounded;
        primary = const Color(0xFF2563EB); // Cobalt Blue
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.22 : 0.11),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.55 : 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 9.5,
            color: isDark ? _lighten(primary) : primary,
          ),
          const SizedBox(width: 2.5),
          Text(
            label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.45,
              height: 1.1,
              color: isDark ? _lighten(primary) : primary,
            ),
          ),
        ],
      ),
    );
  }

  Color _lighten(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + 0.18).clamp(0.0, 0.92)).toColor();
  }
}

class _PopupMenuActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final bool isDanger;
  final Widget? trailing;
  final VoidCallback onTap;

  const _PopupMenuActionRow({
    required this.icon,
    required this.label,
    required this.isDark,
    this.isDanger = false,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDanger
        ? const Color(0xFFDC2626)
        : (isDark ? Colors.white : const Color(0xFF0F172A));

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isDanger ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
