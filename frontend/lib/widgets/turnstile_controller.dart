import 'package:flutter/foundation.dart';

/// Controller for managing Cloudflare Turnstile single-use token lifecycle.
class TurnstileController extends ChangeNotifier {
  String? _token;
  VoidCallback? _resetCallback;

  String? get token => _token;

  bool get isVerified => _token != null && _token!.trim().isNotEmpty;

  void setToken(String? value) {
    final normalized = (value != null && value.trim().isNotEmpty)
        ? value.trim()
        : null;
    if (_token == normalized) return;
    _token = normalized;
    notifyListeners();
  }

  void bindResetCallback(VoidCallback? callback) {
    _resetCallback = callback;
  }

  /// Clears the consumed/expired token and triggers widget re-challenge.
  void reset() {
    _token = null;
    notifyListeners();
    _resetCallback?.call();
  }

  @override
  void dispose() {
    _resetCallback = null;
    super.dispose();
  }
}
