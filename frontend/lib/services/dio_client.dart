import 'dart:async';
import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:kreavana/services/secure_storage_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'auth_session_state.dart';
import 'encryption_service.dart';
import 'multi_account_service.dart';

class DioClient {
  static final DioClient instance = DioClient._internal();
  late final Dio dio;
  SecureStorageService _secureStorage = SecureStorageService();
  static const String _retriedAfterRefreshKey = 'retried_after_refresh';

  // Allow tests to inject a fake storage without native plugin
  // ignore: use_setters_to_change_properties
  void setStorageForTesting(SecureStorageService storage) {
    _secureStorage = storage;
  }

  HttpClientAdapter? refreshAdapterForTesting;

  bool _isRefreshing = false;
  Completer<bool>? _refreshCompleter;

  // Change baseUrl according to environment
  static String get baseUrl {
    try {
      if (dotenv.isInitialized) {
        final envUrl = dotenv.env['API_BASE_URL'];
        if (envUrl != null && envUrl.isNotEmpty) {
          return envUrl;
        }
      }
    } catch (_) {}
    return 'http://127.0.0.1:8000/api';
  }

  DioClient._internal() {
    final headers = <String, dynamic>{
      'Accept': 'application/json',
      'ngrok-skip-browser-warning': 'true',
      'X-Client-Type': 'mobile',
    };

    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        extra: const {'withCredentials': true},
        headers: headers,
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final skipAuth = options.extra['skip_auth'] == true ||
              _isPublicAuthCredentialEndpoint(options.path);
          if (!skipAuth) {
            final token = await _secureStorage.getToken();
            if (token != null) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          final deviceId = EncryptionService().deviceId;
          if (deviceId != null) {
            options.headers['X-Device-ID'] = deviceId;
          }
          if (!kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.iOS) &&
              _requiresBotAttestation(options.path)) {
            try {
              final appCheckToken = await FirebaseAppCheck.instance
                  .getToken(false)
                  .timeout(const Duration(seconds: 3));
              if (appCheckToken != null && appCheckToken.isNotEmpty) {
                options.headers['X-Firebase-AppCheck'] = appCheckToken;
              }
            } catch (_) {}
          }
          return handler.next(options);
        },
        onResponse: (response, handler) async {
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          if (error.response?.statusCode == 401) {
            if (error.requestOptions.extra[_retriedAfterRefreshKey] == true) {
              return handler.next(error);
            }

            // If the refresh token request itself returns 401, force logout
            if (error.requestOptions.path.contains('/auth/refresh') ||
                error.requestOptions.path.contains('/auth/login') ||
                error.requestOptions.path.contains('/auth/social') ||
                error.requestOptions.path.contains('/auth/mfa/verify') ||
                error.requestOptions.path.contains('/auth/register')) {
              return handler.next(error);
            }

            // Jika user belum pernah login / tamu tanpa token, jangan paksa logout
            final currentToken = await _secureStorage.getToken();
            final rToken = await _secureStorage.getRefreshToken();
            if ((currentToken == null || currentToken.isEmpty) &&
                (rToken == null || rToken.isEmpty)) {
              return handler.next(error);
            }

            final isRefreshed = await _refreshToken();
            if (isRefreshed) {
              try {
                final token = await _secureStorage.getToken();
                final opts = Options(
                  method: error.requestOptions.method,
                  headers: {
                    ...error.requestOptions.headers,
                    'Authorization': 'Bearer $token',
                  },
                  extra: {
                    ...error.requestOptions.extra,
                    _retriedAfterRefreshKey: true,
                  },
                );
                final response = await dio.request(
                  error.requestOptions.path,
                  options: opts,
                  data: error.requestOptions.data,
                  queryParameters: error.requestOptions.queryParameters,
                );
                return handler.resolve(response);
              } on DioException catch (e) {
                return handler.next(e);
              }
            } else {
              if (error.requestOptions.extra['suppress_auto_logout_on_401'] ==
                  true) {
                return handler.next(error);
              }
              // Refresh failed, force logout ONLY for active account (preserve multi-account vault)
              authSignedOutNotifier.value = true;
              await _secureStorage.clearTokens();
              unawaited(
                MultiAccountService.instance
                    .handleActiveSessionExpired()
                    .catchError((_) {}),
              );
              return handler.next(error);
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<bool> _refreshToken() async {
    if (_isRefreshing) {
      return await _refreshCompleter!.future;
    }

    _isRefreshing = true;
    _refreshCompleter = Completer<bool>();

    try {
      final refreshingUserId = MultiAccountService.instance.activeUserId;
      dynamic requestData;
      final rToken = await _secureStorage.getRefreshToken();
      final hasExplicitRefresh = rToken != null && rToken.isNotEmpty;
      if (hasExplicitRefresh) {
        requestData = {'refresh_token': rToken};
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          extra: {'withCredentials': !hasExplicitRefresh},
          headers: {
            'Accept': 'application/json',
            'X-Client-Type': 'mobile',
          },
        ),
      );

      if (refreshAdapterForTesting != null) {
        refreshDio.httpClientAdapter = refreshAdapterForTesting!;
      }

      final response = await refreshDio.post(
        '/auth/refresh',
        data: requestData,
      );

      if (response.statusCode == 200 && response.data['status'] == true) {
        final resData = response.data['data'];
        final accessToken = resData['access_token'];

        // Abaikan jika user sudah berpindah akun saat refresh sedang berlangsung
        if (refreshingUserId != null &&
            MultiAccountService.instance.activeUserId != null &&
            MultiAccountService.instance.activeUserId != refreshingUserId) {
          _refreshCompleter!.complete(false);
          return false;
        }

        await _secureStorage.saveToken(accessToken);

        final newRefreshToken = resData['refresh_token'];
        if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
          await _secureStorage.saveRefreshToken(newRefreshToken);
        }

        unawaited(
          MultiAccountService.instance
              .syncActiveTokens(
                accessToken: accessToken,
                refreshToken: newRefreshToken?.toString(),
                expectedUserId: refreshingUserId,
              )
              .catchError((_) {}),
        );

        _refreshCompleter!.complete(true);
        return true;
      }
    } catch (e) {
      // Failed to refresh due to network or 401
    } finally {
      if (!_refreshCompleter!.isCompleted) {
        _refreshCompleter!.complete(false);
      }
      _isRefreshing = false;
    }

    return false;
  }

  static bool _isPublicAuthCredentialEndpoint(String path) {
    final normalized = path.toLowerCase();
    return normalized.endsWith('/auth/login') ||
        normalized.endsWith('/auth/user/login') ||
        normalized.endsWith('/auth/creator/login') ||
        normalized.endsWith('/auth/admin/login') ||
        normalized.endsWith('/auth/social') ||
        normalized.endsWith('/auth/mfa/verify') ||
        normalized.endsWith('/auth/register') ||
        normalized.endsWith('/auth/forgot-password') ||
        normalized.endsWith('/auth/reset-password');
  }

  static bool _requiresBotAttestation(String path) {
    final normalized = path.toLowerCase();
    return normalized.endsWith('/auth/login') ||
        normalized.endsWith('/auth/user/login') ||
        normalized.endsWith('/auth/creator/login') ||
        normalized.endsWith('/auth/admin/login') ||
        normalized.endsWith('/auth/register') ||
        normalized.endsWith('/auth/forgot-password');
  }
}
