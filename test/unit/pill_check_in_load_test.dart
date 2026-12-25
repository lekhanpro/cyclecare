import 'dart:convert';

import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a check-in made before the history loaded keeps the history', () async {
    const key = BirthControlCheckInsNotifier.storageKey;
    final past = {'2099-01-01': true, '2099-01-02': false};
    SharedPreferences.setMockInitialValues({key: jsonEncode(past)});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Nothing has read the provider yet: this is what a notification tap does.
    await container
        .read(birthControlCheckInsProvider.notifier)
        .setStatus(DateTime(2099, 1, 3), CheckInStatus.taken);

    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString(key)!), {...past, '2099-01-03': true});
  });
}
