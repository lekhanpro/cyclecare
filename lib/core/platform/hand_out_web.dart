import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'hand_out.dart';

bool get _hasShareSheet =>
    (web.window.navigator as JSObject).has('share') &&
    (web.window.navigator as JSObject).has('canShare');

Future<HandOutResult> _share(web.ShareData data) async {
  try {
    await web.window.navigator.share(data).toDart;
    return HandOutResult.given;
  } catch (error) {
    final name = (error as JSObject).getProperty<JSAny?>('name'.toJS);
    return switch (name.dartify()) {
      'AbortError' => HandOutResult.closed,
      'NotAllowedError' => HandOutResult.needsTap,
      _ => HandOutResult.missing,
    };
  }
}

Future<HandOutResult> giveFile(
  Uint8List bytes,
  String name,
  String mime,
) async {
  // A copy with nothing else around it: [bytes] may be a part of a larger
  // buffer.
  final part = Uint8List.fromList(bytes).toJS;
  if (defaultTargetPlatform == TargetPlatform.iOS && _hasShareSheet) {
    final data = web.ShareData(
      files: [
        web.File([part].toJS, name, web.FilePropertyBag(type: mime)),
      ].toJS,
    );
    if (web.window.navigator.canShare(data)) {
      final result = await _share(data);
      if (result != HandOutResult.missing) return result;
    }
  }
  final url = web.URL.createObjectURL(
    web.Blob([part].toJS, web.BlobPropertyBag(type: mime)),
  );
  final link = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = name
    ..style.display = 'none';
  web.document.body!.append(link);
  link.click();
  link.remove();
  // The browser reads the address after this returns.
  Future<void>.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
  return HandOutResult.given;
}

Future<HandOutResult> giveText(String text, String? title) async {
  if (!_hasShareSheet) return HandOutResult.missing;
  final result = await _share(
    title == null
        ? web.ShareData(text: text)
        : web.ShareData(text: text, title: title),
  );
  return result;
}
