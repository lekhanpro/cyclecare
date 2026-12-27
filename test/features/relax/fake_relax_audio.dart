import 'dart:async';

import 'package:cyclecare/features/relax/application/relax_audio.dart';
import 'package:cyclecare/features/relax/domain/relax_mix.dart';

/// Records what the screen asks of the player and answers like the service:
/// with a state report after each command.
class FakeRelaxAudio implements RelaxAudio {
  FakeRelaxAudio({this.canPlay = true});

  final bool canPlay;
  final calls = <String>[];
  RelaxMix? lastMix;
  bool? lastRestart;
  final _events = StreamController<RelaxAudioEvent>.broadcast();

  void emit(RelaxAudioEvent event) => _events.add(event);

  @override
  Future<bool> get available async => canPlay;

  @override
  Stream<RelaxAudioEvent> get events => _events.stream;

  @override
  Future<RelaxAudioEvent?> current() async => null;

  @override
  Future<void> play(RelaxMix mix) async {
    calls.add('play');
    lastMix = mix;
    emit(RelaxAudioEvent(RelaxPlayback.playing, remaining: mix.timer));
  }

  @override
  Future<void> update(RelaxMix mix, {bool restartTimer = false}) async {
    calls.add('update');
    lastMix = mix;
    lastRestart = restartTimer;
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emit(const RelaxAudioEvent(RelaxPlayback.paused));
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    emit(const RelaxAudioEvent(RelaxPlayback.playing));
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    emit(const RelaxAudioEvent(RelaxPlayback.stopped));
  }
}
