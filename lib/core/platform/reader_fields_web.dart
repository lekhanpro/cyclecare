import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

bool _isField(web.Element? element) =>
    element?.getAttribute('data-semantics-role') == 'text-field';

/// With a screen reader on, Flutter types into real boxes of the page. When
/// the reader moves on, such a box loses the browser's focus, but Flutter's
/// own field keeps believing that it has it. Coming back then changes nothing
/// for Flutter: the keyboard is there and what is typed goes nowhere, and the
/// next change of the field ends in an error inside the engine
/// (SemanticsTextEditingStrategy.applyConfiguration, Flutter 3.41).
/// So Flutter is told as well.
void watchReaderFields() {
  web.document.addEventListener(
    'focusout',
    (web.FocusEvent event) {
      final left = event.target;
      if (!left.isA<web.Element>() || !_isField(left as web.Element)) return;
      final box = left;
      // While somebody types, Flutter may swap the box for a new one, and on a
      // slow phone the new one takes a while. Then the old one is no longer in
      // the page. Only a box that is still there was really left.
      Timer(const Duration(milliseconds: 300), () {
        if (!box.isConnected || _isField(web.document.activeElement)) return;
        // Another app or the browser's own bars: it comes back by itself.
        if (!web.document.hasFocus()) return;
        final focus = FocusManager.instance.primaryFocus;
        if (focus?.context?.widget is EditableText ||
            focus?.context?.findAncestorWidgetOfExactType<EditableText>() !=
                null) {
          focus!.unfocus();
        }
      });
    }.toJS,
  );
}
