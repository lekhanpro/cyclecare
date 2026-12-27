import 'package:flutter/material.dart';

import '../domain/app_look.dart';

/// An app icon as a launcher draws it, in the rounded square most phones use.
class LookPicture extends StatelessWidget {
  const LookPicture(this.look, {super.key, this.size = 64});

  final AppLook look;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shape = ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(size * 0.56),
    );
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          shadows: const [
            BoxShadow(
              color: Color(0x29332D31),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: shape),
          child: Image.asset(
            look.picture,
            width: size,
            height: size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}
