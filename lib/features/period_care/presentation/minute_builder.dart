import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';

/// Builds with the time now, and again twice a minute while it can be seen. On
/// another tab, under another page or in the background nothing runs.
class MinuteBuilder extends ConsumerStatefulWidget {
  const MinuteBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<MinuteBuilder> createState() => _MinuteBuilderState();
}

class _MinuteBuilderState extends ConsumerState<MinuteBuilder>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = true;
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _run();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _awake = state == AppLifecycleState.resumed;
    _run();
    if (_awake && mounted) setState(() {});
  }

  void _run() {
    _timer?.cancel();
    _timer = _visible && _awake
        ? Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}))
        : null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, ref.read(clockProvider)());
}
