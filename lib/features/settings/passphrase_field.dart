import 'package:flutter/material.dart';

import '../../core/theme/app_icons.dart';

/// A hidden text field with a button to show what was typed. The keyboard is
/// told not to learn or suggest from it.
class PassphraseField extends StatefulWidget {
  const PassphraseField({
    super.key,
    required this.controller,
    required this.label,
    this.error,
    this.enabled = true,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final bool enabled;
  final VoidCallback? onSubmitted;

  @override
  State<PassphraseField> createState() => _PassphraseFieldState();
}

class _PassphraseFieldState extends State<PassphraseField> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        enabled: widget.enabled,
        obscureText: !_shown,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        keyboardType: TextInputType.visiblePassword,
        onSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: widget.error,
          suffixIcon: IconButton(
            tooltip: _shown ? 'Hide passphrase' : 'Show passphrase',
            icon: Icon(_shown ? AppIcons.eyeOff : AppIcons.eye),
            onPressed: () => setState(() => _shown = !_shown),
          ),
        ),
      );
}
