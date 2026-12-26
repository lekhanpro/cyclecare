// After a loss, a birth or in a pregnancy nothing is about cycles.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/patterns/patterns.dart';
import 'package:cyclecare/features/patterns/presentation/patterns_screen.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/self_care/presentation/movement_screen.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _cyclic = RegExp(
  'cycle|period|fertil|ovulat|pregnan|baby|babies|your year',
  caseSensitive: false,
);

void main() {
  testWidgets('Insights after a loss is not about cycles', (tester) async {
    final c = await openApp(tester, AppRoutes.insights, {
      ...patternsSeed(),
      ...ended(birth: false, days: 0),
      'cc.log.hide_private.v1': true,
    });
    expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
    expect(find.text('Everything you recorded before is kept.'), findsOne);
    expect(key('insights-report'), findsOneWidget);
    expect(wordsOn(tester), isNot(matches(_cyclic)));
    // What is left opens, and is as quiet.
    await tapOn(tester, key('go-${PatternRoutes.patterns}'));
    expect(
      wordsOn(tester, within: find.byType(PatternsScreen)),
      isNot(matches(_cyclic)),
    );
    await closeApp(tester);
  });

  testWidgets('Insights after a loss asks for nothing', (tester) async {
    for (final prefs in [
      homeSeed(cycleDay: 23, extra: ended(birth: false, days: 6)),
      {...ShotSeed.empty(), ...ended(birth: false, days: 6)},
    ]) {
      await openApp(tester, AppRoutes.insights, prefs);
      expect(find.text('Everything you recorded before is kept.'), findsOne);
      expect(wordsOn(tester), isNot(matches(_cyclic)));
      await closeApp(tester);
    }
  });

  testWidgets('Insights in pregnancy and after a birth asks for no cycles', (
    tester,
  ) async {
    for (final state in [
      <String, Object>{'cc.preg.active': true},
      ended(birth: true),
    ]) {
      await openApp(tester, AppRoutes.insights, {
        ...homeSeed(cycleDay: 60, lengths: const [28]),
        ...state,
      });
      expect(find.text('How regular your cycles are'), findsNothing);
      expect(find.text('When symptoms come'), findsNothing);
      await closeApp(tester);
    }
  });

  testWidgets('What goes together speaks of the cycle only where there is '
      'one', (tester) async {
    for (final (state, quiet) in [
      (<String, Object>{}, false),
      (<String, Object>{'cc.preg.active': true}, true),
      (ended(birth: true, days: 0), true),
      (ended(birth: false, days: 0), true),
    ]) {
      await openApp(tester, PatternRoutes.patterns, {
        ...patternsSeed(),
        ...state,
      });
      expect(find.text('How this is worked out'), findsOneWidget);
      expect(
        find.textContaining('follow your cycle'),
        quiet ? findsNothing : findsOneWidget,
      );
      await closeApp(tester);
    }
  });

  testWidgets('no year story on Home or in Insights after a loss', (
    tester,
  ) async {
    for (final route in [AppRoutes.home, AppRoutes.insights]) {
      await openApp(tester, route, {
        ...patternsSeed(),
        ...ended(birth: false, days: 0),
      });
      expect(key('go-${PatternRoutes.yourYear}'), findsNothing);
      expect(find.byType(YourYearCard), findsNothing);
      expect(find.textContaining('Your year'), findsNothing);
      await closeApp(tester);
    }
  });

  testWidgets('Relax promises the page its movement row opens', (tester) async {
    for (final (state, suits) in [
      (<String, Object>{}, true),
      (<String, Object>{'cc.preg.active': true}, false),
      (ended(birth: true), false),
      (ended(birth: false), false),
    ]) {
      await openApp(tester, '/relax', {...ShotSeed.empty(), ...state});
      expect(find.byType(RelaxScreen), findsOneWidget);
      expect(find.textContaining('Four easy'), suits ? findsOne : findsNothing);
      await tapOn(
        tester,
        find.text(suits ? 'Gentle movement' : 'Move a little'),
      );
      expect(
        find.byType(MovementScreen),
        suits ? findsOneWidget : findsNothing,
      );
      await closeApp(tester);
    }
  });

  testWidgets('the positions never open where they do not suit', (
    tester,
  ) async {
    await openApp(tester, '/relax', {
      ...ShotSeed.empty(),
      'cc.preg.active': true,
    });
    MovementScreen.open(tester.element(find.byType(RelaxScreen)));
    await settleShot(tester);
    expect(find.byType(MovementScreen), findsNothing);
    expect(find.text('Move a little'), findsWidgets);
    await closeApp(tester);
  });
}
