import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../data/relax_store.dart';
import '../domain/relax_mix.dart';
import '../domain/relax_sound.dart';
import 'relax_audio.dart';

class RelaxState {
  const RelaxState({
    this.mix = const RelaxMix(),
    this.playback = RelaxPlayback.stopped,
    this.available,
    this.interruption,
    this.endsAt,
    this.loaded = false,
  });

  final RelaxMix mix;
  final RelaxPlayback playback;

  /// Null until the player has answered.
  final bool? available;

  /// Why it last stopped or paused by itself, until the next play.
  final RelaxInterruption? interruption;

  /// When the sleep timer ends, while playing. A clock time, so the screen
  /// needs no ticker.
  final DateTime? endsAt;
  final bool loaded;

  bool get playing => playback == RelaxPlayback.playing;

  RelaxState copyWith({
    RelaxMix? mix,
    RelaxPlayback? playback,
    bool? available,
    RelaxInterruption? Function()? interruption,
    DateTime? Function()? endsAt,
    bool? loaded,
  }) => RelaxState(
    mix: mix ?? this.mix,
    playback: playback ?? this.playback,
    available: available ?? this.available,
    interruption: interruption == null ? this.interruption : interruption(),
    endsAt: endsAt == null ? this.endsAt : endsAt(),
    loaded: loaded ?? this.loaded,
  );
}

final relaxStoreProvider = Provider<RelaxStore>((_) => RelaxStore());

final relaxControllerProvider = NotifierProvider<RelaxController, RelaxState>(
  RelaxController.new,
);

/// The mix, the timer and what the player is doing. Kept for the life of the
/// app, not the screen, so the sound and the screen agree when it is opened
/// again while something plays.
class RelaxController extends Notifier<RelaxState> {
  StreamSubscription<RelaxAudioEvent>? _events;

  RelaxAudio get _audio => ref.read(relaxAudioProvider);

  @override
  RelaxState build() {
    _events = ref.watch(relaxAudioProvider).events.listen(_onEvent);
    ref.onDispose(() => _events?.cancel());
    _load();
    return const RelaxState();
  }

  Future<void> _load() async {
    final mix = await ref.read(relaxStoreProvider).load();
    final available = await _audio.available;
    state = state.copyWith(
      mix: state.loaded ? state.mix : mix,
      available: available,
      loaded: true,
    );
    // The sound may have played on while the app was closed.
    final now = available ? await _audio.current() : null;
    if (now != null) _onEvent(now);
  }

  void _onEvent(RelaxAudioEvent event) {
    final now = ref.read(clockProvider)();
    state = state.copyWith(
      playback: event.playback,
      interruption: () => event.playback == RelaxPlayback.playing
          ? null
          : event.reason ?? state.interruption,
      endsAt: () => event.playback == RelaxPlayback.playing &&
              event.remaining != null
          ? now.add(event.remaining!)
          : null,
    );
  }

  Future<void> _save() => ref.read(relaxStoreProvider).save(state.mix);

  /// Adds or removes [sound]. Returns false when the mix is full and nothing
  /// changed.
  bool toggle(RelaxSound sound) {
    var refused = false;
    final next = state.mix.toggle(sound, onRefused: (_) => refused = true);
    if (refused) return false;
    state = state.copyWith(mix: next, loaded: true);
    unawaited(_save());
    if (state.playback != RelaxPlayback.stopped) {
      unawaited(next.isEmpty ? stop() : _audio.update(next));
    }
    return true;
  }

  /// While a slider moves. Saved when it is let go, by [commit].
  void setVolume(RelaxSound sound, double volume) {
    state = state.copyWith(mix: state.mix.withVolume(sound, volume));
    if (state.playback != RelaxPlayback.stopped) {
      unawaited(_audio.update(state.mix));
    }
  }

  Future<void> commit() => _save();

  void setTimer(int? minutes) {
    state = state.copyWith(mix: state.mix.withTimer(minutes));
    unawaited(_save());
    if (state.playback != RelaxPlayback.stopped) {
      unawaited(_audio.update(state.mix, restartTimer: true));
    }
  }

  Future<void> playOrPause() async {
    switch (state.playback) {
      case RelaxPlayback.playing:
        await _audio.pause();
      case RelaxPlayback.paused:
        state = state.copyWith(interruption: () => null);
        await _audio.resume();
      case RelaxPlayback.stopped:
        if (state.mix.isEmpty) return;
        state = state.copyWith(interruption: () => null);
        await _audio.play(state.mix);
    }
  }

  Future<void> stop() => _audio.stop();
}
