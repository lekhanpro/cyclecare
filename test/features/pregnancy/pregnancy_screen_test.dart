import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/pregnancy/application/appointments_controller.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/pregnancy/domain/help_guidance.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/pregnancy/presentation/contraction_timer_screen.dart';
import 'package:cyclecare/features/pregnancy/presentation/help_screen.dart';
import 'package:cyclecare/features/pregnancy/presentation/pregnancy_lists_view.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final today = DateTime(2026, 12, 26);
  late TestWorld world;
  setUp(() => world = TestWorld(today.add(const Duration(hours: 10))));

  Map<String, Object> pregnant(int week, [int day = 0]) => {
    'cc.preg.active': true,
    'cc.preg.dueDate': addCalendarDays(
      today,
      280 - week * 7 - day,
    ).toIso8601String(),
  };

  testWidgets('the help card is pinned near the top and opens offline', (
    tester,
  ) async {
    seed(extra: pregnant(20, 3));
    await pumpScreen(tester, world.container(), const PregnancyScreen());
    expect(find.text('20 weeks + 3 days'), findsOneWidget);
    expect(find.textContaining('25.6 cm head to heel'), findsOneWidget);
    await tapOn(tester, find.byKey(const ValueKey('help-card')));
    expect(find.text('Changes in your sight'), findsOneWidget);
    expect(find.text('Save my maternity number'), findsOneWidget);
    await tapOn(tester, find.text('Save my maternity number'));
    await tester.enterText(find.byType(TextField), '020 7946 0000');
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Save'));
    expect(find.text('Call 020 7946 0000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('movement starts at 16 weeks and never counts', (tester) async {
    seed(extra: pregnant(15, 6));
    await pumpScreen(tester, world.container(), const PregnancyScreen());
    expect(find.text('Your baby’s movements'), findsNothing);

    seed(extra: pregnant(30));
    await tester.pumpWidget(const SizedBox());
    await pumpScreen(
      tester,
      world.container(),
      const PregnancyScreen(),
      size: const Size(390, 2400),
    );
    expect(find.text('Your baby’s movements'), findsOneWidget);
    expect(find.textContaining('no set number'), findsOneWidget);
    expect(find.textContaining('10 reached'), findsNothing);
    await tapOn(tester, find.byKey(const ValueKey('movement-different')));
    expect(find.text('Call now if you have any of these'), findsOneWidget);
  });

  testWidgets('ending a pregnancy shows support and nothing about a baby', (
    tester,
  ) async {
    seed(extra: pregnant(11));
    final container = world.container();
    await pumpScreen(tester, container, const PregnancyScreen());
    await tapOn(tester, find.byKey(const ValueKey('stop-pregnancy')));
    await tapOn(tester, find.byKey(const ValueKey('ending-ended')));
    await tapOn(tester, find.text('Continue'));
    expect(find.text(EndedPregnancyCopy.title), findsOneWidget);
    expect(find.text('Miscarriage UK'), findsOneWidget);
    expect(
      find.textContaining(RegExp('baby|week ', caseSensitive: false)),
      findsNothing,
    );
    expect(container.read(postpartumProvider).requireValue!.birth, isFalse);
    await scrollThrough(tester);
  });

  testWidgets('after a birth: bleeding, feeding, mood and first period', (
    tester,
  ) async {
    seed(extra: pregnant(39, 5));
    final container = world.container();
    await pumpScreen(
      tester,
      container,
      const PregnancyScreen(),
      size: const Size(390, 3200),
    );
    await tapOn(tester, find.byKey(const ValueKey('stop-pregnancy')));
    await tapOn(tester, find.byKey(const ValueKey('ending-birth')));
    await tapOn(tester, find.text('Continue'));
    expect(find.text('Born today'), findsOneWidget);

    await tapOn(tester, find.text('Large clots'));
    expect(find.text('This may need a call'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Close this may need a call'));

    await tapOn(tester, find.text('Both'));
    await tapOn(tester, find.text('Write how you feel'));
    await tester.enterText(find.byType(TextField), 'Tired but all right');
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Save'));
    final records = container.read(postpartumRecordsProvider).requireValue;
    expect(records.feeding, FeedingType.mixed);
    expect(records.moodNotes.single.text, 'Tired but all right');
    expect(records.bleedingNotes.single.bleeding, BleedingAmount.clots);
    expect(find.textContaining('from 3 weeks after birth'), findsOneWidget);
    expect(find.byKey(const ValueKey('first-period')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an appointment keeps its questions and reminder', (
    tester,
  ) async {
    seed(extra: pregnant(12));
    final container = world.container();
    await pumpScreen(
      tester,
      container,
      const PregnancyScreen(),
      size: const Size(390, 2400),
    );
    await tapOn(tester, find.text('Add appointment'));
    await tapOn(tester, find.text('Ultrasound scan'));
    await tapOn(tester, find.text('Are my medicines safe to continue?'));
    await tapOn(tester, find.text('Save appointment'));
    final saved = container.read(appointmentsProvider).single;
    expect(saved.title, 'Ultrasound scan');
    expect(saved.questions, ['Are my medicines safe to continue?']);
    expect(world.reminders.scheduled[saved.id], DateTime(2027, 1, 1, 10));
    expect(find.textContaining('1 question to ask'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dates are editable from the pregnancy page', (tester) async {
    seed(extra: pregnant(12));
    await pumpScreen(
      tester,
      world.container(),
      const PregnancyScreen(),
      size: const Size(390, 2600),
    );
    await tapOn(tester, find.byKey(const ValueKey('edit-pregnancy-dates')));
    expect(find.text('Change your dates'), findsWidgets);
    expect(find.text('IVF, day 5'), findsOneWidget);
    expect(find.text('12 weeks + 0 days'), findsWidgets);
  });

  for (final dark in [false, true]) {
    for (final (name, extra, screen) in [
      ('setup', <String, Object>{}, const PregnancyScreen()),
      ('week 30', pregnant(30), const PregnancyScreen()),
      ('past the due date', pregnant(42, 5), const PregnancyScreen()),
      ('help', pregnant(30), const PregnancyHelpScreen()),
      ('bag', pregnant(30), const HospitalBagScreen()),
      ('preferences', pregnant(30), const BirthPreferencesScreen()),
      (
        'after birth',
        <String, Object>{
          'cc.life.postpartum_since': '2026-12-01T00:00:00.000',
          'cc.life.postpartum_birth': true,
        },
        const PregnancyScreen(),
      ),
      ('contractions', <String, Object>{}, const ContractionTimerScreen()),
    ]) {
      testWidgets('$name fits 320 px at 200% text, dark: $dark', (
        tester,
      ) async {
        seed(extra: extra);
        await pumpScreen(
          tester,
          world.container(),
          screen,
          scale: 2,
          dark: dark,
          size: const Size(320, 900),
        );
        await scrollThrough(tester);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
