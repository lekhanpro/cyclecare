import 'package:cyclecare/features/partner/application/partner_about_notes.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lines = {
  AboutLine.drink: 'Strong tea',
  AboutLine.notThis: 'Do not tell me to relax',
};

PartnerSnapshot _snapshot(PartnerShareSettings settings) =>
    buildPartnerSnapshot(
      prediction: null,
      todayLog: null,
      options: PartnerSharingOptions.fromSettings(settings),
      ownerName: '',
      now: DateTime(2026, 12, 26, 9),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('lines are trimmed, cut and read without what is unknown', () {
    final written = AboutLine.write({
      AboutLine.film: '  Paddington  ',
      AboutLine.music: '   ',
      AboutLine.treat: 'x' * 200,
    });
    expect(written.keys, ['treat', 'film']);
    expect(written['film'], 'Paddington');
    expect(written['treat'], hasLength(AboutLine.maxLength));
    expect(AboutLine.read({'film': 'Up', 'later': 'x', 'music': 4}), {
      AboutLine.film: 'Up',
    });
    expect(AboutLine.read('nonsense'), isEmpty);
  });

  test('nothing is sent until it is typed, and never while paused', () {
    final agreed = DateTime(2026, 11);
    final typed = PartnerShareSettings(
      categories: const {PartnerCategory.about},
      about: _lines,
      consentedAt: agreed,
    );
    expect(
      PartnerShareSettings.suggestedCategories,
      isNot(contains(PartnerCategory.about)),
    );
    expect(_snapshot(typed).about, _lines);
    expect(_snapshot(typed).toJson()['am'], {
      'drink': 'Strong tea',
      'notThis': 'Do not tell me to relax',
    });
    for (final off in [
      typed.copyWith(categories: {PartnerCategory.help}),
      typed.copyWith(paused: true),
      typed.copyWith(consentedAt: null),
      typed.copyWith(about: const {}),
    ]) {
      expect(_snapshot(off).about, isNull);
      expect(_snapshot(off).toJson(), isNot(contains('am')));
    }
  });

  test('a code and the stored settings carry them there and back', () {
    final now = DateTime(2026, 12, 26);
    final code = encodeShareCode(
      PartnerSnapshot(
        createdAt: now,
        expiresAt: DateTime(2027),
        about: _lines,
      ),
    );
    expect(decodeShareCode(code, now: now).about, _lines);
    final settings = PartnerShareSettings.decode(
      const PartnerShareSettings(about: _lines).encode(),
    )!;
    expect(settings.about, _lines);
    // An older message, and one with an empty list, are simply not shared.
    for (final extra in [
      <String, Object>{},
      {'am': <String, Object>{}},
    ]) {
      final snapshot = PartnerSnapshot.fromJson({'c': 0, 'x': 1, ...extra});
      expect(snapshot.about, isNull);
    }
  });

  test('writing a line shares it, emptying them all stops that', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(partnerShareSettingsProvider.notifier);
    await notifier.setAbout(_lines);
    PartnerShareSettings now() =>
        container.read(partnerShareSettingsProvider).requireValue;
    expect(now().categories, {PartnerCategory.about});
    expect(now().isSharing, isFalse, reason: 'still needs to agree');
    await notifier.withdraw();
    expect(now().categories, isEmpty);
    expect(now().about, _lines, reason: 'the words are kept for next time');
    await notifier.setAbout(const {AboutLine.film: ' '});
    expect(now().about, isEmpty);
    expect(now().categories, isEmpty);
    await notifier.setAbout(_lines);
    await notifier.withdraw(forgetWords: true);
    expect(now().about, isEmpty);
  });

  test('a partner’s own notes stay with one dashboard', () async {
    var container = ProviderContainer();
    PartnerAboutNotesController notes() =>
        container.read(partnerAboutNotesProvider.notifier);
    Future<PartnerAboutNotes> saved() =>
        container.read(partnerAboutNotesProvider.future);

    await notes().save(noCodeDashboard, _lines);
    container.dispose();
    container = ProviderContainer();
    addTearDown(() => container.dispose());
    expect(await saved(), {noCodeDashboard: _lines});

    // Connecting takes them along, and what is there already wins.
    await notes().save('live:1', {AboutLine.drink: 'Coffee'});
    await notes().bring('live:1');
    expect(await saved(), {
      'live:1': {..._lines, AboutLine.drink: 'Coffee'},
    });
    await notes().save('live:2', _lines);
    await notes().forget('live:1');
    expect(await saved(), {'live:2': _lines});
    await notes().forget('live:2');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PartnerAboutNotesController.storageKey), isNull);
  });

  test('unreadable notes cost nothing else', () async {
    SharedPreferences.setMockInitialValues({
      PartnerAboutNotesController.storageKey: '{broken',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(await container.read(partnerAboutNotesProvider.future), isEmpty);
  });
}
