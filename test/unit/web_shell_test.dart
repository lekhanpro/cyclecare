import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/features/app/web/install_guide.dart';
import 'package:cyclecare/features/relax/domain/relax_sound.dart';
import 'package:cyclecare/features/settings/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the guide knows where each browser keeps its Share button', () {
    String safari(String version) =>
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/$version '
        'Mobile/15E148 Safari/604.1';
    const webkit =
        'Mozilla/5.0 (iPhone; CPU iPhone OS 26_5 like Mac OS X) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko)';
    expect(InstallBrowser.read(safari('27.2')), InstallBrowser.safari);
    expect(InstallBrowser.read(safari('26.5')), InstallBrowser.safariMore);
    expect(InstallBrowser.read(safari('18.6')), InstallBrowser.safariShare);
    expect(
      InstallBrowser.read('$webkit CriOS/143.0 Mobile/15E148 Safari/604.1'),
      InstallBrowser.chrome,
    );
    expect(
      InstallBrowser.read('$webkit FxiOS/146.0 Mobile/15E148 Safari/605.1'),
      InstallBrowser.other,
    );
    expect(
      InstallBrowser.read('$webkit Mobile/15E148 Instagram 400.0'),
      InstallBrowser.insideApp,
    );
  });

  test('every sound has its copy for the web', () {
    for (final sound in RelaxSound.values) {
      expect(File('web/sounds/${sound.id}.mp3').existsSync(), isTrue);
    }
  });

  test('the page has its policy, and the version says what is new', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains("default-src 'none'"));
    expect(page, contains('viewport-fit=cover'));
    expect(page, isNot(matches(RegExp('(src|href)="https?://'))));
    final changes =
        jsonDecode(File('tool/web/changes.json').readAsStringSync()) as Map;
    expect(changes[appVersion], isNotEmpty);
  });
}
