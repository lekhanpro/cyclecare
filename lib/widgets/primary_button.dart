import 'package:flutter/material.dart';

import 'glass_button.dart';

/// The app's main action button: [GlassButton] with the constructor most
/// screens already use.
///
///  * default: the accent capsule;
///  * [outlined]: the clear glass capsule, beside a prominent one;
///  * [destructive]: the danger capsule, or danger ink on glass.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.outlined = false,
    this.destructive = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool outlined;
  final bool destructive;
  final bool expand;

  @override
  Widget build(BuildContext context) => GlassButton(
    label: label,
    onPressed: onPressed,
    icon: icon,
    expand: expand,
    state: loading ? GlassButtonState.loading : GlassButtonState.idle,
    kind: switch ((outlined, destructive)) {
      (false, false) => GlassButtonKind.primary,
      (true, false) => GlassButtonKind.glass,
      (false, true) => GlassButtonKind.destructive,
      (true, true) => GlassButtonKind.destructiveGlass,
    },
  );
}
