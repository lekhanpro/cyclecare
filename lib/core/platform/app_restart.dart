import 'package:flutter/widgets.dart';

/// Rebuilds the whole app from nothing, as if it had just been opened.
///
/// Used after a restore, an undo or an erase: dozens of providers cache what
/// they read at startup, and refreshing them one by one would sooner or later
/// miss one and write old records back over the new ones.
class AppRestart extends StatefulWidget {
  const AppRestart({super.key, required this.builder});

  final WidgetBuilder builder;

  /// Restarts the app around [context]. Does nothing in a tree without an
  /// [AppRestart], such as a single screen under test.
  static void of(BuildContext context) =>
      context.findAncestorStateOfType<_AppRestartState>()?._restart();

  @override
  State<AppRestart> createState() => _AppRestartState();
}

class _AppRestartState extends State<AppRestart> {
  Key _key = UniqueKey();

  void _restart() => setState(() => _key = UniqueKey());

  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: _key,
        child: Builder(builder: widget.builder),
      );
}
