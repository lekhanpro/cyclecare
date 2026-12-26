// Every weekly picture on one sheet. Runs only with --dart-define=SHOTS=true.
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/pregnancy/domain/week_object.dart';
import 'package:cyclecare/features/pregnancy/presentation/week_object_art.dart';
import 'package:flutter/material.dart';

import 'shot_harness.dart';

void main() {
  for (final dark in [false, true]) {
    final shot = 'life-week-objects-${dark ? 'dark' : 'light'}';
    testShot(shot, (tester) async {
      await pumpShotScreen(
        tester,
        Builder(
          builder: (context) => ColoredBox(
            color: AppTone.peach.of(context).surface,
            child: GridView.count(
              padding: const EdgeInsets.all(12),
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 200 / 170,
              children: [
                for (final object in WeekObject.values)
                  WeekObjectArt(
                    object: object,
                    ink: AppTone.peach.of(context).ink,
                  ),
              ],
            ),
          ),
        ),
        dark: dark,
        width: 760,
        height: 1160,
      );
      await captureShot(tester, shot);
    });
  }
}
