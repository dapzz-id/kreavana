import 'package:flutter/foundation.dart';

/// Compile-time environment configuration supplied via `--dart-define` or
/// `--dart-define-from-file=.env.<env>` so `.env*` files are never bundled
/// into public web assets.
class AppEnv {
  AppEnv._();

  static const String env = String.fromEnvironment(
    'ENV',
    defaultValue: kReleaseMode ? 'production' : 'development',
  );

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  static const String pusherKey = String.fromEnvironment(
    'PUSHER_KEY',
    defaultValue: '',
  );

  static const String pusherScheme = String.fromEnvironment(
    'PUSHER_SCHEME',
    defaultValue: 'ws',
  );

  static const String pusherHost = String.fromEnvironment(
    'PUSHER_HOST',
    defaultValue: '127.0.0.1',
  );

  static const String _pusherPortRaw = String.fromEnvironment(
    'PUSHER_PORT',
    defaultValue: '8080',
  );

  static int get pusherPort => int.tryParse(_pusherPortRaw) ?? 8080;

  static const String recaptchaSiteKey = String.fromEnvironment(
    'RECAPTCHA_SITE_KEY',
    defaultValue: '',
  );

  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  static const String firebaseVapidKey = String.fromEnvironment(
    'FIREBASE_VAPID_KEY',
    defaultValue: '',
  );

  static const String turnstileSiteKey = String.fromEnvironment(
    'TURNSTILE_SITE_KEY',
    defaultValue: '',
  );

  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: '',
  );

  static String get broadcastingAuthEndpoint =>
      apiBaseUrl.replaceAll('/api', '/api/broadcasting/auth');
}
