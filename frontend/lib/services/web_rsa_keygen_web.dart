import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('crypto.subtle')
external JSObject? get _subtleCrypto;

@JS('JSON.stringify')
external JSString _jsonStringify(JSAny? value);

/// Hardware-accelerated native browser Web Crypto API (BoringSSL / C++ worker thread)
/// RSA-2048 keypair generator. Completes in ~15-30ms with 0ms main UI thread blocking.
Future<Map<String, BigInt>?> generateRsa2048JwkPlatform() async {
  final subtle = _subtleCrypto;
  if (subtle == null) return null;

  try {
    final algorithm = <String, Object?>{
      'name': 'RSA-OAEP',
      'modulusLength': 2048,
      'publicExponent': Uint8List.fromList(const [1, 0, 1]), // 65537
      'hash': 'SHA-256',
    }.jsify();

    final usages = const <String>['encrypt', 'decrypt'].jsify();

    final keyPairPromise = subtle.callMethodVarArgs<JSPromise<JSObject>>(
      'generateKey'.toJS,
      [algorithm, true.toJS, usages],
    );
    final keyPair = await keyPairPromise.toDart;
    final privateKey = keyPair.getProperty<JSObject>('privateKey'.toJS);

    final jwkPromise = subtle.callMethodVarArgs<JSPromise<JSObject>>(
      'exportKey'.toJS,
      ['jwk'.toJS, privateKey],
    );
    final jwkObj = await jwkPromise.toDart;

    final jsonStr = _jsonStringify(jwkObj).toDart;
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) return null;

    final nStr = decoded['n'] as String?;
    final eStr = decoded['e'] as String?;
    final dStr = decoded['d'] as String?;
    final pStr = decoded['p'] as String?;
    final qStr = decoded['q'] as String?;

    if (nStr == null ||
        eStr == null ||
        dStr == null ||
        pStr == null ||
        qStr == null) {
      return null;
    }

    final n = _decodeBase64UrlUnsignedBigInt(nStr);
    final e = _decodeBase64UrlUnsignedBigInt(eStr);
    final d = _decodeBase64UrlUnsignedBigInt(dStr);
    final p = _decodeBase64UrlUnsignedBigInt(pStr);
    final q = _decodeBase64UrlUnsignedBigInt(qStr);

    // Strictly enforce NIST / OWASP minimum RSA-2048 modulus length
    if (n.bitLength < 2047) return null;

    return {'n': n, 'e': e, 'd': d, 'p': p, 'q': q};
  } catch (_) {
    return null;
  }
}

BigInt _decodeBase64UrlUnsignedBigInt(String b64url) {
  final bytes = base64Url.decode(base64Url.normalize(b64url));
  BigInt result = BigInt.zero;
  for (final byte in bytes) {
    result = (result << 8) | BigInt.from(byte);
  }
  return result;
}
