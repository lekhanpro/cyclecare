import 'package:flutter/material.dart';

/// The app's own mark, the same one as on the home screen of the phone.
/// Decorative: the app is named in words beside it.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      'assets/brand/cyclecare-mark-256.png',
      width: size,
      height: size,
    ),
  );
}
