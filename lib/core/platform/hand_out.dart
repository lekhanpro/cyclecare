import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/widgets.dart';
import '../theme/cyclecare_theme.dart';
import 'hand_out_stub.dart' if (dart.library.js_interop) 'hand_out_web.dart';

/// How the browser took a file or a text.
enum HandOutResult {
  /// It is in the share sheet's hands, or in the downloads.
  given,

  /// The person closed the share sheet.
  closed,

  /// The tap was too long ago: the browser wants a new one.
  needsTap,

  /// This browser has no share sheet.
  missing,
}

/// Files and texts that leave the app, in a browser.
///
/// An iPhone gets its share sheet, where "Save to Files" is: a download from a
/// home screen app opens a preview without a way to keep it. Every other
/// browser downloads. Android and iOS builds do not come here.
class HandOut {
  HandOut._();

  /// Set by the app, for the second tap.
  static GlobalKey<NavigatorState>? navigator;

  /// False when the person closed the share sheet.
  static Future<bool> file(
    Uint8List bytes, {
    required String name,
    required String mime,
  }) async {
    final first = await giveFile(bytes, name, mime);
    if (first != HandOutResult.needsTap) return first != HandOutResult.closed;
    // Making the file took longer than a tap counts for. It is finished, so
    // the next tap has nothing to wait for.
    final context = navigator?.currentContext;
    if (context == null || !context.mounted) return false;
    final given = await showAppSheet<bool>(
      context: context,
      title: 'Your file is ready',
      child: Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$name\n\nTap once more to choose where it goes. '
              '“Save to Files” keeps it on this phone.',
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              key: const ValueKey('hand-out-again'),
              label: 'Save or share',
              icon: AppIcons.share,
              onPressed: () async {
                final again = await giveFile(bytes, name, mime);
                if (sheet.mounted) {
                  Navigator.of(sheet).pop(again == HandOutResult.given);
                }
              },
            ),
          ],
        ),
      ),
    );
    return given ?? false;
  }

  /// Opens the share sheet, or copies the text where there is none. False when
  /// the person closed the sheet.
  static Future<bool> text(String text, {String? title}) async {
    final result = await giveText(text, title);
    if (result == HandOutResult.closed) return false;
    if (result == HandOutResult.given) return true;
    await Clipboard.setData(ClipboardData(text: text));
    final context = navigator?.currentContext;
    if (context != null && context.mounted) {
      showAppToast(context, message: 'Copied. Paste it into a message.');
    }
    return true;
  }
}
