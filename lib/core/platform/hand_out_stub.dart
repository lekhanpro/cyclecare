import 'dart:typed_data';

import 'hand_out.dart';

Future<HandOutResult> giveFile(Uint8List bytes, String name, String mime) =>
    throw UnsupportedError('Only in a browser');

Future<HandOutResult> giveText(String text, String? title) =>
    throw UnsupportedError('Only in a browser');
