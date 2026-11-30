import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../app/theme.dart';
import '../features/auth/services/auth_service.dart';
import '../models/user_model.dart';
import '../services/app_router.dart';
import '../services/user_store.dart';
import '../utils/app_errors.dart';
import '../widgets/app_breadcrumbs.dart';
import '../widgets/app_sweet_alert.dart';
import '../widgets/desktop_sidebar_layout.dart';
import '../widgets/totp_qr_code_widget.dart';

class SecuritySettingsScreen extends StatefulWidget {
  final UserModel? user;

  const SecuritySettingsScreen({
    super.key,
    this.user,
  });

  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen> {
  UserModel? _user;
  bool _isLoadingStatus = true;
  bool _mfaEnabled = false;
  bool _mfaSupported = true;
  String? _unsupportedReason;
  String? _confirmedAt;
  int _recoveryCodesRemaining = 0;

  // Step-by-step Enrollment State
  final _setupPasswordCtrl = TextEditingController();
  final _confirmCodeCtrl = TextEditingController();
  bool _obscureSetupPassword = true;
  bool _isInitiatingSetup = false;
  bool _isConfirmingSetup = false;
  Map<String, dynamic>? _pendingSetupData;
  List<String>? _freshRecoveryCodes;

  // Change Password State
  final _pwdFormKey = GlobalKey<FormState>();
  final _currentPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();
  bool _obscureCurrentPwd = true;
  bool _obscureNewPwd = true;
  bool _obscureConfirmPwd = true;
  bool _isSavingPassword = false;

  @override
  void initState() {
    super.initState();
    _user = widget.user ?? currentUserNotifier.value;
    _mfaEnabled = _user?.twoFactorEnabled ?? false;
    _loadMfaStatus();
  }

  @override
  void dispose() {
    _setupPasswordCtrl.dispose();
    _confirmCodeCtrl.dispose();
    _currentPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMfaStatus() async {
    setState(() => _isLoadingStatus = true);
    try {
      final current = _user ?? await AuthService.getCurrentUser();
      if (current != null) {
        _user = current;
      }

      final res = await AuthService.getMfaStatus();
      if (!mounted) return;

      if (res['status'] == true && res['data'] is Map) {
        final data = Map<String, dynamic>.from(res['data'] as Map);
        final enabled = data['two_factor_enabled'] == true;
        setState(() {
          _mfaEnabled = enabled;
          _mfaSupported = data['supported'] != false;
          _unsupportedReason = data['reason']?.toString();
          _confirmedAt = data['confirmed_at']?.toString();
          _recoveryCodesRemaining =
              int.tryParse('${data['recovery_codes_remaining'] ?? 0}') ?? 0;
          _isLoadingStatus = false;
        });
        await _syncUserTwoFactorFlag(enabled);
      } else {
        setState(() => _isLoadingStatus = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingStatus = false);
      }
    }
  }

  Future<void> _syncUserTwoFactorFlag(bool enabled) async {
    final user = _user ?? currentUserNotifier.value;
    if (user == null || user.twoFactorEnabled == enabled) return;
    final updated = user.copyWith(twoFactorEnabled: enabled);
    _user = updated;
    currentUserNotifier.value = updated;
    await AuthService.updateLocalUser(updated);
  }

  Future<void> _startMfaSetup() async {
    final password = _setupPasswordCtrl.text;
    if (password.isEmpty) {
      AppSnackbar.error(
        context,
        'Masukkan kata sandi akun Anda saat ini untuk memulai.',
      );
      return;
    }

    setState(() => _isInitiatingSetup = true);
    final res = await AuthService.setupMfa(currentPassword: password);
    if (!mounted) return;
    setState(() => _isInitiatingSetup = false);

    if (res['status'] == true && res['data'] is Map) {
      setState(() {
        _pendingSetupData = Map<String, dynamic>.from(res['data'] as Map);
        _setupPasswordCtrl.clear();
        _confirmCodeCtrl.clear();
      });
    } else {
      AppSnackbar.error(context, AppErrors.messageFromResult(res));
    }
  }

  Future<void> _confirmMfaSetup() async {
    final code = _confirmCodeCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      AppSnackbar.error(
        context,
        'Masukkan kode 6 digit angka dari aplikasi Authenticator Anda.',
      );
      return;
    }

    setState(() => _isConfirmingSetup = true);
    final res = await AuthService.confirmMfa(code: code);
    if (!mounted) return;
    setState(() => _isConfirmingSetup = false);

    if (res['status'] == true && res['data'] is Map) {
      final data = Map<String, dynamic>.from(res['data'] as Map);
      final rawCodes = data['recovery_codes'];
      final codes = rawCodes is List
          ? rawCodes.map((e) => e.toString()).toList()
          : <String>[];

      setState(() {
        _mfaEnabled = true;
        _pendingSetupData = null;
        _confirmCodeCtrl.clear();
        _freshRecoveryCodes = codes;
        _recoveryCodesRemaining = codes.length;
        _confirmedAt = data['confirmed_at']?.toString();
      });

      await _syncUserTwoFactorFlag(true);
      if (mounted) {
        AppSweetAlert.success(
          context,
          'Autentikasi Dua Faktor (2FA) aktif! Simpan 8 kode pemulihan darurat Anda sekarang.',
          title: '2FA Berhasil Diaktifkan',
        );
      }
    } else {
      AppSnackbar.error(context, AppErrors.messageFromResult(res));
    }
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppSnackbar.success(context, '$label berhasil disalin ke clipboard.');
  }

  Future<void> _showRegenerateRecoveryDialog() async {
    final pwdCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    bool obscurePwd = true;
    bool submitting = false;
    String? errText;

    final newCodes = await showDialog<List<String>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Buat Ulang Kode Pemulihan',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Seluruh kode pemulihan lama akan langsung hangus dan diganti dengan 8 kode baru.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 16),
                if (errText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      errText!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: pwdCtrl,
                  obscureText: obscurePwd,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi Saat Ini',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePwd ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                      onPressed: () =>
                          setModalState(() => obscurePwd = !obscurePwd),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Kode 6 Digit Authenticator',
                    hintText: '000000',
                    prefixIcon: Icon(Icons.shield_outlined, size: 18),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (pwdCtrl.text.isEmpty || codeCtrl.text.length != 6) {
                        setModalState(() {
                          errText =
                              'Masukkan kata sandi saat ini dan 6 digit kode Authenticator.';
                        });
                        return;
                      }
                      setModalState(() {
                        submitting = true;
                        errText = null;
                      });
                      final res = await AuthService.regenerateMfaRecoveryCodes(
                        currentPassword: pwdCtrl.text,
                        code: codeCtrl.text,
                      );
                      if (!ctx.mounted) return;
                      if (res['status'] == true && res['data'] is Map) {
                        final raw = (res['data'] as Map)['recovery_codes'];
                        final list = raw is List
                            ? raw.map((e) => e.toString()).toList()
                            : <String>[];
                        Navigator.pop(ctx, list);
                      } else {
                        setModalState(() {
                          submitting = false;
                          errText = AppErrors.messageFromResult(res);
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryPurple,
                foregroundColor: Colors.white,
              ),
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Buat Ulang'),
            ),
          ],
        ),
      ),
    );

    pwdCtrl.dispose();
    codeCtrl.dispose();

    if (newCodes != null && mounted) {
      setState(() {
        _freshRecoveryCodes = newCodes;
        _recoveryCodesRemaining = newCodes.length;
      });
      AppSnackbar.success(
        context,
        '8 kode pemulihan baru berhasil dibuat. Simpan di tempat aman.',
      );
    }
  }

  Future<void> _showDisableMfaDialog() async {
    final pwdCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    bool obscurePwd = true;
    bool submitting = false;
    String? errText;

    final disabled = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Nonaktifkan 2FA?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Menonaktifkan 2FA akan menurunkan perlindungan akun Anda. '
                  'Konfirmasi kata sandi dan kode Authenticator (atau kode pemulihan) untuk melanjutkan.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 16),
                if (errText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      errText!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: pwdCtrl,
                  obscureText: obscurePwd,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi Saat Ini',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePwd ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                      onPressed: () =>
                          setModalState(() => obscurePwd = !obscurePwd),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kode 6 Digit / Kode Pemulihan',
                    hintText: '000000 atau XXXX-XXXX',
                    prefixIcon: Icon(Icons.key_outlined, size: 18),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (pwdCtrl.text.isEmpty ||
                          codeCtrl.text.trim().length < 6) {
                        setModalState(() {
                          errText =
                              'Masukkan kata sandi saat ini dan kode verifikasi 2FA.';
                        });
                        return;
                      }
                      setModalState(() {
                        submitting = true;
                        errText = null;
                      });
                      final res = await AuthService.disableMfa(
                        currentPassword: pwdCtrl.text,
                        code: codeCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      if (res['status'] == true) {
                        Navigator.pop(ctx, true);
                      } else {
                        setModalState(() {
                          submitting = false;
                          errText = AppErrors.messageFromResult(res);
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Nonaktifkan 2FA'),
            ),
          ],
        ),
      ),
    );

    pwdCtrl.dispose();
    codeCtrl.dispose();

    if (disabled == true && mounted) {
      setState(() {
        _mfaEnabled = false;
        _pendingSetupData = null;
        _freshRecoveryCodes = null;
        _recoveryCodesRemaining = 0;
        _confirmedAt = null;
      });
      await _syncUserTwoFactorFlag(false);
      if (mounted) {
        AppSnackbar.info(
          context,
          'Autentikasi Dua Faktor (2FA) telah dinonaktifkan.',
        );
      }
    }
  }

  Future<void> _handleChangePassword() async {
    if (!_pwdFormKey.currentState!.validate()) return;

    setState(() => _isSavingPassword = true);
    final res = await AuthService.changePassword(
      currentPassword: _currentPwdCtrl.text,
      newPassword: _newPwdCtrl.text,
    );
    if (!mounted) return;
    setState(() => _isSavingPassword = false);

    if (res['status'] == true) {
      _currentPwdCtrl.clear();
      _newPwdCtrl.clear();
      _confirmPwdCtrl.clear();
      AppSweetAlert.success(
        context,
        res['message']?.toString() ?? 'Kata sandi akun berhasil diperbarui.',
        title: 'Kata Sandi Diperbarui',
      );
    } else {
      AppSnackbar.error(context, AppErrors.messageFromResult(res));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 900;

    final content = Scaffold(
      backgroundColor: isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
      appBar: AppBar(
        automaticallyImplyLeading: !isDesktop && Navigator.canPop(context),
        toolbarHeight: isDesktop ? 80 : 70,
        titleSpacing: isDesktop ? 32 : 16,
        elevation: 0,
        title: const Text(
          'Keamanan & Verifikasi 2FA',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoadingStatus
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadMfaStatus,
              color: AppTheme.primaryPurple,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 32 : 16,
                  16,
                  isDesktop ? 32 : 16,
                  110,
                ),
                children: [
                  AppBreadcrumbs(
                    items: (_user?.isAdmin == true)
                        ? [
                            BreadcrumbItem(
                              label: 'Dasbor Admin',
                              icon: Icons.admin_panel_settings_rounded,
                              onTap: () =>
                                  context.go(AppRoutes.adminDashboard),
                            ),
                            BreadcrumbItem(
                              label: 'Profil Saya',
                              icon: Icons.person_rounded,
                              onTap: () => context.go(AppRoutes.profil),
                            ),
                            const BreadcrumbItem(
                              label: 'Keamanan & 2FA',
                              icon: Icons.shield_outlined,
                            ),
                          ]
                        : [
                            BreadcrumbItem(
                              label: 'Beranda',
                              icon: Icons.home_rounded,
                              onTap: () => context.go(AppRoutes.beranda),
                            ),
                            BreadcrumbItem(
                              label: 'Pengaturan',
                              icon: Icons.settings_rounded,
                              onTap: () => context.go(AppRoutes.pengaturan),
                            ),
                            const BreadcrumbItem(
                              label: 'Keamanan & 2FA',
                              icon: Icons.shield_outlined,
                            ),
                          ],
                  ),
                  const SizedBox(height: 16),

                  // ── 1. Two-Factor Authentication (TOTP) Card ──────────────
                  _buildMfaCard(isDark, isDesktop),

                  if (_freshRecoveryCodes != null &&
                      _freshRecoveryCodes!.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _buildRecoveryCodesVaultCard(isDark),
                  ],

                  const SizedBox(height: 20),

                  // ── 2. Change Password Card ───────────────────────────────
                  _buildChangePasswordCard(isDark),
                ],
              ),
            ),
    );

    if (isDesktop && _user != null && !_user!.isGuest) {
      return DesktopSidebarLayout(
        user: _user!,
        activeRoute: 'pengaturan',
        child: content,
      );
    }

    return content;
  }

  Widget _buildMfaCard(bool isDark, bool isDesktop) {
    final cardColor = isDark ? AppTheme.cardDark : Colors.white;
    final borderColor =
        isDark ? AppTheme.inputBorder : AppTheme.inputBorderLight;
    final mutedColor = isDark ? AppTheme.textMuted : AppTheme.textMutedLight;

    return Container(
      padding: EdgeInsets.all(isDesktop ? 24 : 18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _mfaEnabled
              ? const Color(0xFF10B981).withValues(alpha: 0.45)
              : borderColor,
          width: _mfaEnabled ? 1.4 : 1,
        ),
        boxShadow: isDark ? null : AppTheme.cardShadowLight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Status Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: (_mfaEnabled
                          ? const Color(0xFF10B981)
                          : const Color(0xFF2563EB))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _mfaEnabled
                      ? Icons.verified_user_rounded
                      : Icons.phonelink_lock_rounded,
                  color: _mfaEnabled
                      ? const Color(0xFF10B981)
                      : const Color(0xFF2563EB),
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Autentikasi Dua Faktor (2FA / MFA)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (_mfaEnabled
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFF59E0B))
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _mfaEnabled ? '2FA AKTIF' : 'BELUM AKTIF',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: _mfaEnabled
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Lindungi akun Anda dengan kode 6 digit berbasis waktu (RFC 6238 TOTP) '
                      'yang terhubung ke Microsoft Authenticator, Google Authenticator, Authy, 1Password, atau Bitwarden.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: mutedColor,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Compatible Authenticator Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _AuthenticatorChip(label: 'Microsoft Authenticator'),
              _AuthenticatorChip(label: 'Google Authenticator'),
              _AuthenticatorChip(label: '1Password / Bitwarden'),
              _AuthenticatorChip(label: 'Authy / Apple Passwords'),
            ],
          ),

          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 20),

          if (!_mfaSupported)
            Text(
              _unsupportedReason ??
                  'Pengaturan 2FA tidak tersedia untuk jenis akun ini.',
              style: TextStyle(fontSize: 13, color: mutedColor),
            )
          else if (_mfaEnabled)
            _buildActiveMfaControls(isDark, mutedColor)
          else if (_pendingSetupData != null)
            _buildQrAndManualEnrollmentSection(isDark, isDesktop, mutedColor)
          else
            _buildStartSetupStep(isDark, mutedColor),
        ],
      ),
    );
  }

  Widget _buildActiveMfaControls(bool isDark, Color mutedColor) {
    final lowCodes = _recoveryCodesRemaining <= 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: (lowCodes
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF10B981))
                .withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: (lowCodes
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF10B981))
                  .withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                lowCodes
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline_rounded,
                color: lowCodes
                    ? const Color(0xFFD97706)
                    : const Color(0xFF10B981),
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sisa Kode Pemulihan Darurat: $_recoveryCodesRemaining dari 8 kode',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lowCodes
                          ? 'Kode cadangan Anda hampir habis! Segera buat ulang 8 kode baru.'
                          : 'Setiap login baru wajib memasukkan kode dari aplikasi Authenticator Anda'
                              '${_confirmedAt != null && _confirmedAt!.isNotEmpty ? ' (aktif sejak ${_confirmedAt!.split('T').first})' : ''}.',
                      style: TextStyle(fontSize: 12, color: mutedColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: _showRegenerateRecoveryDialog,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Buat Ulang Kode Pemulihan'),
            ),
            OutlinedButton.icon(
              onPressed: _showDisableMfaDialog,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.error,
                side: BorderSide(color: AppTheme.error.withValues(alpha: 0.5)),
              ),
              icon: const Icon(Icons.lock_open_rounded, size: 18),
              label: const Text('Nonaktifkan 2FA'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStartSetupStep(bool isDark, Color mutedColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Langkah 1: Konfirmasi Kata Sandi Akun',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 4),
        Text(
          'Untuk keamanan, masukkan kata sandi Anda saat ini sebelum menampilkan kode QR & kunci rahasia 2FA.',
          style: TextStyle(fontSize: 12.5, color: mutedColor),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: TextField(
            controller: _setupPasswordCtrl,
            obscureText: _obscureSetupPassword,
            onSubmitted: (_) => _startMfaSetup(),
            decoration: InputDecoration(
              labelText: 'Kata Sandi Saat Ini',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureSetupPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: () => setState(
                  () => _obscureSetupPassword = !_obscureSetupPassword,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          onPressed: _isInitiatingSetup ? null : _startMfaSetup,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: _isInitiatingSetup
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.qr_code_2_rounded, size: 20),
          label: const Text(
            'Tampilkan Kode QR & Kunci Manual',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildQrAndManualEnrollmentSection(
    bool isDark,
    bool isDesktop,
    Color mutedColor,
  ) {
    final otpauthUri = _pendingSetupData?['otpauth_uri']?.toString() ?? '';
    final rawSecret = _pendingSetupData?['secret']?.toString() ?? '';
    final formattedSecret =
        _pendingSetupData?['formatted_secret']?.toString() ?? rawSecret;
    final accountName =
        _pendingSetupData?['account']?.toString() ?? (_user?.email ?? '');
    final issuer = _pendingSetupData?['issuer']?.toString() ?? 'Kreavana';

    final qrPanel = Column(
      children: [
        TotpQrCodeWidget(data: otpauthUri, size: 216),
        const SizedBox(height: 8),
        Text(
          'Pindai dengan kamera aplikasi Authenticator',
          style: TextStyle(fontSize: 11.5, color: mutedColor),
          textAlign: TextAlign.center,
        ),
      ],
    );

    final manualKeyPanel = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.keyboard_alt_outlined, size: 18, color: Color(0xFF2563EB)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Atau Masukkan Kode Secara Manual (By Text)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Jika tidak dapat memindai QR, pilih menu "Masukkan kunci pengaturan / Enter a setup key" di Microsoft atau Google Authenticator:',
            style: TextStyle(fontSize: 12, color: mutedColor, height: 1.4),
          ),
          const SizedBox(height: 12),
          _buildManualKeyRow(
            label: 'Penyedia (Issuer)',
            value: issuer,
            mutedColor: mutedColor,
          ),
          const SizedBox(height: 8),
          _buildManualKeyRow(
            label: 'Nama Akun',
            value: accountName,
            mutedColor: mutedColor,
            onCopy: () => _copyText(accountName, 'Nama akun'),
          ),
          const SizedBox(height: 8),
          _buildManualKeyRow(
            label: 'Kunci Rahasia (Setup Key)',
            value: formattedSecret,
            monospace: true,
            mutedColor: mutedColor,
            onCopy: () => _copyText(rawSecret, 'Kunci rahasia 2FA'),
          ),
          const SizedBox(height: 8),
          _buildManualKeyRow(
            label: 'Jenis Kunci',
            value: 'Berbasis Waktu (TOTP · 6 Digit · 30 Detik)',
            mutedColor: mutedColor,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Langkah 2: Hubungkan ke Microsoft / Google Authenticator',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
        ),
        const SizedBox(height: 14),

        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              qrPanel,
              const SizedBox(width: 24),
              Expanded(child: manualKeyPanel),
            ],
          )
        else ...[
          Center(child: qrPanel),
          const SizedBox(height: 16),
          manualKeyPanel,
        ],

        const SizedBox(height: 22),
        const Text(
          'Langkah 3: Masukkan Kode Verifikasi 6 Digit',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
        ),
        const SizedBox(height: 4),
        Text(
          '2FA belum aktif sebelum Anda mengonfirmasi kode 6 digit yang muncul di aplikasi Authenticator.',
          style: TextStyle(fontSize: 12.5, color: mutedColor),
        ),
        const SizedBox(height: 12),

        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 210,
              child: TextField(
                controller: _confirmCodeCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onSubmitted: (_) => _confirmMfaSetup(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 6,
                  fontFamily: 'monospace',
                ),
                decoration: const InputDecoration(
                  hintText: '000000',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: _isConfirmingSetup ? null : _confirmMfaSetup,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isConfirmingSetup
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 19),
              label: const Text(
                'Verifikasi & Aktifkan 2FA',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: _isConfirmingSetup
                  ? null
                  : () => setState(() {
                        _pendingSetupData = null;
                        _confirmCodeCtrl.clear();
                      }),
              child: const Text('Batalkan'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildManualKeyRow({
    required String label,
    required String value,
    required Color mutedColor,
    bool monospace = false,
    VoidCallback? onCopy,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: mutedColor),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                style: TextStyle(
                  fontSize: monospace ? 13.5 : 12.5,
                  fontWeight: monospace ? FontWeight.w800 : FontWeight.w600,
                  fontFamily: monospace ? 'monospace' : null,
                  letterSpacing: monospace ? 1.1 : 0,
                ),
              ),
            ],
          ),
        ),
        if (onCopy != null)
          IconButton(
            tooltip: 'Salin',
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 17),
          ),
      ],
    );
  }

  Widget _buildRecoveryCodesVaultCard(bool isDark) {
    final codes = _freshRecoveryCodes ?? const <String>[];
    final joined = codes.join('\n');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1B2E) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.key_rounded, color: Color(0xFFD97706), size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Simpan 8 Kode Pemulihan Darurat Anda (Hanya Ditampilkan Sekali)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Jika HP Anda hilang atau terhapus, Anda dapat memakai salah satu kode di bawah ini untuk masuk ke akun. '
            'Setiap kode hanya berlaku satu kali dan disimpan dalam bentuk hash terenkripsi di server.',
            style: TextStyle(fontSize: 12.5, height: 1.45),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: codes
                .map(
                  (code) => Container(
                    width: 145,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: SelectableText(
                      code,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: () => _copyText(joined, '8 kode pemulihan darurat'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.copy_all_rounded, size: 18),
                label: const Text('Salin Semua Kode'),
              ),
              OutlinedButton(
                onPressed: () => setState(() => _freshRecoveryCodes = null),
                child: const Text('Saya Sudah Menyimpan Kode Ini'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChangePasswordCard(bool isDark) {
    final cardColor = isDark ? AppTheme.cardDark : Colors.white;
    final borderColor =
        isDark ? AppTheme.inputBorder : AppTheme.inputBorderLight;
    final mutedColor = isDark ? AppTheme.textMuted : AppTheme.textMutedLight;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: isDark ? null : AppTheme.cardShadowLight,
      ),
      child: Form(
        key: _pwdFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.password_rounded, color: AppTheme.primaryPurple),
                SizedBox(width: 10),
                Text(
                  'Ubah Kata Sandi Akun',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Gunakan kombinasi kata sandi unik minimal 8 karakter untuk keamanan berlapis bersama 2FA.',
              style: TextStyle(fontSize: 12.5, color: mutedColor),
            ),
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  TextFormField(
                    controller: _currentPwdCtrl,
                    obscureText: _obscureCurrentPwd,
                    decoration: InputDecoration(
                      labelText: 'Kata Sandi Saat Ini',
                      prefixIcon: const Icon(Icons.lock_outline, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureCurrentPwd
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                        ),
                        onPressed: () => setState(
                          () => _obscureCurrentPwd = !_obscureCurrentPwd,
                        ),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Kata sandi saat ini wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _newPwdCtrl,
                    obscureText: _obscureNewPwd,
                    decoration: InputDecoration(
                      labelText: 'Kata Sandi Baru (Minimal 8 Karakter)',
                      prefixIcon: const Icon(Icons.enhanced_encryption_outlined, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNewPwd
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                        ),
                        onPressed: () =>
                            setState(() => _obscureNewPwd = !_obscureNewPwd),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.length < 8) {
                        return 'Kata sandi baru minimal 8 karakter';
                      }
                      if (v == _currentPwdCtrl.text) {
                        return 'Kata sandi baru harus berbeda dari kata sandi lama';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirmPwdCtrl,
                    obscureText: _obscureConfirmPwd,
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi Kata Sandi Baru',
                      prefixIcon: const Icon(Icons.check_circle_outline, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPwd
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                        ),
                        onPressed: () => setState(
                          () => _obscureConfirmPwd = !_obscureConfirmPwd,
                        ),
                      ),
                    ),
                    validator: (v) => v != _newPwdCtrl.text
                        ? 'Konfirmasi kata sandi tidak cocok'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _isSavingPassword ? null : _handleChangePassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isSavingPassword
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: const Text(
                'Simpan Kata Sandi Baru',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthenticatorChip extends StatelessWidget {
  final String label;

  const _AuthenticatorChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 13,
            color: Color(0xFF2563EB),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
