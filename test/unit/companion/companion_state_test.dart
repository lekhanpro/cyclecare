import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/pet/application/companion_providers.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_provider.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'fixtures.dart';

const _key = 'cc.companion.v2';

class _FailingStore extends InMemorySharedPreferencesStore {
  _FailingStore(super.data) : super.withData();
  bool fail = false;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (fail && key == 'flutter.$_key') return false;
    return super.setValue(valueType, key, value);
  }
}

void main() {
  Future<ProviderContainer> start(Map<String, Object> stored) async {
    SharedPreferences.setMockInitialValues(stored);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => today)],
    );
    addTearDown(container.dispose);
    await container.read(cycleTrackerControllerProvider.future);
    await container.read(petProvider.future);
    return container;
  }

  CompanionState state(ProviderContainer c) =>
      c.read(petProvider).requireValue;

  Future<Map<String, dynamic>> saved() async =>
      jsonDecode(
            (await SharedPreferences.getInstance()).getString(_key)!,
          )
          as Map<String, dynamic>;

  String logs(int days) => jsonEncode([
    for (var i = 1; i <= days; i++)
      DailyLog(date: ago(i), mood: 'Calm').toJson(),
  ]);

  Map<String, Object> old(String type, String name, {int logged = 0}) => {
    'cc.pet.v1': jsonEncode({
      'type': type,
      'name': name,
      'xp': 320,
      'level': 7,
      'happiness': 82,
      'streak': 0,
      'achievements': ['level_5'],
    }),
    if (logged > 0) 'cyclecare.daily_logs.v1': logs(logged),
  };

  group('from the first version', () {
    test('all four stored display names find their character', () async {
      for (final (stored, type) in const [
        ('Bunny', PetType.bunny),
        ('Kitty', PetType.cat),
        ('Bear', PetType.bear),
        ('Foxy', PetType.fox),
      ]) {
        final c = await start(old(stored, 'Biscuit'));
        expect(state(c).type, type);
        expect(state(c).name, 'Biscuit');
        expect(state(c).introSeen, isFalse);
        expect((await saved())['type'], type.id);
      }
    });

    test('a cat called Luna is asked about, never renamed', () async {
      final c = await start(old('Kitty', 'Luna'));
      expect(state(c).name, 'Luna');
      expect(state(c).type, PetType.cat);
    });

    test('history brings found things with it, up to eight', () async {
      var c = await start(old('Bear', 'Maple', logged: 7));
      expect(state(c).found, ['pebble', 'acorn', 'button']);
      c = await start(old('Bear', 'Maple', logged: 90));
      expect(state(c).found, hasLength(8));
      expect(state(c).importedMoments, 36);
      expect(state(c).since, today);
    });

    test('the old record is left alone and levels are not carried', () async {
      final before = old('Foxy', 'Pip', logged: 3);
      final c = await start(before);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cc.pet.v1'), before['cc.pet.v1']);
      final json = jsonEncode(state(c).toJson());
      for (final gone in ['xp', 'level', 'happiness', 'streak']) {
        expect(json, isNot(contains(gone)));
      }
    });

    test('someone new is asked nothing and gets Luna', () async {
      final c = await start({});
      expect(state(c).introSeen, isTrue);
      expect(state(c).type, PetType.bunny);
      expect(state(c).found, isEmpty);
    });

    test('"no companion" from first run is kept', () async {
      final c = await start({'cc.companion.enabled': false});
      expect(state(c).visible, isFalse);
    });
  });

  test('records that cannot be read are kept aside, never fatal', () async {
    for (final bad in ['{not json', '[]', '{"version":9}', '{"version":2}']) {
      final c = await start({_key: bad});
      expect(state(c).type, PetType.bunny);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cc.companion.corrupt'), bad);
    }
    final c = await start({'cc.pet.v1': 'nonsense'});
    expect(state(c).name, 'Luna');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cc.companion.corrupt'), 'nonsense');
  });

  test('everything survives a restart', () {
    final full = CompanionState(
      type: PetType.fox,
      name: 'Ember',
      visibility: CompanionVisibility.quiet,
      motion: CompanionMotion.pause,
      notesEnabled: false,
      since: today,
      importedMoments: 6,
      bonus: const {'2026-12-25': 3},
      found: const ['pebble', 'acorn'],
      placed: const {0: 'acorn', 5: 'pebble'},
      pendingFind: 'button',
      noteHistory: const {'sleep': '2026-12-24'},
      questDay: '2026-12-26',
      questShown: const ['window'],
      questHistory: const {'window': '2026-12-26'},
      questDone: true,
      lastVisit: '2026-12-26',
      introSeen: false,
    );
    final json = jsonEncode(full.toJson());
    expect(
      jsonEncode(CompanionState.fromJson(jsonDecode(json)).toJson()),
      json,
    );
  });

  test('the choice made at first run is saved in one write', () async {
    var c = await start({});
    await c
        .read(petProvider.notifier)
        .saveCompanionChoice(PetType.bear, name: '  Bruno ');
    c.invalidate(petProvider);
    expect((await c.read(petProvider.future)).name, 'Bruno');
    expect(state(c).type, PetType.bear);

    c = await start({});
    await c.read(petProvider.notifier).saveCompanionChoice(PetType.fox);
    expect(state(c).name, 'Pip', reason: 'the usual name comes along');
    await c.read(petProvider.notifier).saveCompanionChoice(null);
    expect(state(c).visible, isFalse);
    expect(state(c).type, PetType.fox, reason: 'kept, in case of a change');
    await c.read(petProvider.notifier).saveCompanionChoice(PetType.cat);
    expect(state(c).visible, isTrue);
    await c
        .read(petProvider.notifier)
        .saveCompanionChoice(PetType.cat, hidden: true);
    expect(state(c).visible, isFalse);
  });

  test('changing character keeps a name the person gave', () async {
    final c = await start({});
    final pet = c.read(petProvider.notifier);
    await pet.setPetType(PetType.cat);
    expect(state(c).name, 'Miso');
    await pet.setPetName('Biscuit');
    await pet.setPetType(PetType.bear);
    expect(state(c).name, 'Biscuit');
    await pet.setPetName('   ');
    expect(state(c).name, 'Maple');
  });

  test('a find waits for the next visit, one at a time', () async {
    final c = await start({'cyclecare.daily_logs.v1': logs(0)});
    final pet = c.read(petProvider.notifier);
    final tracker = c.read(cycleTrackerControllerProvider.notifier);
    for (var i = 0; i < 3; i++) {
      await tracker.saveLog(DailyLog(date: ago(i), mood: 'Calm'));
    }
    expect(state(c).pendingFind, isNull, reason: 'nothing on the spot');
    await pet.visit(c.read(companionDayProvider)!);
    expect(state(c).pendingFind, 'pebble');
    await pet.visit(c.read(companionDayProvider)!);
    expect(state(c).pendingFind, 'pebble', reason: 'it waits');
    await pet.keepFind();
    expect(state(c).found, ['pebble']);
    await pet.visit(c.read(companionDayProvider)!);
    expect(state(c).pendingFind, 'acorn');
    await pet.keepFind();

    await tracker.deleteLog(today);
    await pet.visit(c.read(companionDayProvider)!);
    expect(state(c).found, ['pebble', 'acorn']);
    expect(state(c).pendingFind, isNull);
  });

  test('breathing and a small thing count once a day', () async {
    final c = await start({});
    final pet = c.read(petProvider.notifier);
    final day = c.read(companionDayProvider)!;
    await Future.wait([
      pet.breathed(),
      pet.breathed(),
      pet.didSmallThing(day),
      pet.didSmallThing(day),
    ]);
    expect(state(c).bonus, {dayKey(today): 3});
  });

  test('a thing stands in one place, and a place holds one thing', () async {
    final c = await start({
      _key: jsonEncode(
        const CompanionState(found: ['pebble', 'acorn']).toJson(),
      ),
    });
    final pet = c.read(petProvider.notifier);
    await pet.place('pebble', 0);
    await pet.place('pebble', 2);
    expect(state(c).placed, {2: 'pebble'});
    await pet.place('acorn', 2);
    expect(state(c).placed, {2: 'acorn'});
    await pet.place('teapot', 1);
    expect(state(c).placed, {2: 'acorn'}, reason: 'not found yet');
    await pet.place('acorn', 6);
    expect(state(c).placed, {2: 'acorn'}, reason: 'there are six places');
    await pet.putAway('acorn');
    expect(state(c).placed, isEmpty);
  });

  test('deleting the records forgets every date, not the companion', () async {
    final c = await start({
      'cyclecare.daily_logs.v1': logs(4),
      _key: jsonEncode(
        CompanionState(
          type: PetType.cat,
          name: 'Miso',
          found: const ['pebble', 'acorn'],
          placed: const {1: 'acorn'},
          bonus: const {'2026-12-25': 3},
          noteHistory: const {'sleep': '2026-12-24'},
          questDay: '2026-12-25',
          questShown: const ['window'],
          questHistory: const {'window': '2026-12-25'},
          lastVisit: '2026-12-25',
        ).toJson(),
      ),
    });
    await c.read(cycleTrackerControllerProvider.notifier).deleteAllData();
    await pumpEventQueue();
    final after = await saved();
    expect(after['name'], 'Miso');
    expect(after['found'], ['pebble', 'acorn']);
    expect(after['placed'], {'1': 'acorn'});
    // The one date left is today, when it started over.
    after.remove('since');
    expect(jsonEncode(after), isNot(contains('2026-')));
    expect(after['importedMoments'], 3);
  });

  test('resetting the garden view clears finds and nothing else', () async {
    final c = await start(old('Bear', 'Maple', logged: 20));
    final pet = c.read(petProvider.notifier);
    await pet.place('acorn', 0);
    await pet.resetGardenView();
    expect(state(c).found, isEmpty);
    expect(state(c).placed, isEmpty);
    expect(state(c).name, 'Maple');
    // They are not all handed straight back.
    await pet.visit(c.read(companionDayProvider)!);
    expect(state(c).pendingFind, isNull);
    expect(
      c.read(cycleTrackerControllerProvider).requireValue.logs,
      hasLength(20),
    );
  });

  test('a write that fails is not shown as saved', () async {
    final store = _FailingStore({});
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesStorePlatform.instance = store;
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => today)],
    );
    addTearDown(c.dispose);
    await c.read(petProvider.future);
    final pet = c.read(petProvider.notifier);
    store.fail = true;
    await expectLater(pet.setPetName('Ghost'), throwsStateError);
    expect(state(c).name, 'Luna');
    store.fail = false;
    await pet.setPetName('Casper');
    expect(state(c).name, 'Casper');
  });

  test('only what the companion can see is greeted', () async {
    final c = await start({});
    c.listen(savedRecordProvider, (_, _) {});
    final tracker = c.read(cycleTrackerControllerProvider.notifier);
    await tracker.saveLog(DailyLog(date: today, libido: 'High'));
    expect(c.read(savedRecordProvider), 0);
    await tracker.saveLog(
      DailyLog(date: today, libido: 'High', mood: 'Calm'),
    );
    expect(c.read(savedRecordProvider), 1);
    await tracker.selectDate(ago(3));
    expect(c.read(savedRecordProvider), 1);
    await tracker.saveLog(DailyLog(date: ago(3), mood: 'Sad'));
    expect(c.read(savedRecordProvider), 2);
  });
}
