import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;
import 'package:flutter/widgets.dart';
import 'turnstile_controller.dart';

@JS('window')
external JSObject get _window;

@JS('document')
external JSObject get _document;

Completer<bool>? _scriptLoaderCompleter;
int _turnstileViewSequence = 0;

Future<bool> _ensureTurnstileScriptLoaded() {
  if (_window.has('turnstile')) {
    return Future<bool>.value(true);
  }
  if (_scriptLoaderCompleter != null) {
    return _scriptLoaderCompleter!.future;
  }

  final completer = Completer<bool>();
  _scriptLoaderCompleter = completer;

  try {
    final existing = _document.callMethodVarArgs<JSObject?>(
      'getElementById'.toJS,
      ['cf-turnstile-api-script'.toJS],
    );

    if (existing == null) {
      final script = _document.callMethodVarArgs<JSObject>(
        'createElement'.toJS,
        ['script'.toJS],
      );
      script.setProperty('id'.toJS, 'cf-turnstile-api-script'.toJS);
      script.setProperty(
        'src'.toJS,
        'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit'
            .toJS,
      );
      script.setProperty('async'.toJS, true.toJS);
      script.setProperty('defer'.toJS, true.toJS);

      script.setProperty(
        'onload'.toJS,
        (() {
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        }).toJS,
      );

      script.setProperty(
        'onerror'.toJS,
        (() {
          _scriptLoaderCompleter = null;
          if (!completer.isCompleted) {
            completer.complete(false);
          }
        }).toJS,
      );

      final head = _document.getProperty<JSObject?>('head'.toJS);
      head?.callMethodVarArgs<JSAny?>('appendChild'.toJS, [script]);
    } else {
      Timer.periodic(const Duration(milliseconds: 100), (timer) {
        if (_window.has('turnstile')) {
          timer.cancel();
          if (!completer.isCompleted) completer.complete(true);
        } else if (timer.tick > 80) {
          timer.cancel();
          _scriptLoaderCompleter = null;
          if (!completer.isCompleted) completer.complete(false);
        }
      });
    }
  } catch (_) {
    _scriptLoaderCompleter = null;
    if (!completer.isCompleted) completer.complete(false);
  }

  return completer.future;
}

Widget buildPlatformTurnstileWidget({
  required String siteKey,
  required String action,
  required bool isDark,
  required TurnstileController controller,
  ValueChanged<String>? onError,
}) {
  return _WebTurnstileView(
    siteKey: siteKey,
    action: action,
    isDark: isDark,
    controller: controller,
    onError: onError,
  );
}

class _WebTurnstileView extends StatefulWidget {
  final String siteKey;
  final String action;
  final bool isDark;
  final TurnstileController controller;
  final ValueChanged<String>? onError;

  const _WebTurnstileView({
    required this.siteKey,
    required this.action,
    required this.isDark,
    required this.controller,
    this.onError,
  });

  @override
  State<_WebTurnstileView> createState() => _WebTurnstileViewState();
}

class _WebTurnstileViewState extends State<_WebTurnstileView> {
  late final String _viewType;
  late final JSObject _containerDiv;
  JSAny? _widgetId;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _turnstileViewSequence++;
    _viewType = 'kreavana-cf-turnstile-$_turnstileViewSequence';

    _containerDiv = _document.callMethodVarArgs<JSObject>(
      'createElement'.toJS,
      ['div'.toJS],
    );
    final style = _containerDiv.getProperty<JSObject>('style'.toJS);
    style.setProperty('width'.toJS, '100%'.toJS);
    style.setProperty('minHeight'.toJS, '65px'.toJS);
    style.setProperty('display'.toJS, 'flex'.toJS);
    style.setProperty('justifyContent'.toJS, 'center'.toJS);
    style.setProperty('alignItems'.toJS, 'center'.toJS);

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _containerDiv,
    );

    widget.controller.bindResetCallback(_resetTurnstileWidget);
    _mountTurnstile();
  }

  @override
  void didUpdateWidget(covariant _WebTurnstileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.siteKey != widget.siteKey ||
        oldWidget.action != widget.action ||
        oldWidget.isDark != widget.isDark) {
      _removeTurnstileWidget();
      _mountTurnstile();
    }
  }

  Future<void> _mountTurnstile() async {
    final loaded = await _ensureTurnstileScriptLoaded();
    if (!loaded || _disposed || !_window.has('turnstile')) {
      widget.onError?.call('Gagal memuat komponen keamanan Cloudflare.');
      return;
    }

    try {
      final turnstile = _window.getProperty<JSObject>('turnstile'.toJS);
      _containerDiv.setProperty('innerHTML'.toJS, ''.toJS);

      final options = JSObject();
      options.setProperty('sitekey'.toJS, widget.siteKey.toJS);
      options.setProperty('action'.toJS, widget.action.toJS);
      options.setProperty('theme'.toJS, (widget.isDark ? 'dark' : 'light').toJS);
      options.setProperty('size'.toJS, 'flexible'.toJS);

      options.setProperty(
        'callback'.toJS,
        ((JSString token) {
          if (_disposed) return;
          widget.controller.setToken(token.toDart);
        }).toJS,
      );

      options.setProperty(
        'expired-callback'.toJS,
        (() {
          if (_disposed) return;
          widget.controller.setToken(null);
          _resetTurnstileWidget();
        }).toJS,
      );

      options.setProperty(
        'error-callback'.toJS,
        ((JSAny? code) {
          if (_disposed) return;
          widget.controller.setToken(null);
          widget.onError?.call(
            'Verifikasi keamanan belum berhasil (${code?.toString() ?? 'err'}).',
          );
        }).toJS,
      );

      _widgetId = turnstile.callMethodVarArgs<JSAny?>(
        'render'.toJS,
        [_containerDiv, options],
      );
    } catch (_) {
      widget.onError?.call('Gagal menginisialisasi verifikasi keamanan.');
    }
  }

  void _resetTurnstileWidget() {
    if (_disposed || _widgetId == null || !_window.has('turnstile')) return;
    try {
      final turnstile = _window.getProperty<JSObject>('turnstile'.toJS);
      turnstile.callMethodVarArgs<JSAny?>('reset'.toJS, [_widgetId]);
    } catch (_) {}
  }

  void _removeTurnstileWidget() {
    if (_widgetId == null || !_window.has('turnstile')) return;
    try {
      final turnstile = _window.getProperty<JSObject>('turnstile'.toJS);
      turnstile.callMethodVarArgs<JSAny?>('remove'.toJS, [_widgetId]);
    } catch (_) {}
    _widgetId = null;
  }

  @override
  void dispose() {
    _disposed = true;
    widget.controller.bindResetCallback(null);
    _removeTurnstileWidget();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 68,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
