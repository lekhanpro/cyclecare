import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/relax/application/relax_audio.dart';
import 'package:cyclecare/features/relax/domain/relax_sound.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shots/shot_harness.dart';
import 'fake_relax_audio.dart';

void main() {
  setUpAll(loadShotFonts);

  Future<FakeRelaxAudio> open(
    WidgetTester tester, {
    bool canPlay = true,
  }) async {
    final audio = FakeRelaxAudio(canPlay: canPlay);
    await pumpShotScreen(
      tester,
      const RelaxScreen(),
      height: 2200,
      overrides: [
        relaxAudioProvider.overrideWithValue(audio),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 22, 0)),
      ],
    );
    return audio;
  }

  Finder sound(RelaxSound s) => find.byKey(ValueKey('relax-sound-${s.id}'));

  testWidgets('mixes up to three sounds, plays, pauses and remembers', (
    tester,
  ) async {
    final audio = await open(tester);
    expect(find.text('Pick a sound'), findsOneWidget);
    for (final s in RelaxSound.values) {
      expect(find.text(s.title), findsWidgets);
    }

    await tester.tap(sound(RelaxSound.rain));
    await tester.tap(sound(RelaxSound.softHum));
    await tester.tap(sound(RelaxSound.fireplace));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('relax-volume-rain')), findsOneWidget);
    expect(find.byKey(const ValueKey('relax-volume-soft_hum')), findsOneWidget);

    // A fourth is refused and says why.
    await tester.tap(sound(RelaxSound.waves));
    await tester.pump();
    expect(find.textContaining('Three at a time'), findsOneWidget);
    expect(find.byKey(const ValueKey('relax-volume-waves')), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // The 30 minute timer is chosen by default; play.
    await tester.tap(find.byKey(const ValueKey('relax-play')));
    await tester.pumpAndSettle();
    expect(audio.calls, ['play']);
    expect(audio.lastMix!.layers, hasLength(3));
    expect(audio.lastMix!.timerMinutes, 30);
    expect(find.textContaining('Fades out by'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    // A call takes the sound.
    audio.emit(
      const RelaxAudioEvent(
        RelaxPlayback.paused,
        reason: RelaxInterruption.otherAudio,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('a call or another app'), findsWidgets);
    expect(find.text('Play again'), findsOneWidget);

    // Changing the timer while it plays starts it again from now.
    await tester.tap(find.text('60 min'));
    await tester.pumpAndSettle();
    expect(audio.lastRestart, isTrue);

    await tester.tap(find.byKey(const ValueKey('relax-stop')));
    await tester.pumpAndSettle();
    expect(audio.calls.last, 'stop');

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('cc.relax.mix.v1')!) as Map;
    expect(saved['timer'], 60);
    expect((saved['sounds'] as List).map((s) => (s as Map)['id']), [
      'rain',
      'soft_hum',
      'fireplace',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every control is named and large enough', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    await tester.tap(sound(RelaxSound.waves));
    await tester.pumpAndSettle();
    final node = tester.getSemantics(sound(RelaxSound.waves));
    expect(node.label, contains('Waves'));
    expect(node.flagsCollection.isSelected, Tristate.isTrue);
    expect(find.bySemanticsLabel('Waves volume'), findsOneWidget);
    // The shared SegmentedTabs reports 40 high segments inside its 48 high
    // box, so the targets of this feature are measured one by one.
    for (final key in [
      'relax-sound-waves',
      'relax-sound-rain',
      'relax-play',
      'relax-volume-waves',
    ]) {
      final size = tester.getSize(find.byKey(ValueKey(key)));
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
    }
    for (final row in ['Breathing', 'Gentle movement']) {
      expect(
        tester
            .getSize(
              find.ancestor(of: find.text(row), matching: find.byType(ListRow)),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
    }
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('says so where sounds cannot play, and keeps the rest', (
    tester,
  ) async {
    await open(tester, canPlay: false);
    expect(find.text('Sounds play on Android'), findsOneWidget);
    await tester.tap(sound(RelaxSound.rain));
    await tester.pumpAndSettle();
    final play = tester.widget<PrimaryButton>(
      find.byKey(const ValueKey('relax-play')),
    );
    expect(play.onPressed, isNull);
    expect(find.text('Breathing'), findsOneWidget);
    expect(find.text('Gentle movement'), findsOneWidget);
  });
}
