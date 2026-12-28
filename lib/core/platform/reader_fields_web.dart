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
      // A box can be swapped for a new one while somebody types. Only when
      // no box has the focus a moment later has it really gone.
      Timer(const Duration(milliseconds: 80), () {
        if (_isField(web.document.activeElement)) return;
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
