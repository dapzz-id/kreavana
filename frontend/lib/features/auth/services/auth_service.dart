import 'dart:async';
import 'dart:convert';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../models/user_model.dart';
import '../../../services/api_service.dart';
import '../../../services/auth_session_state.dart';
import '../../../services/secure_storage_service.dart';
import '../../../services/realtime_service.dart';
import '../../../services/fcm_service.dart';
import '../../../services/encryption_service.dart';
import '../../../services/sidebar_scroll_manager.dart';
import '../../../services/presence_service.dart';
import '../../../services/multi_account_service.dart';
import '../../../services/user_store.dart';

class AuthService {
  /// Register user baru
  static Future<Map<String, dynamic>> register({
    required String name,
    required String username,
    required String email,
    required String password,
    String? referralCode,
    String? institutionCode,
    String? turnstileToken,
  }) async {
    final normalizedReferral = referralCode?.trim().toUpperCase();
    final normalizedInstitution = institutionCode?.trim().toUpperCase();
    final result = await ApiService.post('auth/register', {
      'name': name,
      'username': username,
      'email': email,
      'password': password,
      if (normalizedReferral != null && normalizedReferral.isNotEmpty)
        'referral_code': normalizedReferral,
      if (normalizedInstitution != null && normalizedInstitution.isNotEmpty)
        'institution_code': normalizedInstitution,
      if (turnstileToken != null && turnstileToken.trim().isNotEmpty)
        'cf_turnstile_token': turnstileToken.trim(),
    });
    return result;
  }

  /// Cek nama publik instansi/institusi berdasarkan kode (opsional saat register)
  static Future<Map<String, dynamic>> lookupInstitutionCode(String code) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      return {'status': false, 'message': 'Kode instansi/institusi kosong.'};
    }
    return await ApiService.get(
      'auth/institution-code/lookup?code=${Uri.encodeQueryComponent(normalized)}',
    );
  }

  /// Login dan simpan session (mendukung mode multi-account max 2 akun)
  static Future<Map<String, dynamic>> login({
    required String usernameOrEmail,
    required String password,
    String? turnstileToken,
    bool isAddAccount = false,
  }) async {
    await MultiAccountService.instance.initialize();

    final result = await ApiService.post('auth/login', {
      'email': usernameOrEmail,
      'password': password,
      if (turnstileToken != null && turnstileToken.trim().isNotEmpty)
        'cf_turnstile_token': turnstileToken.trim(),
    });

    if (result['status'] == true && result['data'] != null) {
      final data = result['data'];
      if (result['requires_2fa'] == true ||
          (data is Map && data['requires_2fa'] == true)) {
        return {
          'success': false,
          'requires_2fa': true,
          'mfa_token': data['mfa_token']?.toString() ?? '',
          'masked_email': data['masked_email']?.toString() ?? '',
          'expires_in': data['expires_in'] ?? 300,
          'is_add_account': isAddAccount,
          'message': result['message'] ??
              'Masukkan kode 6 digit dari aplikasi Authenticator Anda.',
        };
      }

      final accessToken = data['access_token'];
      final refreshToken = data['refresh_token']; // Parse from JSON

      if (accessToken is! String || accessToken.isEmpty) {
        return {'success': false, 'message': 'Login gagal.'};
      }

      Map<String, dynamic>? userDataToSave;

      if (data['user'] is Map<String, dynamic>) {
        userDataToSave = Map<String, dynamic>.from(data['user'] as Map);
      }

      // Cek batas maksimal 2 akun SEBELUM menimpa token aktif apabila userData sudah tersedia
      if (userDataToSave != null) {
        final candidateId = userDataToSave['id']?.toString() ?? '';
        if (isAddAccount &&
            MultiAccountService.instance.isFull &&
            !MultiAccountService.instance.containsUser(candidateId)) {
          return {
            'success': false,
            'message':
                'Maksimal ${MultiAccountService.maxAccounts} akun dapat login bersamaan. Keluar dari salah satu akun terlebih dahulu.',
          };
        }
      }

      // If user data was not in login response, fallback to profile/identity
      if (userDataToSave == null) {
        await saveTokens(access: accessToken, refresh: refreshToken?.toString());
        final profileResult = await ApiService.get('profile/identity');
        if (profileResult['status'] == true && profileResult['data'] != null) {
          final pData = profileResult['data'] is Map<String, dynamic>
              ? Map<String, dynamic>.from(profileResult['data'] as Map)
              : null;
          if (pData != null) {
            userDataToSave = pData;
          }
        }
      }

      if (userDataToSave != null) {
        final user = UserModel.fromJson(userDataToSave);
        final saved = await MultiAccountService.instance.saveAuthenticatedAccount(
          user: user,
          rawUserData: userDataToSave,
          accessToken: accessToken,
          refreshToken: refreshToken?.toString(),
          activate: true,
        );

        if (!saved.success) {
          return {
            'success': false,
            'message': saved.message ?? 'Gagal menyimpan sesi akun.',
          };
        }

        // Run non-critical background services after first frame without blocking UI
        _schedulePostLoginBackgroundInit(user, accessToken);

        return {
          'success': true,
          'message': result['message'] ?? 'Login berhasil.',
          'user': user,
        };
      }

      return {
        'success': false,
        'message': 'Login berhasil, tetapi profil pengguna gagal dimuat.',
      };
    }

    return result;
  }

  /// Logout akun aktif (otomatis beralih ke akun ke-2 jika masih ada sesi tersimpan)
  static Future<AccountLogoutResult> logout() async {
    await MultiAccountService.instance.initialize();
    final activeId =
        MultiAccountService.instance.activeUserId ?? currentUserNotifier.value?.id;
    if (activeId != null &&
        activeId.isNotEmpty &&
        MultiAccountService.instance.containsUser(activeId)) {
      return await MultiAccountService.instance.logoutAccount(activeId);
    }

    try {
      await ApiService.post('auth/logout', {});
    } finally {
      PresenceService.stop();
      RealtimeService().dispose();
      SidebarScrollManager.reset();
      await clearSession();
    }
    return const AccountLogoutResult(
      switchedToAnotherAccount: false,
      activeUser: null,
      loggedOutCompletely: true,
    );
  }

  static Future<void> saveTokens({
    required String access,
    String? refresh,
  }) async {
    final secureStorage = SecureStorageService();
    await secureStorage.saveToken(access);
    if (refresh != null && refresh.isNotEmpty) {
      await secureStorage.saveRefreshToken(refresh);
    }
  }

  // Save user data locally
  static Future<void> saveUserData(Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(userData));
  }

  // Get local user data
  static Future<Map<String, dynamic>?> getLocalUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('user_data');
    if (data != null) {
      return jsonDecode(data);
    }
    return null;
  }

  static void _schedulePostLoginBackgroundInit(
    UserModel user,
    String accessToken,
  ) {
    void trigger() {
      Future.microtask(() {
        try {
          RealtimeService().init(user.id ?? '', accessToken);
          FCMService().init();
        } catch (_) {}
      });
      // Defer E2EE key initialization slightly after dashboard frame paints so navigation is instant
      Future.delayed(const Duration(milliseconds: 600), () {
        unawaited(EncryptionService().initializeKeys(userScope: user.id));
      });
    }

    try {
      SchedulerBinding.instance.addPostFrameCallback((_) => trigger());
    } catch (_) {
      trigger();
    }
  }

  // Clear session
  static Future<void> clearSession() async {
    authSignedOutNotifier.value = true;
    EncryptionService().clearMemoryCaches();
    final secureStorage = SecureStorageService();
    await secureStorage.clearTokens();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
  }

  /// Cek apakah sudah login
  static Future<bool> isLoggedIn() async {
    final secureStorage = SecureStorageService();
    final token = await secureStorage.getToken();
    return token != null && token.isNotEmpty;
  }

  /// Ambil user data lokal
  static Future<UserModel?> getCurrentUser() async {
    final data = await getLocalUserData();
    if (data != null) {
      return UserModel.fromJson(data);
    }
    return null;
  }

  /// Update user data lokal setelah perubahan
  static Future<void> updateLocalUser(UserModel user) async {
    await saveUserData(user.toJson());
    await MultiAccountService.instance.syncUserProfile(user);
  }

  /// Ubah kata sandi user yang sedang login
  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    return ApiService.post('auth/user/change-password', {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
  }

  /// Tetapkan kata sandi awal untuk user baru dari social login
  static Future<Map<String, dynamic>> setInitialPassword({
    required String newPassword,
  }) async {
    return ApiService.post('auth/user/set-initial-password', {
      'password': newPassword,
    });
  }

  /// Social Login (Google, Apple, etc.)
  /// Backend harus punya endpoint POST /auth/social
  static Future<Map<String, dynamic>> socialLogin({
    required String provider,
    required String idToken,
    String? accessToken,
    String? email,
    String? name,
    String? photoUrl,
    bool isAddAccount = false,
  }) async {
    await MultiAccountService.instance.initialize();

    final result = await ApiService.post('auth/social', {
      'provider': provider,
      'id_token': idToken,
      'access_token': accessToken,
      'email': email,
      'name': name,
      'photo_url': photoUrl,
    });

    if (result['status'] == true && result['data'] != null) {
      final data = result['data'];
      if (result['requires_2fa'] == true ||
          (data is Map && data['requires_2fa'] == true)) {
        return {
          'success': false,
          'requires_2fa': true,
          'mfa_token': data['mfa_token']?.toString() ?? '',
          'masked_email': data['masked_email']?.toString() ?? '',
          'expires_in': data['expires_in'] ?? 300,
          'is_add_account': isAddAccount,
          'message': result['message'] ??
              'Masukkan kode 6 digit dari aplikasi Authenticator Anda.',
        };
      }

      final token = data['access_token'];
      final refreshToken =
          data['refresh_token']; // Extract refresh token for social login
      final bool isNewUser = data['is_new_user'] == true;

      if (token is! String || token.isEmpty) {
        return {'success': false, 'message': 'Login gagal.'};
      }

      // Use user payload from social login response directly to avoid extra blocking HTTP round-trip
      Map<String, dynamic>? userDataToSave;
      if (data['user'] is Map<String, dynamic>) {
        userDataToSave = Map<String, dynamic>.from(data['user'] as Map);
      }

      if (userDataToSave != null) {
        final candidateId = userDataToSave['id']?.toString() ?? '';
        if (isAddAccount &&
            MultiAccountService.instance.isFull &&
            !MultiAccountService.instance.containsUser(candidateId)) {
          return {
            'success': false,
            'message':
                'Maksimal ${MultiAccountService.maxAccounts} akun dapat login bersamaan. Keluar dari salah satu akun terlebih dahulu.',
          };
        }
      }

      if (userDataToSave == null) {
        await saveTokens(access: token, refresh: refreshToken?.toString());
        final profileResult = await ApiService.get('profile/identity');
        if (profileResult['status'] == true && profileResult['data'] != null) {
          userDataToSave = profileResult['data'] is Map<String, dynamic>
              ? Map<String, dynamic>.from(profileResult['data'] as Map)
              : null;
        }
      }

      if (userDataToSave == null) {
        final meResult = await ApiService.get('auth/me');
        final meData = meResult['data'];
        if (meResult['status'] == true && meData is Map<String, dynamic>) {
          final user = meData['user'];
          if (user is Map<String, dynamic>) {
            userDataToSave = Map<String, dynamic>.from(user);
          }
        }
      }

      if (userDataToSave != null) {
        final user = UserModel.fromJson(userDataToSave);
        final saved = await MultiAccountService.instance.saveAuthenticatedAccount(
          user: user,
          rawUserData: userDataToSave,
          accessToken: token,
          refreshToken: refreshToken?.toString(),
          activate: true,
        );

        if (!saved.success) {
          return {
            'success': false,
            'message': saved.message ?? 'Gagal menyimpan sesi akun.',
          };
        }

        _schedulePostLoginBackgroundInit(user, token);

        return {
          'success': true,
          'message': 'Login berhasil dengan $provider.',
          'user': user,
          'is_new_user': isNewUser,
        };
      }

      return {
        'success': false,
        'message': 'Login berhasil, tetapi profil gagal dimuat.',
      };
    }

    return {
      'success': false,
      'message': result['message'] ?? 'Login dengan $provider gagal.',
    };
  }

  /// Verifikasi email dengan kode OTP
  static Future<Map<String, dynamic>> verifyEmail({
    required String email,
    required String code,
  }) async {
    return ApiService.post('auth/verify-email', {'email': email, 'code': code});
  }

  /// Kirim ulang kode verifikasi email
  static Future<Map<String, dynamic>> resendVerificationCode({
    required String email,
  }) async {
    return ApiService.post('auth/resend-verification', {'email': email});
  }

  /// Lupa kata sandi (kirim kode OTP 6 digit ke email)
  static Future<Map<String, dynamic>> forgotPassword({
    required String email,
    String? turnstileToken,
  }) async {
    return ApiService.post('auth/forgot-password', {
      'email': email.trim(),
      if (turnstileToken != null && turnstileToken.trim().isNotEmpty)
        'cf_turnstile_token': turnstileToken.trim(),
    });
  }

  /// Konfirmasi reset kata sandi dengan kode OTP 6 digit & kata sandi baru
  static Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    return ApiService.post('auth/reset-password', {
      'email': email.trim(),
      'code': code.trim(),
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
  }

  /// Verifikasi challenge login 2FA / MFA (kode 6 digit TOTP atau Kode Pemulihan Darurat)
  static Future<Map<String, dynamic>> verifyMfaLogin({
    required String mfaToken,
    required String code,
    bool isAddAccount = false,
  }) async {
    await MultiAccountService.instance.initialize();

    final result = await ApiService.post('auth/mfa/verify', {
      'mfa_token': mfaToken,
      'code': code.trim(),
    });

    if (result['status'] == true && result['data'] != null) {
      final data = result['data'];
      final accessToken = data['access_token'];
      final refreshToken = data['refresh_token'];

      if (accessToken is! String || accessToken.isEmpty) {
        return {'success': false, 'message': 'Verifikasi 2FA gagal.'};
      }

      Map<String, dynamic>? userDataToSave;
      if (data['user'] is Map<String, dynamic>) {
        userDataToSave = Map<String, dynamic>.from(data['user'] as Map);
      }

      if (userDataToSave != null) {
        final candidateId = userDataToSave['id']?.toString() ?? '';
        if (isAddAccount &&
            MultiAccountService.instance.isFull &&
            !MultiAccountService.instance.containsUser(candidateId)) {
          return {
            'success': false,
            'message':
                'Maksimal ${MultiAccountService.maxAccounts} akun dapat login bersamaan. Keluar dari salah satu akun terlebih dahulu.',
          };
        }
      }

      if (userDataToSave == null) {
        await saveTokens(access: accessToken, refresh: refreshToken?.toString());
        final profileResult = await ApiService.get('profile/identity');
        if (profileResult['status'] == true && profileResult['data'] != null) {
          final pData = profileResult['data'] is Map<String, dynamic>
              ? Map<String, dynamic>.from(profileResult['data'] as Map)
              : null;
          if (pData != null) {
            userDataToSave = pData;
          }
        }
      }

      if (userDataToSave != null) {
        userDataToSave['two_factor_enabled'] = true;
        final user = UserModel.fromJson(userDataToSave);
        final saved = await MultiAccountService.instance.saveAuthenticatedAccount(
          user: user,
          rawUserData: userDataToSave,
          accessToken: accessToken,
          refreshToken: refreshToken?.toString(),
          activate: true,
        );

        if (!saved.success) {
          return {
            'success': false,
            'message': saved.message ?? 'Gagal menyimpan sesi akun.',
          };
        }

        _schedulePostLoginBackgroundInit(user, accessToken);

        return {
          'success': true,
          'message': result['message'] ?? 'Verifikasi 2FA berhasil.',
          'user': user,
          'used_recovery_code': data['used_recovery_code'] == true,
          'recovery_codes_remaining': data['recovery_codes_remaining'] ?? 0,
          'is_new_user': data['is_new_user'] == true,
        };
      }

      return {
        'success': false,
        'message': 'Verifikasi 2FA berhasil, tetapi profil gagal dimuat.',
      };
    }

    return result;
  }

  /// Ambil status 2FA / MFA aktual dari database IAM
  static Future<Map<String, dynamic>> getMfaStatus() async {
    return ApiService.get('auth/mfa/status');
  }

  /// Mulai setup TOTP 2FA (menghasilkan otpauth:// URI & kunci Base32 manual)
  static Future<Map<String, dynamic>> setupMfa({
    required String currentPassword,
  }) async {
    return ApiService.post('auth/mfa/setup', {
      'current_password': currentPassword,
    });
  }

  /// Konfirmasi kode 6 digit Authenticator untuk mengaktifkan 2FA & mendapatkan 8 kode pemulihan
  static Future<Map<String, dynamic>> confirmMfa({
    required String code,
  }) async {
    return ApiService.post('auth/mfa/confirm', {
      'code': code.trim(),
    });
  }

  /// Nonaktifkan 2FA (wajib kata sandi saat ini + kode TOTP / kode pemulihan)
  static Future<Map<String, dynamic>> disableMfa({
    required String currentPassword,
    required String code,
  }) async {
    return ApiService.post('auth/mfa/disable', {
      'current_password': currentPassword,
      'code': code.trim(),
    });
  }

  /// Buat ulang 8 kode pemulihan darurat (wajib kata sandi saat ini + kode 6 digit TOTP)
  static Future<Map<String, dynamic>> regenerateMfaRecoveryCodes({
    required String currentPassword,
    required String code,
  }) async {
    return ApiService.post('auth/mfa/recovery-codes', {
      'current_password': currentPassword,
      'code': code.trim(),
    });
  }
}
