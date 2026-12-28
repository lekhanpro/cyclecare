import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/relax_mix.dart';
import '../domain/relax_sound.dart';
import 'relax_audio_none.dart'
    if (dart.library.js_interop) 'relax_audio_web.dart';

/// What the player is doing.
enum RelaxPlayback { stopped, playing, paused }

/// Why playback stopped or paused when the person did not ask for it here.
enum RelaxInterruption {
  /// A call, or another app that plays sound, took over.
  otherAudio,

  /// Headphones came out.
  headphones,

  /// The sleep timer ran out.
  timer,

  /// The notification, the lock screen or a headset button.
  remote,
}

/// A report from the player.
class RelaxAudioEvent {
  const RelaxAudioEvent(this.playback, {this.reason, this.remaining});

  final RelaxPlayback playback;
  final RelaxInterruption? reason;

  /// Time left on the sleep timer, counted in played sound, so a pause pauses
  /// it too. Null without a timer.
  final Duration? remaining;
}

/// Plays a mix in the background. On Android it is `RelaxService`, a
/// foreground service of type mediaPlayback with its own notification, which
/// keeps playing with the screen off and gives the sound up to a call or to
/// another app.
abstract class RelaxAudio {
  /// False where this build has no player (iOS, tests).
  Future<bool> get available;

  Stream<RelaxAudioEvent> get events;

  /// What is playing now, for a screen that opens while a mix plays. Null
  /// when nothing can play here.
  Future<RelaxAudioEvent?> current();

  /// Starts [mix] from silence, with its sleep timer from the beginning.
  Future<void> play(RelaxMix mix);

  /// Changes volumes and sounds as they play. The sleep timer goes on unless
  /// [restartTimer], which starts the mix's timer again from now.
  Future<void> update(RelaxMix mix, {bool restartTimer = false});

  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
}

/// Talks to `RelaxService` through the channel `cyclecare/relax`.
///
/// The sounds are assets inside the app. The service reads files, so each is
/// copied once into the app's private support folder, under a name that
/// changes if the asset does.
class ChannelRelaxAudio implements RelaxAudio {
  ChannelRelaxAudio({MethodChannel? channel, AssetBundle? bundle})
    : _channel = channel ?? const MethodChannel('cyclecare/relax'),
      _bundle = bundle ?? rootBundle {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  final AssetBundle _bundle;
  final _events = StreamController<RelaxAudioEvent>.broadcast();
  final Map<RelaxSound, String> _files = {};
  bool? _available;

  @override
  Stream<RelaxAudioEvent> get events => _events.stream;

  @override
  Future<bool> get available async {
    if (_available != null) return _available!;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return _available = false;
    }
    try {
      return _available =
          await _channel.invokeMethod<bool>('available') ?? false;
    } on MissingPluginException {
      return _available = false;
    } on PlatformException {
      return _available = false;
    }
  }

  Future<String> _fileOf(RelaxSound sound) async {
    final known = _files[sound];
    if (known != null) return known;
    final data = await _bundle.load(sound.asset);
    final folder = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'relax'),
    );
    await folder.create(recursive: true);
    final file = File(
      p.join(folder.path, '${sound.id}-${data.lengthInBytes}.ogg'),
    );
    // ignore: avoid_slow_async_io, once per sound, off the main path
    if (!await file.exists() || await file.length() != data.lengthInBytes) {
      final temporary = File('${file.path}.part');
      await temporary.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await temporary.rename(file.path);
    }
    return _files[sound] = file.path;
  }

  Future<Map<String, Object?>> _arguments(RelaxMix mix) async => {
    'layers': [
      for (final layer in mix.layers)
        {
          'id': layer.sound.id,
          'path': await _fileOf(layer.sound),
          'gain': layer.gain,
          'frames': layer.sound.frames,
          'pad': RelaxSound.pad,
          'rate': RelaxSound.rate,
        },
    ],
    'title': [
      for (final (i, l) in mix.layers.indexed)
        i == 0 ? l.sound.title : l.sound.title.toLowerCase(),
    ].join(', '),
    'timerMs': mix.timer?.inMilliseconds,
    'fadeMs': mix.timer == null
        ? null
        : sleepFadeFor(mix.timer!).inMilliseconds,
  };

  @override
  Future<void> play(RelaxMix mix) async =>
      _channel.invokeMethod<void>('play', await _arguments(mix));

  @override
  Future<void> update(RelaxMix mix, {bool restartTimer = false}) async =>
      _channel.invokeMethod<void>('update', {
        ...await _arguments(mix),
        'restartTimer': restartTimer,
      });

  @override
  Future<RelaxAudioEvent?> current() async {
    if (!await available) return null;
    final state = await _channel.invokeMapMethod<Object?, Object?>('state');
    return state == null ? null : parseRelaxEvent(state);
  }

  @override
  Future<void> pause() => _channel.invokeMethod<void>('pause');

  @override
  Future<void> resume() => _channel.invokeMethod<void>('resume');

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method != 'state') return null;
    final args = call.arguments;
    if (args is Map) _events.add(parseRelaxEvent(args));
    return null;
  }
}

/// Reads a state report from the service. Anything unknown reads as stopped.
@visibleForTesting
RelaxAudioEvent parseRelaxEvent(Map<Object?, Object?> args) {
  final playback = switch (args['playback']) {
    'playing' => RelaxPlayback.playing,
    'paused' => RelaxPlayback.paused,
    _ => RelaxPlayback.stopped,
  };
  final reason = switch (args['reason']) {
    'focus' => RelaxInterruption.otherAudio,
    'noisy' => RelaxInterruption.headphones,
    'timer' => RelaxInterruption.timer,
    'remote' => RelaxInterruption.remote,
    _ => null,
  };
  final remaining = args['remainingMs'];
  return RelaxAudioEvent(
    playback,
    reason: reason,
    remaining: remaining is int ? Duration(milliseconds: remaining) : null,
  );
}

/// The player. Tests override it with a fake.
final relaxAudioProvider = Provider<RelaxAudio>(
  (ref) => createWebRelaxAudio() ?? ChannelRelaxAudio(),
);
