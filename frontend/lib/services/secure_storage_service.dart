import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static const String _keyAccessToken = 'access_token';
  static const String _keyRefreshToken = 'refresh_token';
  static const String _keySessionToken = 'session_token';
  static const String _keyRefreshCookie = 'refresh_cookie';
  static const String _keyMultiAccountTokens = 'multi_account_tokens_v1';

  Future<void> saveToken(String token) async {
    await _storage.write(key: _keyAccessToken, value: token);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: _keyAccessToken);
  }

  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _keyRefreshToken, value: token);
  }

  Future<String?> getRefreshToken() async {
    return await _storage.read(key: _keyRefreshToken);
  }

  Future<void> saveSessionToken(String token) async {
    await _storage.write(key: _keySessionToken, value: token);
  }

  Future<String?> getSessionToken() async {
    return await _storage.read(key: _keySessionToken);
  }

  Future<void> saveRefreshCookie(String cookie) async {
    await _storage.write(key: _keyRefreshCookie, value: cookie);
  }

  Future<String?> getRefreshCookie() async {
    return await _storage.read(key: _keyRefreshCookie);
  }

  Future<void> clearRefreshCookie() async {
    await _storage.delete(key: _keyRefreshCookie);
  }

  Future<void> clearTokens() async {
    await _storage.delete(key: _keyAccessToken);
    await _storage.delete(key: _keyRefreshToken);
    await _storage.delete(key: _keySessionToken);
    await _storage.delete(key: _keyRefreshCookie);
  }

  Future<void> saveMultiAccountTokens(String encodedJson) async {
    await _storage.write(key: _keyMultiAccountTokens, value: encodedJson);
  }

  Future<String?> getMultiAccountTokens() async {
    return await _storage.read(key: _keyMultiAccountTokens);
  }

  Future<void> clearMultiAccountTokens() async {
    await _storage.delete(key: _keyMultiAccountTokens);
  }

  Future<void> clearAll() async {
    await _storage.deleteAll();
  }
}
