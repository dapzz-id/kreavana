import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/theme.dart';
import 'services/auth_session_state.dart';
import 'features/auth/services/auth_service.dart';

import 'services/realtime_service.dart';
import 'services/fcm_service.dart';
import 'services/push_notification_service.dart';
import 'services/call_service.dart';
import 'services/badge_service.dart';
import 'services/user_store.dart';
import 'services/system_settings_service.dart';
import 'services/app_router.dart';
import 'services/encryption_service.dart';
import 'services/multi_account_service.dart';
import 'services/secure_storage_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'firebase_options.dart';
import 'widgets/global_call_overlay.dart';
import 'services/url_strategy.dart';

export 'services/navigator_key.dart' show navigatorKey;

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ServicesBinding.instance.channelBuffers.resize('flutter/lifecycle', 64);

  // Inisialisasi locale formatting untuk Bahasa Indonesia (id_ID)
  try {
    await initializeDateFormatting('id_ID', null);
  } catch (_) {}

  // Optimasi Image Cache untuk mencegah OOM / GPU Context Lost di Web & Mobile
  PaintingBinding.instance.imageCache.maximumSize = 80;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 48 * 1024 * 1024; // 48 MB

  // Pakai path-based URL (/login) bukan hash-based (/#/login).
  // No-op di platform native (Windows/Android/iOS) via conditional import.
  configureUrlStrategy();

  const String env = String.fromEnvironment(
    'ENV',
    defaultValue: kReleaseMode ? 'production' : 'development',
  );
  await dotenv.load(fileName: ".env.$env");

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Aktivasi Firebase App Check
  await FirebaseAppCheck.instance.activate(
    providerWeb: ReCaptchaV3Provider(dotenv.env['RECAPTCHA_SITE_KEY'] ?? ''),
    providerAndroid: (env == 'development' || env == 'staging')
        ? AndroidDebugProvider()
        : AndroidPlayIntegrityProvider(),
    providerApple: AppleAppAttestProvider(),
  );

  // Aktivasi Crashlytics hanya untuk Mobile (Android & iOS)
  final isCrashlyticsSupported =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  if (isCrashlyticsSupported) {
    PlatformDispatcher.instance.onError = (error, stack) {
      try {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      } catch (_) {}
      return true;
    };
  }

  // Load saved theme preference (if any) and apply before building the app.
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('theme_mode') ?? 'light';
    themeNotifier.value = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
  } catch (_) {
    // ignore errors and keep default
  }

  // Transparent status bar for all pages on mobile — set according to theme.
  final isDark = themeNotifier.value == ThemeMode.dark;
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    ),
  );

  // Inisialisasi status modul & notifikasi di background — jangan blokir splash/login.
  unawaited(SystemSettingsService.loadModuleStatuses());
  unawaited(PushNotificationService.initialize());

  // Error handling global Flutter.
  FlutterError.onError = (FlutterErrorDetails details) {
    // Ignore only known-benign GPU/engine hiccups — NOT everything with 'context'.
    final msg = details.exceptionAsString().toLowerCase();
    if (msg.contains('gpu context lost') ||
        msg.contains('lateinitializationerror') ||
        (msg.contains('context') && msg.contains('surface'))) {
      return;
    }

    // Laporkan ke Crashlytics jika di mobile (Android/iOS)
    if (isCrashlyticsSupported) {
      try {
        FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      } catch (_) {}
    }

    FlutterError.presentError(details);
  };

  // Restore session dari local storage → set ke global user notifier
  try {
    await MultiAccountService.instance.initialize();
    final loggedIn = await AuthService.isLoggedIn();
    if (loggedIn) {
      final user = await AuthService.getCurrentUser();
      if (user != null) {
        currentUserNotifier.value = user;
        authSignedOutNotifier.value = false;

        // Initialize background services asynchronously to prevent blocking initial app render
        Future.microtask(() async {
          try {
            CallService().initPusher();
            final token = await SecureStorageService().getToken();
            if (token != null) {
              RealtimeService().init(user.id ?? '', token);
            }
            FCMService().init();
            BadgeService().startPolling();
            Future.delayed(const Duration(seconds: 2), () {
              EncryptionService().initializeKeys();
            });
          } catch (_) {}
        });
      }
    }
  } catch (_) {
    // Session load failed, proceed to login screen
  }

  runApp(const KreavanaApp());
}

class KreavanaApp extends StatelessWidget {
  const KreavanaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        return MaterialApp.router(
          routerConfig: appRouter,
          title: 'Kreavana',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const MaterialScrollBehavior().copyWith(
            dragDevices: {
              PointerDeviceKind.mouse,
              PointerDeviceKind.touch,
              PointerDeviceKind.stylus,
              PointerDeviceKind.trackpad,
            },
          ),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: currentMode,
          themeAnimationDuration: Duration.zero,
          builder: (context, child) {
            return Stack(
              children: [
                child ?? const SizedBox.shrink(),
                const GlobalCallOverlay(),
              ],
            );
          },
        );
      },
    );
  }
}
