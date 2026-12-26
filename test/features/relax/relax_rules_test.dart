import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/relax/application/relax_audio.dart';
import 'package:cyclecare/features/relax/domain/relax_mix.dart';
import 'package:cyclecare/features/relax/domain/relax_sound.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mix', () {
    test('holds up to three sounds and refuses a fourth', () {
      var mix = const RelaxMix();
      for (final sound in RelaxSound.values.take(3)) {
        mix = mix.toggle(sound);
      }
      expect(mix.layers, hasLength(3));
      RelaxMixRefusal? refusal;
      final same = mix.toggle(
        RelaxSound.softHum,
        onRefused: (r) => refusal = r,
      );
      expect(identical(same, mix), isTrue);
      expect(refusal, RelaxMixRefusal.full);
      // Taking one out makes room.
      mix = mix.toggle(RelaxSound.rain).toggle(RelaxSound.softHum);
      expect(mix.layers.map((l) => l.sound), [
        RelaxSound.waves,
        RelaxSound.forestWind,
        RelaxSound.softHum,
      ]);
    });

    test(
      'volumes stay between 0 and 1, and the gain is gentler than linear',
      () {
        final mix = const RelaxMix()
            .toggle(RelaxSound.rain)
            .withVolume(RelaxSound.rain, 4);
        expect(mix.volumeOf(RelaxSound.rain), 1);
        expect(
          mix.withVolume(RelaxSound.rain, -1).volumeOf(RelaxSound.rain),
          0,
        );
        expect(const RelaxLayer(RelaxSound.rain, 0.5).gain, 0.25);
      },
    );

    test('only offered timers are kept', () {
      expect(const RelaxMix().withTimer(15).timerMinutes, 15);
      expect(const RelaxMix().withTimer(17).timerMinutes, isNull);
      expect(const RelaxMix().withTimer(null).timer, isNull);
    });

    test('round-trips through JSON', () {
      final mix = const RelaxMix()
          .toggle(RelaxSound.fireplace)
          .toggle(RelaxSound.nightCrickets)
          .withVolume(RelaxSound.fireplace, 0.4)
          .withTimer(60);
      expect(RelaxMix.fromJson(jsonDecode(jsonEncode(mix.toJson()))), mix);
      // No timer is kept as no timer, not as the default.
      final off = mix.withTimer(null);
      expect(RelaxMix.fromJson(jsonDecode(jsonEncode(off.toJson()))), off);
    });

    test('a damaged or older value still opens', () {
      expect(RelaxMix.fromJson('nonsense'), const RelaxMix());
      final mix = RelaxMix.fromJson({
        'sounds': [
          {'id': 'rain', 'volume': 2},
          {'id': 'rain', 'volume': 0.1},
          {'id': 'thunder'},
          'x',
          {'id': 'waves', 'volume': 'loud'},
          {'id': 'fireplace'},
          {'id': 'soft_hum'},
        ],
        'timer': 45,
      });
      expect(mix.layers.map((l) => l.sound), [
        RelaxSound.rain,
        RelaxSound.waves,
        RelaxSound.fireplace,
      ]);
      expect(mix.volumeOf(RelaxSound.rain), 1);
      expect(mix.volumeOf(RelaxSound.waves), kDefaultRelaxVolume);
      expect(mix.timerMinutes, isNull);
    });
  });

  group('sleep timer fade', () {
    test('is slow: three minutes, or a quarter of a short timer', () {
      expect(
        sleepFadeFor(const Duration(minutes: 60)),
        const Duration(minutes: 3),
      );
      expect(
        sleepFadeFor(const Duration(minutes: 30)),
        const Duration(minutes: 3),
      );
      expect(
        sleepFadeFor(const Duration(minutes: 15)),
        const Duration(minutes: 3),
      );
      expect(
        sleepFadeFor(const Duration(minutes: 8)),
        const Duration(minutes: 2),
      );
    });

    test('falls smoothly from full to silent and never steps', () {
      const fade = Duration(minutes: 3);
      expect(sleepFadeGain(const Duration(minutes: 10), fade), 1);
      expect(sleepFadeGain(fade, fade), 1);
      expect(sleepFadeGain(Duration.zero, fade), 0);
      var previous = 1.0;
      for (var s = 180; s >= 0; s--) {
        final gain = sleepFadeGain(Duration(seconds: s), fade);
        expect(gain, lessThanOrEqualTo(previous));
        expect(previous - gain, lessThan(0.012));
        previous = gain;
      }
    });

    test('matches the Kotlin engine', () {
      final kotlin = File(
        'android/app/src/main/kotlin/com/lekhanpro/cyclecare/relax/RelaxEngine.kt',
      ).readAsStringSync();
      expect(kotlin, contains('val x = remaining.toFloat() / fade'));
      expect(kotlin, contains('return x * x'));
      expect(kotlin, contains('const val RATE = ${RelaxSound.rate}'));
    });
  });

  group('sounds', () {
    final manifest =
        jsonDecode(File('tool/sounds/sounds.json').readAsStringSync())
            as Map<String, dynamic>;

    test('every sound matches the file the script made', () {
      expect(manifest.keys.toSet(), {for (final s in RelaxSound.values) s.id});
      for (final sound in RelaxSound.values) {
        final info = manifest[sound.id] as Map<String, dynamic>;
        expect(info['frames'], sound.frames, reason: sound.id);
        expect(info['rate'], RelaxSound.rate, reason: sound.id);
        expect(info['pad'], RelaxSound.pad, reason: sound.id);
        final seconds = sound.frames / RelaxSound.rate;
        expect(seconds, inInclusiveRange(20, 30));
        expect(File(sound.asset).existsSync(), isTrue, reason: sound.asset);
      }
    });

    test('are small together', () {
      final bytes = RelaxSound.values.fold<int>(
        0,
        (sum, s) => sum + File(s.asset).lengthSync(),
      );
      expect(bytes, lessThan(3 * 1024 * 1024));
    });

    test('keep clear of the colours of cycle data', () {
      for (final sound in RelaxSound.values) {
        expect(sound.tone.name, isNot(anyOf('rose', 'sage', 'violet')));
      }
    });
  });

  test('the service reports are read safely', () {
    final event = parseRelaxEvent({
      'playback': 'paused',
      'reason': 'focus',
      'remainingMs': 90000,
    });
    expect(event.playback, RelaxPlayback.paused);
    expect(event.reason, RelaxInterruption.otherAudio);
    expect(event.remaining, const Duration(seconds: 90));
    expect(
      parseRelaxEvent({'playback': 'what'}).playback,
      RelaxPlayback.stopped,
    );
  });

  test('the mix is kept in the backup and erased with everything else', () {
    expect(storageKeys['cc.relax.mix.v1']?.kind, StorageKind.backup);
    expect(storageKeys['cc.relax.mix.v1']?.json, isTrue);
  });

  test(
    'the service is declared for Android 14 and asks for nothing at run time',
    () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        contains('android:foregroundServiceType="mediaPlayback"'),
      );
      expect(
        manifest,
        contains('android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK'),
      );
      final service = File(
        'android/app/src/main/kotlin/com/lekhanpro/cyclecare/relax/RelaxService.kt',
      ).readAsStringSync();
      expect(service, contains('FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK'));
      expect(service, isNot(contains('requestPermissions')));
    },
  );
}
