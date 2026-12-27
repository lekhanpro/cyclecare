import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pet/pet_provider.dart';
import '../../pet/presentation/breathe_screen.dart';
import '../../self_care/presentation/self_care_screen.dart';

/// "Breathe" from outside the app: with the companion, or in Self-care for
/// somebody who hid it.
class BreatheEntry extends ConsumerWidget {
  const BreatheEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(petProvider)) {
        AsyncData(:final value) when value.visible => const BreatheScreen(),
        AsyncLoading() => const SizedBox.shrink(),
        _ => const SelfCareScreen(),
      };
}
