import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pet/pet_models.dart';
import '../pet/pet_provider.dart';

/// Whether the person wants a companion. Read from the companion's own record,
/// which is the only place it is kept.
final companionEnabledProvider = FutureProvider<bool>((ref) {
  final companion = ref.watch(petProvider).valueOrNull;
  return companion?.visible ??
      ref.watch(petProvider.future).then((state) => state.visible);
});

/// Saves the companion chosen at first run or in Settings. Null means no
/// companion.
Future<void> saveCompanionChoice(
  T Function<T>(ProviderListenable<T>) read,
  PetType? type,
) async {
  await read(petProvider.future);
  await read(petProvider.notifier).saveCompanionChoice(type);
}
