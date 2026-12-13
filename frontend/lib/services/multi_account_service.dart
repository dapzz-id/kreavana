import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import 'auth_session_state.dart';
import 'badge_service.dart';
import 'call_service.dart';
import 'dio_client.dart';
import 'encryption_service.dart';
import 'fcm_service.dart';
import 'presence_service.dart';
import 'push_notification_service.dart';
import 'realtime_service.dart';
import 'secure_storage_service.dart';
import 'sidebar_scroll_manager.dart';
import 'user_store.dart';

/// Metadata akun tersimpan untuk sistem Multi-Account (maksimal 2 akun).
/// Token akses & refresh TIDAK pernah disimpan di class ini atau di SharedPreferences;
/// keduanya disimpan secara terpisah dan terenkripsi di [SecureStorageService].
class SavedAccount {
  final String userId;
  final UserModel user;
  final DateTime savedAt;

  const SavedAccount({
    required this.userId,
    required this.user,
    required this.savedAt,
  });

  SavedAccount copyWith({
    UserModel? user,
    DateTime? savedAt,
  }) {
    return SavedAccount(
      userId: userId,
      user: user ?? this.user,
      savedAt: savedAt ?? this.savedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'user': user.toJson(),
        'saved_at': savedAt.toIso8601String(),
      };

  factory SavedAccount.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : <String, dynamic>{};
    final user = UserModel.fromJson(userMap);
    final rawId = json['user_id']?.toString() ?? user.id ?? '';
    return SavedAccount(
      userId: rawId,
      user: user,
      savedAt: DateTime.tryParse(json['saved_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class AccountSwitchResult {
  final bool success;
  final UserModel? user;
  final String? message;
  final bool removedInvalidAccount;

  const AccountSwitchResult({
    required this.success,
    this.user,
    this.message,
    this.removedInvalidAccount = false,
  });
}

class AccountLogoutResult {
  final bool switchedToAnotherAccount;
  final UserModel? activeUser;
  final bool loggedOutCompletely;
  final String? message;

  const AccountLogoutResult({
    required this.switchedToAnotherAccount,
    this.activeUser,
    required this.loggedOutCompletely,
    this.message,
  });
}

typedef RemoteLogoutCallback = Future<void> Function(
  String accessToken,
  String? refreshToken,
);

typedef RemoteProfileVerifyCallback = Future<({
  bool valid,
  bool isAuthFailure,
  Map<String, dynamic>? userData,
  String? message,
})> Function();

typedef IsolatedSessionVerifyCallback = Future<({
  bool valid,
  bool isAuthFailure,
  Map<String, dynamic>? userData,
  String? accessToken,
  String? refreshToken,
  String? message,
})> Function(String accessToken, String? refreshToken);

/// Pengelola sesi Multi-Account (gaya ChatGPT, maksimal 2 akun aktif).
///
/// Keamanan (OWASP MASVS-STORAGE & A01):
/// - Maksimal [maxAccounts] = 2 akun. Untuk menambah akun baru saat slot penuh,
///   salah satu akun wajib di-logout terlebih dahulu.
/// - Access token & refresh token setiap akun disimpan eksklusif di [SecureStorageService].
/// - Pergantian akun membersihkan seluruh state memori (Realtime, Presence, E2EE cache,
///   Badge, SidebarScroll) dan memverifikasi ulang sesi secara live ke backend (Fail-Closed).
class MultiAccountService extends ChangeNotifier {
  static const int maxAccounts = 2;
  static const String _prefsProfilesKey = 'multi_account_profiles_v1';
  static const String _prefsActiveUserIdKey = 'multi_account_active_user_id_v1';

  static final MultiAccountService instance = MultiAccountService._internal();
  factory MultiAccountService() => instance;

  MultiAccountService._internal();

  SecureStorageService _secureStorage = SecureStorageService();
  RemoteLogoutCallback? _remoteLogoutOverride;
  RemoteProfileVerifyCallback? _remoteProfileVerifyOverride;
  IsolatedSessionVerifyCallback? _isolatedSessionVerifyOverride;
  bool _skipBackgroundServices = false;

  final List<SavedAccount> _accounts = [];
  String? _activeUserId;
  bool _initialized = false;
  bool _isBusy = false;

  List<SavedAccount> get accounts => List.unmodifiable(_accounts);
  String? get activeUserId => _activeUserId;
  int get accountCount => _accounts.length;
  bool get canAddAccount => _accounts.length < maxAccounts;
  bool get isFull => _accounts.length >= maxAccounts;
  bool get isBusy => _isBusy;

  bool containsUser(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    return _accounts.any((a) => a.userId == userId);
  }

  SavedAccount? get activeAccount {
    if (_activeUserId == null) return null;
    for (final acc in _accounts) {
      if (acc.userId == _activeUserId) return acc;
    }
    return null;
  }

  /// Konfigurasi dependensi khusus untuk unit testing.
  @visibleForTesting
  void configureForTesting({
    SecureStorageService? secureStorage,
    RemoteLogoutCallback? remoteLogout,
    RemoteProfileVerifyCallback? remoteProfileVerify,
    IsolatedSessionVerifyCallback? isolatedSessionVerify,
    bool skipBackgroundServices = true,
  }) {
    if (secureStorage != null) _secureStorage = secureStorage;
    _remoteLogoutOverride = remoteLogout;
    _remoteProfileVerifyOverride = remoteProfileVerify;
    _isolatedSessionVerifyOverride = isolatedSessionVerify;
    _skipBackgroundServices = skipBackgroundServices;
    _accounts.clear();
    _activeUserId = null;
    _initialized = false;
    _isBusy = false;
  }

  /// Muat ulang daftar akun tersimpan saat aplikasi dimulai dan migrasi otomatis
  /// sesi single-account lama ke slot pertama.
  Future<void> initialize() async {
    if (_initialized) return;

    final prefs = await SharedPreferences.getInstance();
    final tokenVault = await _readTokenVault();
    final rawProfiles = prefs.getString(_prefsProfilesKey);

    _accounts.clear();
    if (rawProfiles != null && rawProfiles.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawProfiles);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final acc = SavedAccount.fromJson(
                Map<String, dynamic>.from(item),
              );
              final hasTokens = tokenVault[acc.userId] is Map &&
                  ((tokenVault[acc.userId]['access_token']?.toString() ?? '')
                      .isNotEmpty);
              if (acc.userId.isNotEmpty &&
                  hasTokens &&
                  !_accounts.any((e) => e.userId == acc.userId) &&
                  _accounts.length < maxAccounts) {
                _accounts.add(acc);
              }
            }
          }
        }
      } catch (_) {
        _accounts.clear();
      }
    }

    // Sinkronisasi sesi aktif (termasuk migrasi sesi single-account eksisting)
    final activeToken = await _secureStorage.getToken();
    final activeRefresh = await _secureStorage.getRefreshToken();
    final rawUserData = prefs.getString('user_data');

    if (activeToken != null &&
        activeToken.isNotEmpty &&
        rawUserData != null &&
        rawUserData.isNotEmpty) {
      try {
        final userMap = Map<String, dynamic>.from(jsonDecode(rawUserData));
        final activeUser = UserModel.fromJson(userMap);
        final activeId = activeUser.id ?? '';
        if (activeId.isNotEmpty) {
          final existingIdx = _accounts.indexWhere((a) => a.userId == activeId);
          if (existingIdx >= 0) {
            _accounts[existingIdx] = _accounts[existingIdx].copyWith(
              user: activeUser,
            );
          } else if (_accounts.length < maxAccounts) {
            _accounts.insert(
              0,
              SavedAccount(
                userId: activeId,
                user: activeUser,
                savedAt: DateTime.now(),
              ),
            );
          }
          tokenVault[activeId] = {
            'access_token': activeToken,
            if (activeRefresh != null && activeRefresh.isNotEmpty)
              'refresh_token': activeRefresh,
          };
          _activeUserId = activeId;
          await _writeTokenVault(tokenVault);
          await _persistProfiles(prefs);
        }
      } catch (_) {}
    } else {
      final savedActiveId = prefs.getString(_prefsActiveUserIdKey);
      if (savedActiveId != null && containsUser(savedActiveId)) {
        _activeUserId = savedActiveId;
      } else if (_accounts.isNotEmpty) {
        _activeUserId = _accounts.first.userId;
      } else {
        _activeUserId = null;
      }
    }

    _initialized = true;
    notifyListeners();
  }

  /// Simpan akun yang baru saja terautentikasi (login / social login / MFA).
  /// Menolak penambahan akun baru ke-3 jika sudah ada 2 akun aktif tersimpan.
  Future<({bool success, String? message})> saveAuthenticatedAccount({
    required UserModel user,
    required Map<String, dynamic> rawUserData,
    required String accessToken,
    String? refreshToken,
    bool activate = true,
  }) async {
    await initialize();

    final userId = user.id ?? '';
    if (userId.isEmpty) {
      return (success: false, message: 'ID pengguna tidak valid.');
    }

    final existingIdx = _accounts.indexWhere((a) => a.userId == userId);
    if (existingIdx < 0 && _accounts.length >= maxAccounts) {
      return (
        success: false,
        message:
            'Maksimal $maxAccounts akun dapat login bersamaan. Keluar dari salah satu akun terlebih dahulu untuk menambahkan akun baru.',
      );
    }

    final wasSwitchingUser =
        activate && _activeUserId != null && _activeUserId != userId;
    if (wasSwitchingUser) {
      _stopActiveBackgroundServices();
    }

    final tokenVault = await _readTokenVault();
    tokenVault[userId] = {
      'access_token': accessToken,
      if (refreshToken != null && refreshToken.isNotEmpty)
        'refresh_token': refreshToken,
    };

    if (existingIdx >= 0) {
      _accounts[existingIdx] = _accounts[existingIdx].copyWith(
        user: user,
        savedAt: DateTime.now(),
      );
    } else {
      _accounts.add(
        SavedAccount(
          userId: userId,
          user: user,
          savedAt: DateTime.now(),
        ),
      );
    }

    await _writeTokenVault(tokenVault);
    final prefs = await SharedPreferences.getInstance();

    if (activate) {
      _activeUserId = userId;
      authSignedOutNotifier.value = false;
      await _secureStorage.saveToken(accessToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _secureStorage.saveRefreshToken(refreshToken);
      } else {
        await _secureStorage.clearRefreshCookie();
      }
      await prefs.setString('user_data', jsonEncode(rawUserData));
    }

    await _persistProfiles(prefs);
    notifyListeners();
    return (success: true, message: null);
  }

  /// Sinkronisasi token hasil rotasi dari [DioClient] ke slot akun aktif.
  /// Memastikan token hasil refresh TIDAK PERNAH menimpa akun lain saat switch berlangsung.
  Future<void> syncActiveTokens({
    required String accessToken,
    String? refreshToken,
    String? expectedUserId,
  }) async {
    if (_isBusy) return;
    if (!_initialized) await initialize();
    final activeId = _activeUserId ?? currentUserNotifier.value?.id;
    if (activeId == null || activeId.isEmpty) return;
    if (expectedUserId != null &&
        expectedUserId.isNotEmpty &&
        expectedUserId != activeId) {
      return;
    }

    final tokenVault = await _readTokenVault();
    final existing = tokenVault[activeId] is Map
        ? Map<String, dynamic>.from(tokenVault[activeId] as Map)
        : <String, dynamic>{};
    existing['access_token'] = accessToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      existing['refresh_token'] = refreshToken;
    }
    tokenVault[activeId] = existing;
    await _writeTokenVault(tokenVault);
  }

  /// Sinkronisasi pembaruan profil user (nama, avatar, paket, dll.) ke daftar akun.
  Future<void> syncUserProfile(UserModel user) async {
    if (!_initialized) await initialize();
    final userId = user.id;
    if (userId == null || userId.isEmpty) return;

    final idx = _accounts.indexWhere((a) => a.userId == userId);
    if (idx < 0) return;

    _accounts[idx] = _accounts[idx].copyWith(user: user);
    final prefs = await SharedPreferences.getInstance();
    await _persistProfiles(prefs);
    notifyListeners();
  }

  /// Beralih ke akun tersimpan lainnya dengan isolasi state penuh dan verifikasi live.
  Future<AccountSwitchResult> switchAccount(String targetUserId) async {
    await initialize();
    if (_isBusy) {
      return const AccountSwitchResult(
        success: false,
        message: 'Proses perpindahan akun sedang berlangsung.',
      );
    }

    final targetIndex = _accounts.indexWhere((a) => a.userId == targetUserId);
    if (targetIndex < 0) {
      return const AccountSwitchResult(
        success: false,
        message: 'Akun tujuan tidak ditemukan di daftar sesi tersimpan.',
      );
    }

    if (targetUserId == _activeUserId && currentUserNotifier.value?.id == targetUserId) {
      return AccountSwitchResult(
        success: true,
        user: _accounts[targetIndex].user,
      );
    }

    _isBusy = true;
    notifyListeners();

    final prevActiveId = _activeUserId;
    final prevUser = currentUserNotifier.value;
    final prevAccessToken = await _secureStorage.getToken();
    final prevRefreshToken = await _secureStorage.getRefreshToken();

    try {
      final tokenVault = await _readTokenVault();
      final targetTokens = tokenVault[targetUserId];
      final targetAccess = targetTokens is Map
          ? targetTokens['access_token']?.toString()
          : null;
      final targetRefresh = targetTokens is Map
          ? targetTokens['refresh_token']?.toString()
          : null;

      if (targetAccess == null || targetAccess.isEmpty) {
        await _removeAccountLocally(targetUserId);
        return const AccountSwitchResult(
          success: false,
          message: 'Sesi akun ini tidak valid. Silakan login kembali.',
          removedInvalidAccount: true,
        );
      }

      // 1. Verifikasi sesi akun tujuan secara TERISOLASI sebelum menyentuh
      //    _secureStorage global atau menghentikan sesi akun aktif saat ini.
      //    Mencegah race condition & korupsi token vault saat auto-refresh.
      final verifyResult = await _verifyTargetSessionIsolated(
        targetAccess: targetAccess,
        targetRefresh: targetRefresh,
        prevAccessToken: prevAccessToken,
        prevRefreshToken: prevRefreshToken,
      );

      if (!verifyResult.valid) {
        if (verifyResult.isAuthFailure) {
          // Sesi akun tujuan dicabut/expired/suspended → hapus slot mati saja
          await _removeAccountLocally(targetUserId);
        }

        // Pastikan sesi akun sebelumnya tetap utuh jika sempat disentuh oleh legacy test override
        if (_remoteProfileVerifyOverride != null &&
            prevActiveId != null &&
            prevActiveId != targetUserId &&
            containsUser(prevActiveId) &&
            prevAccessToken != null &&
            prevAccessToken.isNotEmpty) {
          await _secureStorage.clearTokens();
          await _secureStorage.saveToken(prevAccessToken);
          if (prevRefreshToken != null && prevRefreshToken.isNotEmpty) {
            await _secureStorage.saveRefreshToken(prevRefreshToken);
          }
          _activeUserId = prevActiveId;
          if (prevUser != null) {
            authSignedOutNotifier.value = false;
            currentUserNotifier.value = prevUser;
          }
        }

        return AccountSwitchResult(
          success: false,
          message: _friendlySwitchErrorMessage(
            verifyResult.message,
            isAuthFailure: verifyResult.isAuthFailure,
          ),
          removedInvalidAccount: verifyResult.isAuthFailure,
        );
      }

      // 2. Akun tujuan terverifikasi valid → hentikan layanan akun lama & lakukan swap atomik
      _stopActiveBackgroundServices();

      final latestAccess =
          (verifyResult.accessToken != null && verifyResult.accessToken!.isNotEmpty)
              ? verifyResult.accessToken!
              : targetAccess;
      final latestRefresh =
          (verifyResult.refreshToken != null && verifyResult.refreshToken!.isNotEmpty)
              ? verifyResult.refreshToken
              : targetRefresh;

      await _secureStorage.clearTokens();
      await _secureStorage.saveToken(latestAccess);
      if (latestRefresh != null && latestRefresh.isNotEmpty) {
        await _secureStorage.saveRefreshToken(latestRefresh);
      }

      final existingTarget = _accounts.firstWhere((a) => a.userId == targetUserId);
      final freshMap = verifyResult.userData != null
          ? {
              ...existingTarget.user.toJson(),
              ...verifyResult.userData!,
            }
          : existingTarget.user.toJson();
      final freshUser = UserModel.fromJson(freshMap);

      final updatedVault = await _readTokenVault();
      updatedVault[targetUserId] = {
        'access_token': latestAccess,
        if (latestRefresh != null && latestRefresh.isNotEmpty)
          'refresh_token': latestRefresh,
      };
      await _writeTokenVault(updatedVault);

      final idx = _accounts.indexWhere((a) => a.userId == targetUserId);
      if (idx >= 0) {
        _accounts[idx] = _accounts[idx].copyWith(
          user: freshUser,
          savedAt: DateTime.now(),
        );
      }

      _activeUserId = targetUserId;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_data', jsonEncode(freshMap));
      await _persistProfiles(prefs);

      authSignedOutNotifier.value = false;
      currentUserNotifier.value = freshUser;

      _startActiveBackgroundServices(freshUser, latestAccess);

      return AccountSwitchResult(success: true, user: freshUser);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Keluar dari satu akun tertentu (bisa akun aktif maupun akun cadangan).
  /// Jika akun aktif di-logout dan masih ada 1 akun tersisa, otomatis beralih
  /// ke akun yang tersisa (gaya ChatGPT).
  Future<AccountLogoutResult> logoutAccount(
    String targetUserId, {
    bool revokeOnServer = true,
  }) async {
    await initialize();

    final isTargetActive = targetUserId == _activeUserId;
    final tokenVault = await _readTokenVault();
    String? targetAccess;
    String? targetRefresh;

    final vaultEntry = tokenVault[targetUserId];
    if (vaultEntry is Map) {
      targetAccess = vaultEntry['access_token']?.toString();
      targetRefresh = vaultEntry['refresh_token']?.toString();
    }
    if (isTargetActive && (targetAccess == null || targetAccess.isEmpty)) {
      targetAccess = await _secureStorage.getToken();
      targetRefresh ??= await _secureStorage.getRefreshToken();
    }

    // Revoke token spesifik akun tersebut di backend (JTI + refresh token family)
    if (revokeOnServer && targetAccess != null && targetAccess.isNotEmpty) {
      await _revokeTokenOnServer(targetAccess, targetRefresh);
    }

    // Hapus akun dari daftar lokal & secure token vault
    await _removeAccountLocally(targetUserId);

    // Jika yang di-logout adalah akun tidak aktif → akun aktif tetap berjalan normal
    if (!isTargetActive) {
      notifyListeners();
      return AccountLogoutResult(
        switchedToAnotherAccount: false,
        activeUser: activeAccount?.user ?? currentUserNotifier.value,
        loggedOutCompletely: false,
      );
    }

    // Akun aktif di-logout → bersihkan layanan latar belakangnya
    _stopActiveBackgroundServices();

    // Jika masih ada akun lain yang tersimpan, otomatis pindah ke akun tersisa
    if (_accounts.isNotEmpty) {
      final remainingId = _accounts.first.userId;
      _activeUserId = null;
      final switchRes = await switchAccount(remainingId);
      if (switchRes.success && switchRes.user != null) {
        return AccountLogoutResult(
          switchedToAnotherAccount: true,
          activeUser: switchRes.user,
          loggedOutCompletely: false,
          message: 'Beralih ke akun ${switchRes.user!.name}.',
        );
      }
    }

    // Tidak ada akun tersisa → logout penuh
    await _clearActiveSessionOnly();
    return const AccountLogoutResult(
      switchedToAnotherAccount: false,
      activeUser: null,
      loggedOutCompletely: true,
    );
  }

  /// Dipanggil oleh [DioClient] saat refresh token akun aktif gagal (401).
  /// HANYA menghapus akun aktif yang kedaluwarsa tanpa merusak akun ke-2 di vault.
  Future<void> handleActiveSessionExpired() async {
    await initialize();
    final expiredId = _activeUserId ?? currentUserNotifier.value?.id;
    if (expiredId != null && expiredId.isNotEmpty) {
      await _removeAccountLocally(expiredId);
    }
    _stopActiveBackgroundServices();
    await _clearActiveSessionOnly();
  }

  /// Hapus seluruh akun dari perangkat (logout semua akun).
  Future<void> clearAllAccounts() async {
    _stopActiveBackgroundServices();
    _accounts.clear();
    _activeUserId = null;
    authSignedOutNotifier.value = true;
    currentUserNotifier.value = null;
    await _secureStorage.clearTokens();
    await _secureStorage.clearMultiAccountTokens();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
    await prefs.remove(_prefsProfilesKey);
    await prefs.remove(_prefsActiveUserIdKey);
    notifyListeners();
  }

  Future<void> _removeAccountLocally(String userId) async {
    _accounts.removeWhere((a) => a.userId == userId);
    final tokenVault = await _readTokenVault();
    tokenVault.remove(userId);
    await _writeTokenVault(tokenVault);
    if (_activeUserId == userId) {
      _activeUserId = null;
    }
    final prefs = await SharedPreferences.getInstance();
    await _persistProfiles(prefs);
  }

  Future<void> _clearActiveSessionOnly() async {
    _activeUserId = null;
    authSignedOutNotifier.value = true;
    currentUserNotifier.value = null;
    await _secureStorage.clearTokens();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
    await prefs.remove(_prefsActiveUserIdKey);
    notifyListeners();
  }

  Future<Map<String, dynamic>> _readTokenVault() async {
    try {
      final raw = await _secureStorage.getMultiAccountTokens();
      if (raw == null || raw.isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  Future<void> _writeTokenVault(Map<String, dynamic> vault) async {
    if (vault.isEmpty) {
      await _secureStorage.clearMultiAccountTokens();
      return;
    }
    await _secureStorage.saveMultiAccountTokens(jsonEncode(vault));
  }

  Future<void> _persistProfiles(SharedPreferences prefs) async {
    if (_accounts.isEmpty) {
      await prefs.remove(_prefsProfilesKey);
    } else {
      await prefs.setString(
        _prefsProfilesKey,
        jsonEncode(_accounts.map((a) => a.toJson()).toList()),
      );
    }
    if (_activeUserId != null && _activeUserId!.isNotEmpty) {
      await prefs.setString(_prefsActiveUserIdKey, _activeUserId!);
    } else {
      await prefs.remove(_prefsActiveUserIdKey);
    }
  }

  Future<void> _revokeTokenOnServer(
    String accessToken,
    String? refreshToken,
  ) async {
    if (_remoteLogoutOverride != null) {
      try {
        await _remoteLogoutOverride!(accessToken, refreshToken);
      } catch (_) {}
      return;
    }

    try {
      final isolatedDio = Dio(
        BaseOptions(
          baseUrl: DioClient.baseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          headers: {
            'Accept': 'application/json',
            'X-Client-Type': 'mobile',
            'Authorization': 'Bearer $accessToken',
          },
        ),
      );
      await isolatedDio.post(
        '/auth/logout',
        data: {
          if (refreshToken != null && refreshToken.isNotEmpty)
            'refresh_token': refreshToken,
        },
      );
    } catch (_) {
      // Tetap lanjut hapus lokal meskipun offline/token sudah expired
    }
  }

  String _friendlySwitchErrorMessage(
    String? rawMessage, {
    required bool isAuthFailure,
  }) {
    final trimmed = (rawMessage ?? '').trim();
    final lower = trimmed.toLowerCase();
    if (trimmed.isEmpty ||
        lower == 'unauthorized' ||
        lower == 'unauthenticated' ||
        lower == 'unauthenticated.') {
      return isAuthFailure
          ? 'Sesi akun ini telah berakhir atau keluar dari perangkat lain. Silakan login kembali.'
          : 'Gagal terhubung ke server saat beralih akun.';
    }
    return trimmed;
  }

  /// Memverifikasi & merotasi token akun tujuan memakai isolated Dio instance
  /// tanpa menyentuh _secureStorage global atau cookie akun lain.
  Future<({
    bool valid,
    bool isAuthFailure,
    Map<String, dynamic>? userData,
    String? accessToken,
    String? refreshToken,
    String? message,
  })> _verifyTargetSessionIsolated({
    required String targetAccess,
    String? targetRefresh,
    String? prevAccessToken,
    String? prevRefreshToken,
  }) async {
    if (_isolatedSessionVerifyOverride != null) {
      return await _isolatedSessionVerifyOverride!(targetAccess, targetRefresh);
    }

    if (_remoteProfileVerifyOverride != null) {
      // Kompatibilitas dengan legacy unit test callback yang membaca fakeStorage.getToken()
      await _secureStorage.clearTokens();
      await _secureStorage.saveToken(targetAccess);
      if (targetRefresh != null && targetRefresh.isNotEmpty) {
        await _secureStorage.saveRefreshToken(targetRefresh);
      }
      final res = await _remoteProfileVerifyOverride!();
      return (
        valid: res.valid,
        isAuthFailure: res.isAuthFailure,
        userData: res.userData,
        accessToken: await _secureStorage.getToken() ?? targetAccess,
        refreshToken: await _secureStorage.getRefreshToken() ?? targetRefresh,
        message: res.message,
      );
    }

    var workingAccess = targetAccess;
    var workingRefresh = targetRefresh;

    Future<({
      bool valid,
      bool isAuthFailure,
      int statusCode,
      Map<String, dynamic>? userData,
      String? message,
    })> probeProfile(String bearerToken) async {
      final isolatedDio = Dio(
        BaseOptions(
          baseUrl: DioClient.baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          extra: const {'withCredentials': false},
          headers: {
            'Accept': 'application/json',
            'ngrok-skip-browser-warning': 'true',
            'X-Client-Type': 'mobile',
            'Authorization': 'Bearer $bearerToken',
            if (EncryptionService().deviceId != null)
              'X-Device-ID': EncryptionService().deviceId,
          },
        ),
      );

      try {
        final res = await isolatedDio.get('/profile/identity');
        final body = res.data;
        if (body is Map && body['status'] == true && body['data'] is Map) {
          return (
            valid: true,
            isAuthFailure: false,
            statusCode: 200,
            userData: Map<String, dynamic>.from(body['data'] as Map),
            message: null,
          );
        }
      } on DioException catch (e) {
        final code = e.response?.statusCode ?? 0;
        if (code == 401 || code == 403) {
          final msg = e.response?.data is Map
              ? e.response?.data['message']?.toString()
              : null;
          return (
            valid: false,
            isAuthFailure: true,
            statusCode: code,
            userData: null,
            message: msg,
          );
        }
        if (e.response == null) {
          return (
            valid: false,
            isAuthFailure: false,
            statusCode: 0,
            userData: null,
            message: 'Gagal terhubung ke server saat beralih akun.',
          );
        }
      } catch (_) {}

      try {
        final meRes = await isolatedDio.get('/auth/me');
        final body = meRes.data;
        if (body is Map && body['status'] == true && body['data'] is Map) {
          final data = body['data'] as Map;
          final userMap = data['user'] is Map
              ? Map<String, dynamic>.from(data['user'] as Map)
              : Map<String, dynamic>.from(data);
          return (
            valid: true,
            isAuthFailure: false,
            statusCode: 200,
            userData: userMap,
            message: null,
          );
        }
        return (
          valid: false,
          isAuthFailure: false,
          statusCode: meRes.statusCode ?? 0,
          userData: null,
          message: body is Map ? body['message']?.toString() : null,
        );
      } on DioException catch (e) {
        final code = e.response?.statusCode ?? 0;
        final msg = e.response?.data is Map
            ? e.response?.data['message']?.toString()
            : null;
        return (
          valid: false,
          isAuthFailure: code == 401 || code == 403,
          statusCode: code,
          userData: null,
          message: msg,
        );
      } catch (_) {
        return (
          valid: false,
          isAuthFailure: false,
          statusCode: 0,
          userData: null,
          message: 'Gagal terhubung ke server saat beralih akun.',
        );
      }
    }

    var probe = await probeProfile(workingAccess);

    // Jika access token akun tujuan expired (401) dan kita punya refresh token,
    // lakukan refresh terisolasi khusus akun tujuan tanpa menyentuh cookie/akun aktif.
    if (!probe.valid &&
        probe.statusCode == 401 &&
        workingRefresh != null &&
        workingRefresh.isNotEmpty) {
      try {
        final refreshDio = Dio(
          BaseOptions(
            baseUrl: DioClient.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            extra: const {'withCredentials': false},
            headers: const {
              'Accept': 'application/json',
              'ngrok-skip-browser-warning': 'true',
              'X-Client-Type': 'mobile',
            },
          ),
        );
        final refreshRes = await refreshDio.post(
          '/auth/refresh',
          data: {'refresh_token': workingRefresh},
        );
        final rBody = refreshRes.data;
        if (refreshRes.statusCode == 200 &&
            rBody is Map &&
            rBody['status'] == true &&
            rBody['data'] is Map) {
          final rData = rBody['data'] as Map;
          final rotatedAccess = rData['access_token']?.toString();
          final rotatedRefresh = rData['refresh_token']?.toString();
          if (rotatedAccess != null && rotatedAccess.isNotEmpty) {
            workingAccess = rotatedAccess;
            if (rotatedRefresh != null && rotatedRefresh.isNotEmpty) {
              workingRefresh = rotatedRefresh;
            }
            probe = await probeProfile(workingAccess);
          }
        }
      } catch (_) {
        // Biarkan probe 401 asli yang dikembalikan
      }
    }

    return (
      valid: probe.valid,
      isAuthFailure: probe.isAuthFailure,
      userData: probe.userData,
      accessToken: workingAccess,
      refreshToken: workingRefresh,
      message: probe.message,
    );
  }

  void _stopActiveBackgroundServices() {
    if (_skipBackgroundServices) return;
    try {
      PresenceService.stop();
    } catch (_) {}
    try {
      RealtimeService().dispose();
    } catch (_) {}
    try {
      EncryptionService().clearMemoryCaches();
    } catch (_) {}
    try {
      BadgeService().resetCounts();
    } catch (_) {}
    try {
      SidebarScrollManager.reset();
    } catch (_) {}
  }

  void _startActiveBackgroundServices(UserModel user, String accessToken) {
    if (_skipBackgroundServices) return;
    void trigger() {
      Future.microtask(() {
        try {
          CallService().initPusher();
          RealtimeService().init(user.id ?? '', accessToken);
          FCMService().init();
          PushNotificationService.initialize();
          BadgeService().startPolling();
        } catch (_) {}
      });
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
}
