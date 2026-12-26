// First period mode offers nothing about sex, contraception, getting pregnant
// or ovulation.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/courses/application/courses_controller.dart';
import 'package:cyclecare/features/courses/domain/course.dart';
import 'package:cyclecare/features/courses/presentation/courses_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _banned = RegExp(
  'fertil|contracept|pregnan|sexual|after sex|during sex|ovulat',
  caseSensitive: false,
);

void main() {
  testWidgets('the Library, and search still finds it', (tester) async {
    await openApp(tester, AppRoutes.education, {
      ...patternsSeed(),
      ...firstPeriodsOn,
    });
    expect(find.text('Start here'), findsOneWidget);
    for (final subject in [
      'fertility',
      'contraception',
      'sexualHealth',
      'pregnancy',
    ]) {
      expect(key('subject-$subject'), findsNothing);
    }
    expect(find.text('Emergency Contraception'), findsNothing);
    await tester.enterText(find.byType(TextField), 'emergency contraception');
    await settleShot(tester);
    expect(find.text('Emergency Contraception'), findsOneWidget);
    await closeApp(tester);

    await openApp(tester, AppRoutes.education, patternsSeed());
    expect(key('subject-fertility'), findsOneWidget);
    await closeApp(tester);
  });

  // The only two lines that may name sex: what to tell a doctor, and when to
  // see one. Everything around them is help a young person needs.
  const help = [
    'Mention pain during sex, or when peeing or pooing.',
    'So is bleeding after sex. A doctor can find the cause.',
  ];
  String withoutHelp(String text) =>
      help.fold(text, (text, line) => text.replaceAll(line, ''));

  testWidgets('courses and fact cards', (tester) async {
    final c = await openApp(tester, '/courses', {
      ...ShotSeed.empty(),
      ...firstPeriodsOn,
    });
    expect(find.byType(CoursesScreen), findsOneWidget);
    final courses = c.read(offeredCoursesProvider);
    expect(courses, hasLength(5));
    expect([for (final c in courses) c.id], contains(CourseId.doctorAboutPain));
    for (final course in courses) {
      for (final day in course.days) {
        expect(
          withoutHelp(
            [day.title, for (final page in day.pages) page.text].join('\n'),
          ),
          isNot(matches(_banned)),
          reason: '${course.title}, ${day.title}',
        );
      }
    }
    final facts = c.read(factsProvider);
    expect([for (final f in facts) f.id], contains('between-periods'));
    for (final card in facts) {
      expect(
        withoutHelp('${card.statement} ${card.why}'),
        isNot(matches(_banned)),
      );
    }
    await closeApp(tester);

    final all = await openApp(tester, '/courses', ShotSeed.empty());
    expect(all.read(offeredCoursesProvider), hasLength(6));
    expect(all.read(factsProvider).length, greaterThan(facts.length));
    await closeApp(tester);
  });

  testWidgets('the tools on Home', (tester) async {
    await openApp(
      tester,
      AppRoutes.home,
      homeSeed(cycleDay: 23, extra: firstPeriodsOn),
    );
    final tools = await toolsOnHome(tester);
    expect(tools, containsAll(['library', 'products', 'relax', 'courses']));
    expect(tools, isNot(contains('contraception')));
    expect(tools, isNot(contains('pregnancy')));
    await closeApp(tester);
  });

  testWidgets('Settings and its search, unless a method is recorded', (
    tester,
  ) async {
    for (final (extra, contraception, rest) in [
      (<String, Object>{}, true, true),
      (firstPeriodsOn, false, false),
      (
        {...firstPeriodsOn, 'cc.bc.method': BirthControlMethod.implant.name},
        true,
        false,
      ),
    ]) {
      await openApp(tester, AppRoutes.settings, {
        ...ShotSeed.empty(),
        ...extra,
      }, height: 5000);
      Matcher shown(bool on) => on ? findsOneWidget : findsNothing;
      Finder row(String title) => find.widgetWithText(ListRow, title);
      expect(row('Contraception'), shown(contraception));
      expect(row('Pregnancy'), shown(rest));
      await tapOn(tester, key('settings-search'));
      for (final (words, title, on) in [
        ('due date', 'Pregnancy', rest),
        ('birth control', 'Contraception', contraception),
        ('fertility hide', 'Fertile window', rest),
      ]) {
        await tester.enterText(find.byType(TextField), words);
        await settleShot(tester);
        expect(row(title), shown(on), reason: title);
      }
      await tester.binding.handlePopRoute();
      await settleShot(tester);
      await tapOn(tester, row('Predictions'));
      expect(find.text('Estimate my next period'), findsOneWidget);
      for (final title in ['Fertile window', 'Ovulation day', 'Luteal phase']) {
        expect(find.text(title), shown(rest), reason: title);
      }
      await closeApp(tester);
    }
  });
}
