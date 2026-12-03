import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/system_settings_service.dart';
import 'turnstile_controller.dart';
import 'turnstile_platform_stub.dart'
    if (dart.library.js_interop) 'turnstile_platform_web.dart';

/// Non-blocking Cloudflare Turnstile security widget for Flutter Web.
/// Automatically hides on native Mobile (which uses cryptographic Play Integrity / App Attest)
/// or when Turnstile is not yet enabled on the server.
class TurnstileWidget extends StatefulWidget {
  final TurnstileController controller;
  final String action;
  final ValueChanged<String>? onError;

  const TurnstileWidget({
    super.key,
    required this.controller,
    required this.action,
    this.onError,
  });

  @override
  State<TurnstileWidget> createState() => _TurnstileWidgetState();
}

class _TurnstileWidgetState extends State<TurnstileWidget> {
  static bool _didInitialSync = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && !_didInitialSync) {
      _didInitialSync = true;
      SystemSettingsService.loadModuleStatuses();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ValueListenableBuilder<Map<String, bool>>(
      valueListenable: SystemSettingsService.moduleStatuses,
      builder: (context, statuses, _) {
        return ValueListenableBuilder<String>(
          valueListenable: SystemSettingsService.turnstileSiteKey,
          builder: (context, siteKey, _) {
            final enabled =
                (statuses['turnstile_enabled'] ?? false) &&
                siteKey.trim().isNotEmpty;

            if (!enabled) {
              return const SizedBox.shrink();
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: buildPlatformTurnstileWidget(
                siteKey: siteKey.trim(),
                action: widget.action,
                isDark: isDark,
                controller: widget.controller,
                onError: widget.onError,
              ),
            );
          },
        );
      },
    );
  }
}
