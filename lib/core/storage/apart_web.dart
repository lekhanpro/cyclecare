import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

// Part of the pdf package, and always resolved with it.
// ignore: depend_on_referenced_packages
import 'package:archive/archive.dart';
// Part of Flutter's own web plugins, and always resolved with them.
// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

/// A browser has one thread for the app, so [work] runs in place.
Future<T> runApart<T>(Future<T> Function() work) => work();

bool get _streams =>
    globalContext.has('CompressionStream') &&
    globalContext.has('DecompressionStream');

Future<Uint8List> gzipPack(List<int> bytes) async {
  if (!_streams) return const GZipEncoder().encodeBytes(bytes);
  return _through(bytes, web.CompressionStream('gzip') as JSObject, null);
}

/// Throws a [FormatException] when [bytes] are not gzip or unpack to more
/// than [limit].
Future<Uint8List> gzipUnpack(List<int> bytes, {int? limit}) async {
  try {
    if (_streams) {
      return await _through(
        bytes,
        web.DecompressionStream('gzip') as JSObject,
        limit,
      );
    }
    // Browsers from before 2023. The size at the end of the file is read
    // first; a file that lies about it fails the check after unpacking.
    if (limit != null && bytes.length >= 4) {
      final tail = ByteData.sublistView(
        Uint8List.fromList(bytes.sublist(bytes.length - 4)),
      );
      if (tail.getUint32(0, Endian.little) > limit) {
        throw const FormatException('Too large');
      }
    }
    return const GZipDecoder().decodeBytes(bytes, verify: true);
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException('Not gzip');
  }
}

Future<Uint8List> _through(List<int> bytes, JSObject pair, int? limit) async {
  final source = web.Blob(<JSAny>[_js(bytes)].toJS).stream();
  final reader =
      source
              .pipeThrough(pair as web.ReadableWritablePair)
              .getReader()
          as web.ReadableStreamDefaultReader;
  final out = BytesBuilder(copy: false);
  while (true) {
    final part = await reader.read().toDart;
    if (part.done) break;
    out.add((part.value! as JSUint8Array).toDart);
    if (limit != null && out.length > limit) {
      await reader.cancel().toDart;
      throw const FormatException('Too large');
    }
  }
  return out.takeBytes();
}

/// A copy that owns its whole buffer: a view would hand the browser, and
/// IndexedDB, everything around it as well.
JSUint8Array _js(List<int> bytes) => Uint8List.fromList(bytes).toJS;

JSObject _gcm(List<int> nonce, List<int> authenticated) => JSObject()
  ..['name'] = 'AES-GCM'.toJS
  ..['iv'] = _js(nonce)
  ..['additionalData'] = _js(authenticated);

Future<web.CryptoKey> _key(List<int> key, String use) => web
    .window
    .crypto
    .subtle
    .importKey('raw', _js(key), 'AES-GCM'.toJS, false, <JSString>[use.toJS].toJS)
    .toDart;

/// AES-256-GCM. Returns the ciphertext with its 16-byte tag at the end.
Future<Uint8List> aesSeal(
  List<int> key,
  List<int> nonce,
  List<int> clear,
  List<int> authenticated,
) async {
  final sealed = await web.window.crypto.subtle
      .encrypt(
        _gcm(nonce, authenticated),
        await _key(key, 'encrypt'),
        _js(clear),
      )
      .toDart;
  return (sealed! as JSArrayBuffer).toDart.asUint8List();
}

/// Opens what [aesSeal] made. Throws when anything about it was changed.
Future<List<int>> aesOpen(
  List<int> key,
  List<int> nonce,
  Uint8List sealed,
  List<int> authenticated,
) async {
  final clear = await web.window.crypto.subtle
      .decrypt(
        _gcm(nonce, authenticated),
        await _key(key, 'decrypt'),
        _js(sealed),
      )
      .toDart;
  return (clear! as JSArrayBuffer).toDart.asUint8List();
}
