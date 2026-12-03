import 'package:flutter/widgets.dart';
import 'turnstile_controller.dart';

Widget buildPlatformTurnstileWidget({
  required String siteKey,
  required String action,
  required bool isDark,
  required TurnstileController controller,
  ValueChanged<String>? onError,
}) {
  return const SizedBox.shrink();
}
