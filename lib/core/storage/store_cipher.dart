import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// One preference: its full key, the shared_preferences type name, the value.
typedef StoreEntry = ({String key, String type, Object value});

/// Bytes that do not belong to this key, or were changed or cut short.
class StoreDamaged implements Exception {
  const StoreDamaged();

  @override
  String toString() => 'StoreDamaged';
}

/// Seals single preferences with AES-256-GCM.
///
/// Layout: `CCS1` | flags | 12-byte nonce | ciphertext | 16-byte tag. The
/// header and the file name are authenticated too, so a sealed file cannot be
/// moved to another key's place. Values are compressed first: health records
/// are repetitive JSON, and a smaller plaintext keeps start-up quick.
class StoreCipher {
  StoreCipher(List<int> masterKey)
      : assert(masterKey.length == keyLength),
        _encryptionKey = _derive(masterKey, 'cyclecare store encryption v1'),
        _nameKey = _derive(masterKey, 'cyclecare store names v1'),
        fingerprint = base64Url.encode(
          _derive(masterKey, 'cyclecare store fingerprint v1').sublist(0, 12),
        );

  static const int keyLength = 32;
  static const int _nonceLength = 12;
  static const int _tagLength = 16;
  static const int _headerLength = 5;
  static const int _flagGzip = 1;
  static final Uint8List _magic = ascii.encode('CCS1');

  /// Above this, sealing moves off the UI isolate.
  static const int isolateThreshold = 48 * 1024;

  final Uint8List _encryptionKey;
  final Uint8List _nameKey;

  /// Identifies the key without revealing it, so a wrong key is told apart
  /// from damaged files.
  final String fingerprint;

  static Uint8List generateKey() => randomBytes(keyLength);

  static Uint8List randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  static Uint8List _derive(List<int> key, String purpose) => Uint8List.fromList(
        crypto.Hmac(crypto.sha256, key).convert(utf8.encode(purpose)).bytes,
      );

  /// The file name for [key]. A keyed hash: names such as "pain_entries" say
  /// something about a person even when the contents cannot be read.
  String fileName(String key) => crypto.Hmac(crypto.sha256, _nameKey)
      .convert(utf8.encode(key))
      .toString()
      .substring(0, 40);

  Future<Uint8List> seal(StoreEntry entry) {
    final key = _encryptionKey;
    final name = fileName(entry.key);
    final value = entry.value;
    if (value is String && value.length > isolateThreshold) {
      return Isolate.run(() => _seal(key, name, entry));
    }
    return _seal(key, name, entry);
  }

  Future<StoreEntry> open(String name, Uint8List bytes) {
    final key = _encryptionKey;
    if (bytes.length > isolateThreshold) {
      return Isolate.run(() => _open(key, name, bytes));
    }
    return _open(key, name, bytes);
  }

  static Future<Uint8List> _seal(
    Uint8List key,
    String name,
    StoreEntry entry,
  ) async {
    final plain = utf8.encode(
      jsonEncode({'k': entry.key, 't': entry.type, 'v': entry.value}),
    );
    final compress = plain.length > 512;
    final header = Uint8List(_headerLength)
      ..setAll(0, _magic)
      ..[4] = compress ? _flagGzip : 0;
    final box = await DartAesGcm.with256bits().encrypt(
      compress ? gzip.encode(plain) : plain,
      secretKey: SecretKey(key),
      nonce: randomBytes(_nonceLength),
      aad: [...header, ...ascii.encode(name)],
    );
    return (BytesBuilder(copy: false)
          ..add(header)
          ..add(box.nonce)
          ..add(box.cipherText)
          ..add(box.mac.bytes))
        .toBytes();
  }

  static Future<StoreEntry> _open(
    Uint8List key,
    String name,
    Uint8List bytes,
  ) async {
    if (bytes.length < _headerLength + _nonceLength + _tagLength) {
      throw const StoreDamaged();
    }
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) throw const StoreDamaged();
    }
    const bodyStart = _headerLength + _nonceLength;
    final bodyEnd = bytes.length - _tagLength;
    try {
      final clear = await DartAesGcm.with256bits().decrypt(
        SecretBox(
          Uint8List.sublistView(bytes, bodyStart, bodyEnd),
          nonce: Uint8List.sublistView(bytes, _headerLength, bodyStart),
          mac: Mac(Uint8List.sublistView(bytes, bodyEnd)),
        ),
        secretKey: SecretKey(key),
        aad: [
          ...Uint8List.sublistView(bytes, 0, _headerLength),
          ...ascii.encode(name),
        ],
      );
      final plain = bytes[4] & _flagGzip != 0 ? gzip.decode(clear) : clear;
      final decoded = jsonDecode(utf8.decode(plain)) as Map<String, Object?>;
      final type = decoded['t']! as String;
      return (
        key: decoded['k']! as String,
        type: type,
        value: typedValue(type, decoded['v']!),
      );
    } catch (_) {
      throw const StoreDamaged();
    }
  }
}

/// Restores the Dart type JSON cannot carry: whole doubles and string lists.
Object typedValue(String type, Object value) => switch (type) {
      'Bool' => value as bool,
      'Int' => value as int,
      'Double' => (value as num).toDouble(),
      'String' => value as String,
      'StringList' => List<String>.of((value as List).cast<String>()),
      _ => throw FormatException('Unknown preference type $type'),
    };

/// The shared_preferences type name for [value], or null when it cannot be
/// stored.
String? typeNameOf(Object? value) => switch (value) {
      bool() => 'Bool',
      int() => 'Int',
      double() => 'Double',
      String() => 'String',
      List() when value.every((item) => item is String) => 'StringList',
      _ => null,
    };
