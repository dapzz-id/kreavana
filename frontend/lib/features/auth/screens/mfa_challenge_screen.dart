import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../services/app_router.dart';
import '../../../services/call_service.dart';
import '../../../services/push_notification_service.dart';
import '../../../services/user_store.dart';
import '../../../utils/app_errors.dart';
import '../../../widgets/app_sweet_alert.dart';
import '../services/auth_service.dart';

class MfaChallengeScreen extends StatefulWidget {
  final String mfaToken;
  final String maskedEmail;
  final int expiresInSeconds;
  final bool isAddAccount;

  const MfaChallengeScreen({
    super.key,
    required this.mfaToken,
    this.maskedEmail = '',
    this.expiresInSeconds = 300,
    this.isAddAccount = false,
  });

  @override
  State<MfaChallengeScreen> createState() => _MfaChallengeScreenState();
}

class _MfaChallengeScreenState extends State<MfaChallengeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _focusNode = FocusNode();

  bool _useRecoveryCode = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  late int _secondsRemaining;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _secondsRemaining = widget.expiresInSeconds.clamp(10, 600);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        setState(() => _secondsRemaining = 0);
        timer.cancel();
      } else {
        setState(() => _secondsRemaining--);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String get _formattedTimer {
    final m = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleMode() {
    setState(() {
      _useRecoveryCode = !_useRecoveryCode;
      _errorMessage = null;
      _codeController.clear();
    });
    _focusNode.requestFocus();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (_secondsRemaining <= 0) {
      setState(() {
        _errorMessage =
            'Sesi verifikasi 2FA telah habis. Silakan login kembali.';
      });
      return;
    }

    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final rawInput = _codeController.text.trim();
    final normalizedCode = _useRecoveryCode
        ? rawInput.toUpperCase()
        : rawInput.replaceAll(RegExp(r'\s+|-'), '');

    final result = await AuthService.verifyMfaLogin(
      mfaToken: widget.mfaToken,
      code: normalizedCode,
      isAddAccount: widget.isAddAccount,
    );

    if (!mounted) return;

    if (result['success'] == true) {
      final loggedUser = result['user'];
      currentUserNotifier.value = loggedUser;
      final usedRecovery = result['used_recovery_code'] == true;
      final remaining = result['recovery_codes_remaining'] ?? 0;

      Future.microtask(() {
        try {
          CallService().initPusher();
          PushNotificationService.initialize();
        } catch (_) {}
      });

      if (usedRecovery && mounted) {
        AppSweetAlert.warning(
          context,
          'Anda baru saja masuk menggunakan kode pemulihan darurat. '
          'Sisa kode pemulihan aktif: $remaining. '
          'Segera perbarui kode cadangan di Pengaturan > Keamanan.',
          title: 'Kode Pemulihan Digunakan',
        );
      }

      if (mounted) {
        context.go(
          loggedUser?.isAdmin == true
              ? AppRoutes.adminDashboard
              : AppRoutes.beranda,
        );
      }
      return;
    }

    setState(() {
      _isSubmitting = false;
      _errorMessage = AppErrors.messageFromResult(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final fieldBorderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final fieldFillColor =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final isExpired = _secondsRemaining <= 0;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B0F19) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.cardDark : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? AppTheme.inputBorder : const Color(0xFFE2E8F0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header Icon + Timer Pill
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.gpp_good_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (isExpired
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFF2563EB))
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 14,
                                color: isExpired
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isExpired ? 'Kedaluwarsa' : _formattedTimer,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isExpired
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    Text(
                      _useRecoveryCode
                          ? 'Kode Pemulihan Darurat'
                          : 'Verifikasi Dua Faktor (2FA)',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _useRecoveryCode
                          ? 'Masukkan salah satu kode pemulihan 8 karakter (contoh: ABCD-EFGH) yang Anda simpan saat mengaktifkan 2FA.'
                          : 'Buka Microsoft Authenticator, Google Authenticator, atau aplikasi TOTP Anda${widget.maskedEmail.isNotEmpty ? ' untuk akun ${widget.maskedEmail}' : ''}, lalu masukkan kode 6 digit.',
                      style: TextStyle(
                        fontSize: 13,
                        color: subtitleColor,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                const Color(0xFFEF4444).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: Color(0xFFEF4444),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFEF4444),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    Text(
                      _useRecoveryCode
                          ? 'Kode Pemulihan (8 Karakter) *'
                          : 'Kode Authenticator 6 Digit *',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 8),

                    TextFormField(
                      controller: _codeController,
                      focusNode: _focusNode,
                      enabled: !_isSubmitting && !isExpired,
                      keyboardType: _useRecoveryCode
                          ? TextInputType.visiblePassword
                          : TextInputType.number,
                      textCapitalization: _useRecoveryCode
                          ? TextCapitalization.characters
                          : TextCapitalization.none,
                      textAlign: TextAlign.center,
                      inputFormatters: _useRecoveryCode
                          ? [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9\-]'),
                              ),
                              LengthLimitingTextInputFormatter(9),
                            ]
                          : [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                      style: TextStyle(
                        fontSize: _useRecoveryCode ? 18 : 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: _useRecoveryCode ? 3 : 8,
                        fontFamily: 'monospace',
                        color: titleColor,
                      ),
                      onChanged: (val) {
                        if (!_useRecoveryCode && val.length == 6) {
                          _handleSubmit();
                        }
                      },
                      onFieldSubmitted: (_) => _handleSubmit(),
                      decoration: InputDecoration(
                        hintText: _useRecoveryCode ? 'XXXX-XXXX' : '000000',
                        hintStyle: TextStyle(
                          fontSize: _useRecoveryCode ? 16 : 20,
                          letterSpacing: _useRecoveryCode ? 3 : 8,
                          color: subtitleColor.withValues(alpha: 0.45),
                        ),
                        filled: true,
                        fillColor: fieldFillColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: fieldBorderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: fieldBorderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF2563EB),
                            width: 1.6,
                          ),
                        ),
                      ),
                      validator: (v) {
                        final cleaned = (v ?? '').trim();
                        if (cleaned.isEmpty) {
                          return _useRecoveryCode
                              ? 'Masukkan kode pemulihan darurat'
                              : 'Masukkan kode 6 digit dari Authenticator';
                        }
                        if (_useRecoveryCode) {
                          final alnum = cleaned.replaceAll('-', '');
                          if (alnum.length != 8) {
                            return 'Kode pemulihan harus 8 karakter (XXXX-XXXX)';
                          }
                        } else if (cleaned.length != 6) {
                          return 'Kode Authenticator harus 6 digit angka';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed:
                            (_isSubmitting || isExpired) ? null : _handleSubmit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Verifikasi & Masuk',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    Center(
                      child: TextButton.icon(
                        onPressed: _isSubmitting ? null : _toggleMode,
                        icon: Icon(
                          _useRecoveryCode
                              ? Icons.phonelink_lock_rounded
                              : Icons.key_rounded,
                          size: 16,
                        ),
                        label: Text(
                          _useRecoveryCode
                              ? 'Gunakan kode 6 digit aplikasi Authenticator'
                              : 'Gunakan kode pemulihan darurat',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const Divider(height: 22),

                    Center(
                      child: TextButton.icon(
                        onPressed: _isSubmitting
                            ? null
                            : () => context.go(AppRoutes.login),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text(
                          'Kembali ke Halaman Login',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
