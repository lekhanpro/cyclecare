// Relax, courses, a course day and fact or myth.
// Run with --dart-define=SHOTS=true; writes build/shots/relax-*.png and
// build/shots/courses-*.png. A picture shows layout only, not behaviour.
import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/courses/domain/course_catalog.dart';
import 'package:cyclecare/features/courses/presentation/course_day_screen.dart';
import 'package:cyclecare/features/courses/presentation/course_screen.dart';
import 'package:cyclecare/features/courses/presentation/courses_screen.dart';
import 'package:cyclecare/features/courses/presentation/facts_screen.dart';
import 'package:cyclecare/features/relax/application/relax_audio.dart';
import 'package:cyclecare/features/relax/domain/relax_sound.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/relax/fake_relax_audio.dart';
import 'shot_harness.dart';

void main() {
  for (final (mode, dark, width, height, scale) in const [
    ('light', false, 390.0, 1900.0, 1.0),
    ('dark', true, 390.0, 1900.0, 1.0),
    ('320-large', false, 320.0, 4200.0, 2.0),
  ]) {
    final clock = clockProvider.overrideWithValue(
      () => DateTime(2026, 12, 26, 22, 10),
    );
    Future<void> show(WidgetTester tester, Widget screen, {FakeRelaxAudio? audio}) =>
        pumpShotScreen(
          tester,
          screen,
          dark: dark,
          width: width,
          height: height,
          textScale: scale,
          overrides: [
            clock,
            relaxAudioProvider.overrideWithValue(audio ?? FakeRelaxAudio()),
          ],
        );

    testShot('relax $mode', (tester) async {
      final audio = FakeRelaxAudio();
      await show(tester, const RelaxScreen(), audio: audio);
      await captureShot(tester, 'relax-empty-$mode');
      for (final sound in [RelaxSound.rain, RelaxSound.fireplace]) {
        await tester.tap(find.byKey(ValueKey('relax-sound-${sound.id}')));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('relax-play')));
      await tester.pumpAndSettle();
      await captureShot(tester, 'relax-playing-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('courses $mode', (tester) async {
      await show(tester, const CoursesScreen());
      await tester.tap(find.byKey(const ValueKey('fact-answer-Myth')));
      await tester.pumpAndSettle();
      await captureShot(tester, 'courses-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('course $mode', (tester) async {
      await show(tester, const CourseScreen(course: easierPeriods));
      await captureShot(tester, 'courses-course-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('course day $mode', (tester) async {
      await show(tester, const CourseDayScreen(course: eatingAndIron, day: 3));
      await captureShot(tester, 'courses-day-$mode');
      await show(
        tester,
        CourseDayScreen(
          key: const ValueKey('activity'),
          course: eatingAndIron,
          day: 3,
          page: eatingAndIron.days[3].pages.length,
        ),
      );
      await captureShot(tester, 'courses-day-activity-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('facts $mode', (tester) async {
      await show(tester, const FactsScreen());
      await captureShot(tester, 'courses-facts-$mode');
      expect(tester.takeException(), isNull);
    });
  }
}
