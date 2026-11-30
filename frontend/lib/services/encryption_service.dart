import 'dart:async';
import 'dart:collection';
import 'dart:isolate';
import 'dart:math';

import 'package:encrypt/encrypt.dart';
import 'package:flutter/foundation.dart' hide Key;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/api.dart' as crypto;
import 'package:pointycastle/asymmetric/api.dart';
import 'package:pointycastle/key_generators/api.dart';
import 'package:pointycastle/key_generators/rsa_key_generator.dart';
import 'package:pointycastle/random/fortuna_random.dart';
import 'package:rsa_encrypt/rsa_encrypt.dart';
import 'package:uuid/uuid.dart';

import '../services/api_service.dart';
import 'web_rsa_keygen_stub.dart'
    if (dart.library.js_interop) 'web_rsa_keygen_web.dart';

class EncryptionService {
  static final EncryptionService _instance = EncryptionService._internal();
  factory EncryptionService() => _instance;
  EncryptionService._internal();

  final _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  // Storage Keys
  static const String _privateKeyStorageKey = 'e2ee_private_key';
  static const String _publicKeyStorageKey = 'e2ee_public_key';
  static const String _deviceIdStorageKey = 'e2ee_device_id';
  static const String _uploadedFingerprintKey = 'e2ee_uploaded_fingerprint';

  static const int _maxDecryptedCacheEntries = 500;
  static const int _maxParsedRecipientCacheEntries = 128;

  RSAPrivateKey? _privateKey;
  RSAPublicKey? _publicKey;
  String? _cachedPublicKeyPem;
  Encrypter? _cachedRsaDecrypter;
  String? _deviceId;

  // Bounded LRU caches for 120fps zero-jank chat scrolling & sending on Web & Mobile
  final LinkedHashMap<String, String> _decryptedMessageCache =
      LinkedHashMap<String, String>();
  final LinkedHashMap<String, Encrypter> _recipientRsaEncrypterCache =
      LinkedHashMap<String, Encrypter>();

  bool get isInitialized =>
      _privateKey != null && _publicKey != null && _deviceId != null;

  String? get publicKeyPem {
    if (_publicKey == null) return null;
    return _cachedPublicKeyPem ??= _encodePublicKeyToPem(_publicKey!);
  }

  String? get deviceId => _deviceId;

  bool _isInitializing = false;

  /// Wipe transient decrypted plaintext caches from RAM on logout.
  void clearMemoryCaches() {
    _decryptedMessageCache.clear();
    _recipientRsaEncrypterCache.clear();
  }

  Future<void> initializeKeys({String? userScope}) async {
    if (isInitialized) {
      if (publicKeyPem != null) {
        unawaited(_uploadPublicKeyIfNeeded(publicKeyPem!, userScope: userScope));
      }
      return;
    }
    if (_isInitializing) return;
    _isInitializing = true;

    try {
      final results = await Future.wait<String?>([
        _secureStorage.read(key: _privateKeyStorageKey),
        _secureStorage.read(key: _publicKeyStorageKey),
        _secureStorage.read(key: _deviceIdStorageKey),
      ]);

      final privKeyString = results[0];
      final pubKeyString = results[1];
      _deviceId = results[2];

      if (_deviceId == null || _deviceId!.isEmpty) {
        _deviceId = const Uuid().v4();
        await _secureStorage.write(key: _deviceIdStorageKey, value: _deviceId);
      }

      if (privKeyString != null && pubKeyString != null) {
        await _loadExistingPemKeys(privKeyString, pubKeyString);
      } else {
        await generateNewKeyPair();
      }

      if (_publicKey != null && publicKeyPem != null) {
        // Upload asynchronously without blocking UI or caller
        unawaited(
          _uploadPublicKeyIfNeeded(publicKeyPem!, userScope: userScope),
        );
      }
    } catch (e) {
      debugPrint('EncryptionService init error: $e');
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> _loadExistingPemKeys(String privPem, String pubPem) async {
    if (kIsWeb) {
      // Yield one frame slice before quick ASN.1 parse (~1ms) so animations stay 60/120fps
      await Future<void>.delayed(Duration.zero);
      _privateKey = _parsePrivateKeyFromPem(privPem);
      _publicKey = _parsePublicKeyFromPem(pubPem);
    } else {
      // Offload ASN.1 DER parsing onto a real OS background Isolate on Mobile/Desktop,
      // transferring only primitive hex strings across isolate boundary.
      final hexMap = await Isolate.run(
        () => _parsePemToHexIsolate(privPem, pubPem),
      );
      _publicKey = RSAPublicKey(
        BigInt.parse(hexMap['n']!, radix: 16),
        BigInt.parse(hexMap['e']!, radix: 16),
      );
      _privateKey = RSAPrivateKey(
        BigInt.parse(hexMap['n']!, radix: 16),
        BigInt.parse(hexMap['d']!, radix: 16),
        BigInt.parse(hexMap['p']!, radix: 16),
        BigInt.parse(hexMap['q']!, radix: 16),
      );
    }
    _cachedPublicKeyPem = pubPem;
    _cachedRsaDecrypter = Encrypter(
      RSA(privateKey: _privateKey, encoding: RSAEncoding.OAEP),
    );
  }

  Future<void> _uploadPublicKeyIfNeeded(
    String pem, {
    String? userScope,
  }) async {
    try {
      final fingerprint =
          '${userScope ?? "default"}:${_deviceId ?? ""}:${pem.hashCode}';
      final lastUploaded = await _secureStorage.read(
        key: _uploadedFingerprintKey,
      );
      if (lastUploaded == fingerprint) {
        return;
      }

      await uploadPublicKey(pem);
      await _secureStorage.write(
        key: _uploadedFingerprintKey,
        value: fingerprint,
      );
    } catch (_) {}
  }

  Future<void> uploadPublicKey(String pem) async {
    try {
      final futures = <Future<dynamic>>[
        ApiService.put('user/public-key', {'public_key': pem}),
        if (_deviceId != null)
          ApiService.post('user/devices', {
            'device_id': _deviceId,
            'public_key': pem,
          }),
      ];
      await Future.wait(futures);
    } catch (_) {
      // Ignore API failure as state remains safely persisted locally.
    }
  }

  Future<void> generateNewKeyPair() async {
    String pubPem;
    String privPem;

    if (kIsWeb) {
      // 1. Primary path on Web: Native C++ / BoringSSL Web Crypto API (~20ms, 0ms UI freeze!)
      final webJwk = await generateRsa2048JwkPlatform();
      if (webJwk != null) {
        final pub = RSAPublicKey(webJwk['n']!, webJwk['e']!);
        final priv = RSAPrivateKey(
          webJwk['n']!,
          webJwk['d']!,
          webJwk['p']!,
          webJwk['q']!,
        );
        // Yield microtask before ASN.1 PEM serialization (~1ms)
        await Future<void>.delayed(Duration.zero);
        pubPem = RsaKeyHelper().encodePublicKeyToPemPKCS1(pub);
        privPem = RsaKeyHelper().encodePrivateKeyToPemPKCS1(priv);
        _publicKey = pub;
        _privateKey = priv;
      } else {
        // Fallback only for non-secure http:// contexts lacking crypto.subtle
        final fallback = _generateRSAKeyPairIsolate();
        pubPem = fallback['public']!;
        privPem = fallback['private']!;
        _publicKey = _parsePublicKeyFromPem(pubPem);
        _privateKey = _parsePrivateKeyFromPem(privPem);
      }
    } else {
      // 2. Mobile / Desktop path: True OS background Isolate via Isolate.run (0ms UI jank!)
      final generated = await Isolate.run(_generateRSAKeyPairWithHexIsolate);
      pubPem = generated['publicPem']!;
      privPem = generated['privatePem']!;
      _publicKey = RSAPublicKey(
        BigInt.parse(generated['n']!, radix: 16),
        BigInt.parse(generated['e']!, radix: 16),
      );
      _privateKey = RSAPrivateKey(
        BigInt.parse(generated['n']!, radix: 16),
        BigInt.parse(generated['d']!, radix: 16),
        BigInt.parse(generated['p']!, radix: 16),
        BigInt.parse(generated['q']!, radix: 16),
      );
    }

    _cachedPublicKeyPem = pubPem;
    _cachedRsaDecrypter = Encrypter(
      RSA(privateKey: _privateKey, encoding: RSAEncoding.OAEP),
    );

    await Future.wait([
      _secureStorage.write(key: _privateKeyStorageKey, value: privPem),
      _secureStorage.write(key: _publicKeyStorageKey, value: pubPem),
    ]);
  }

  /// Encrypts a message using a one-time AES-256-GCM key, then wraps it with each receiver's RSA-2048 OAEP key.
  Map<String, dynamic> encryptMessageForMultipleDevices(
    String plainText,
    List<Map<String, dynamic>> devices,
  ) {
    if (!isInitialized) throw Exception('EncryptionService not initialized');

    // 1. Generate one-time AES key (32 bytes = 256 bits) and IV (16 bytes)
    final aesKey = Key.fromSecureRandom(32);
    final iv = IV.fromSecureRandom(16);

    // 2. Encrypt the message with AES-GCM
    final encrypter = Encrypter(AES(aesKey, mode: AESMode.gcm));
    final encryptedMessage = encrypter.encrypt(plainText, iv: iv);

    // Concatenate IV + AES Key to wrap together (16 + 32 = 48 bytes)
    final keyData = Uint8List(48)
      ..setRange(0, 16, iv.bytes)
      ..setRange(16, 48, aesKey.bytes);

    // 3. Wrap AES key with each receiver's cached RSA-OAEP encrypter
    final messageKeys = <Map<String, String>>[];
    for (final device in devices) {
      try {
        final deviceId = device['device_id'] as String?;
        final pubKeyPem = device['public_key'] as String?;
        if (deviceId == null || pubKeyPem == null) continue;

        final rsaEncrypter = _getOrCreateRecipientEncrypter(pubKeyPem);
        final encryptedKey = rsaEncrypter.encryptBytes(keyData);

        messageKeys.add({
          'device_id': deviceId,
          'encrypted_key': encryptedKey.base64,
        });
      } catch (_) {
        // Silently skip malformed device key
      }
    }

    return {
      'encryption_version': 1,
      'ciphertext': encryptedMessage.base64,
      'iv': iv.base64,
      'message_keys': messageKeys,
    };
  }

  /// Decrypts a message using our RSA-OAEP private key + AES-256-GCM with O(1) LRU frame cache.
  String? decryptMessageMultiDevice(
    String ciphertextBase64,
    String ivBase64,
    String encryptedKeyBase64,
  ) {
    if (!isInitialized) return null;

    final cacheKey =
        '$ivBase64:${ciphertextBase64.length}:${ciphertextBase64.hashCode}:${encryptedKeyBase64.hashCode}';
    final cached = _decryptedMessageCache.remove(cacheKey);
    if (cached != null) {
      // Promote to most-recently-used
      _decryptedMessageCache[cacheKey] = cached;
      return cached;
    }

    try {
      final rsaDecrypter = _cachedRsaDecrypter ??= Encrypter(
        RSA(privateKey: _privateKey, encoding: RSAEncoding.OAEP),
      );
      final keyData = rsaDecrypter.decryptBytes(
        Encrypted.fromBase64(encryptedKeyBase64),
      );

      // KeyData is 16 bytes IV + 32 bytes Key = 48 bytes
      if (keyData.length != 48) return null;

      final iv = IV(Uint8List.fromList(keyData.sublist(0, 16)));
      final aesKey = Key(Uint8List.fromList(keyData.sublist(16, 48)));

      if (iv.base64 != ivBase64) return null;

      final encrypter = Encrypter(AES(aesKey, mode: AESMode.gcm));
      final plain = encrypter.decrypt(
        Encrypted.fromBase64(ciphertextBase64),
        iv: iv,
      );

      if (_decryptedMessageCache.length >= _maxDecryptedCacheEntries) {
        _decryptedMessageCache.remove(_decryptedMessageCache.keys.first);
      }
      _decryptedMessageCache[cacheKey] = plain;
      return plain;
    } catch (_) {
      return null;
    }
  }

  Encrypter _getOrCreateRecipientEncrypter(String pubKeyPem) {
    final existing = _recipientRsaEncrypterCache.remove(pubKeyPem);
    if (existing != null) {
      _recipientRsaEncrypterCache[pubKeyPem] = existing;
      return existing;
    }

    final receiverPubKey = _parsePublicKeyFromPem(pubKeyPem);
    final encrypter = Encrypter(
      RSA(publicKey: receiverPubKey, encoding: RSAEncoding.OAEP),
    );
    if (_recipientRsaEncrypterCache.length >= _maxParsedRecipientCacheEntries) {
      _recipientRsaEncrypterCache.remove(_recipientRsaEncrypterCache.keys.first);
    }
    _recipientRsaEncrypterCache[pubKeyPem] = encrypter;
    return encrypter;
  }

  RSAPublicKey _parsePublicKeyFromPem(String pem) {
    return RSAKeyParser().parse(pem) as RSAPublicKey;
  }

  RSAPrivateKey _parsePrivateKeyFromPem(String pem) {
    return RSAKeyParser().parse(pem) as RSAPrivateKey;
  }

  String _encodePublicKeyToPem(RSAPublicKey key) {
    return RsaKeyHelper().encodePublicKeyToPemPKCS1(key);
  }
}

Map<String, String> _generateRSAKeyPairIsolate() {
  final pair = _generateRawRsa2048Pair();
  final pub = pair.publicKey as RSAPublicKey;
  final priv = pair.privateKey as RSAPrivateKey;

  return {
    'public': RsaKeyHelper().encodePublicKeyToPemPKCS1(pub),
    'private': RsaKeyHelper().encodePrivateKeyToPemPKCS1(priv),
  };
}

Map<String, String> _generateRSAKeyPairWithHexIsolate() {
  final pair = _generateRawRsa2048Pair();
  final pub = pair.publicKey as RSAPublicKey;
  final priv = pair.privateKey as RSAPrivateKey;

  return {
    'publicPem': RsaKeyHelper().encodePublicKeyToPemPKCS1(pub),
    'privatePem': RsaKeyHelper().encodePrivateKeyToPemPKCS1(priv),
    'n': pub.modulus!.toRadixString(16),
    'e': pub.exponent!.toRadixString(16),
    'd': priv.privateExponent!.toRadixString(16),
    'p': priv.p!.toRadixString(16),
    'q': priv.q!.toRadixString(16),
  };
}

crypto.AsymmetricKeyPair<crypto.PublicKey, crypto.PrivateKey>
    _generateRawRsa2048Pair() {
  final secureRandom = FortunaRandom();
  final random = Random.secure();
  final seeds = List<int>.generate(32, (_) => random.nextInt(256));
  secureRandom.seed(crypto.KeyParameter(Uint8List.fromList(seeds)));

  // Enforce minimum NIST/OWASP ASVS RSA-2048 on both Web and Mobile
  const bitLength = 2048;
  final keyGen = RSAKeyGenerator()
    ..init(
      crypto.ParametersWithRandom(
        RSAKeyGeneratorParameters(BigInt.parse('65537'), bitLength, 64),
        secureRandom,
      ),
    );

  return keyGen.generateKeyPair();
}

Map<String, String> _parsePemToHexIsolate(String privPem, String pubPem) {
  final priv = RSAKeyParser().parse(privPem) as RSAPrivateKey;
  final pub = RSAKeyParser().parse(pubPem) as RSAPublicKey;
  return {
    'n': pub.modulus!.toRadixString(16),
    'e': pub.exponent!.toRadixString(16),
    'd': priv.privateExponent!.toRadixString(16),
    'p': priv.p!.toRadixString(16),
    'q': priv.q!.toRadixString(16),
  };
}
