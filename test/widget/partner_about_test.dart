import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_about_editor.dart';
import 'package:cyclecare/features/partner/partner_share_toggles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/partner_app.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  testWidgets(
    '"About me" is switched on by writing a line, and off by emptying '
    'them',
    (tester) async {
      tester.view.physicalSize = const Size(400, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var settings = const PartnerShareSettings();
      await tester.pumpWidget(
        PartnerTestApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => PartnerShareToggles(
                  settings: settings,
                  onChanged: (next) => setState(() => settings = next),
                  note: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key('partner-edit-about'), findsNothing);

      // Leaving, or saving nothing, shares nothing.
      await tester.tap(key('partner-choose-about'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutEditorScreen), findsOneWidget);
      await tester.tap(key('partner-about-save'));
      await tester.pumpAndSettle();
      expect(settings.categories, isEmpty);

      await tester.tap(key('partner-choose-about'));
      await tester.pumpAndSettle();
      await tester.enterText(key('partner-about-film'), ' Paddington ');
      await tester.tap(key('partner-about-save'));
      await tester.pumpAndSettle();
      expect(settings.about, {AboutLine.film: 'Paddington'});
      expect(settings.categories, {PartnerCategory.about});

      await tester.tap(key('partner-edit-about'));
      await tester.pumpAndSettle();
      expect(find.text('Paddington'), findsOneWidget);
      await tester.enterText(key('partner-about-film'), '');
      await tester.tap(key('partner-about-save'));
      await tester.pumpAndSettle();
      expect(settings.about, isEmpty);
      expect(settings.categories, isEmpty);
    },
  );

  testWidgets('the editor fits 320 px at 200% text and asks nothing already '
      'known', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        PartnerTestApp(
          key: UniqueKey(),
          dark: dark,
          textScale: 2,
          home: const AboutEditorScreen(
            lines: {},
            owner: false,
            known: {AboutLine.comfortFood},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key('partner-about-comfortFood'), findsNothing);
      await tester.scrollUntilVisible(
        key('partner-about-call'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
