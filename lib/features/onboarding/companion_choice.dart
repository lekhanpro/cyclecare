import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../pet/pet_models.dart';
import '../pet/pet_provider.dart';

/// Whether the person wants a companion. True until they say otherwise, so
/// nobody who already has one loses it.
final companionEnabledProvider =
    AsyncNotifierProvider<CompanionEnabledNotifier, bool>(
      CompanionEnabledNotifier.new,
    );

class CompanionEnabledNotifier extends AsyncNotifier<bool> {
  static const storageKey = 'cc.companion.enabled';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(storageKey) ?? true;

  Future<void> set(bool enabled) async {
    await future; // A load still running would overwrite this.
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(storageKey, enabled)) {
      throw StateError('Could not save your companion choice.');
    }
    state = AsyncData(enabled);
  }
}

/// The name each character arrives with.
String companionDefaultName(PetType type) => switch (type) {
  PetType.bunny => 'Luna',
  PetType.cat => 'Miso',
  PetType.bear => 'Maple',
  PetType.fox => 'Pip',
};

/// Saves the companion chosen at first run or in Settings. Null means no
/// companion. This is the only place either screen writes one.
Future<void> saveCompanionChoice(
  T Function<T>(ProviderListenable<T>) read,
  PetType? type,
) async {
  await read(companionEnabledProvider.notifier).set(type != null);
  if (type == null) return;
  final before = await read(petProvider.future);
  final pet = read(petProvider.notifier);
  await pet.setPetType(type);
  // A name the person chose themselves moves along with them.
  if (PetType.values.map(companionDefaultName).contains(before.name)) {
    await pet.setPetName(companionDefaultName(type));
  }
}
