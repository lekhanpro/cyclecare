import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// Runs [work] off the UI isolate. In a browser it runs in place.
Future<T> runApart<T>(Future<T> Function() work) => Isolate.run(work);

Future<Uint8List> gzipPack(List<int> bytes) async =>
    Uint8List.fromList(gzip.encode(bytes));

/// Throws a [FormatException] when [bytes] are not gzip or unpack to more
/// than [limit], so a small crafted file cannot fill the memory.
Future<Uint8List> gzipUnpack(List<int> bytes, {int? limit}) async {
  if (limit == null) return Uint8List.fromList(gzip.decode(bytes));
  final out = BytesBuilder(copy: false);
  final sink = gzip.decoder.startChunkedConversion(_Limited(out, limit));
  const step = 64 * 1024;
  for (var i = 0; i < bytes.length; i += step) {
    sink.add(bytes.sublist(i, min(i + step, bytes.length)));
  }
  sink.close();
  return out.takeBytes();
}

class _Limited implements Sink<List<int>> {
  _Limited(this._out, this._limit);

  final BytesBuilder _out;
  final int _limit;

  @override
  void add(List<int> data) {
    if (_out.length + data.length > _limit) {
      throw const FormatException('Too large');
    }
    _out.add(data);
  }

  @override
  void close() {}
}

/// AES-256-GCM. Returns the ciphertext with its 16-byte tag at the end.
Future<Uint8List> aesSeal(
  List<int> key,
  List<int> nonce,
  List<int> clear,
  List<int> authenticated,
) async {
  final box = await DartAesGcm.with256bits().encrypt(
    clear,
    secretKey: SecretKey(key),
    nonce: nonce,
    aad: authenticated,
  );
  return (BytesBuilder(copy: false)
        ..add(box.cipherText)
        ..add(box.mac.bytes))
      .toBytes();
}

/// Opens what [aesSeal] made. Throws when anything about it was changed.
Future<List<int>> aesOpen(
  List<int> key,
  List<int> nonce,
  Uint8List sealed,
  List<int> authenticated,
) {
  final end = sealed.length - 16;
  return DartAesGcm.with256bits().decrypt(
    SecretBox(
      Uint8List.sublistView(sealed, 0, end),
      nonce: nonce,
      mac: Mac(Uint8List.sublistView(sealed, end)),
    ),
    secretKey: SecretKey(key),
    aad: authenticated,
  );
}
