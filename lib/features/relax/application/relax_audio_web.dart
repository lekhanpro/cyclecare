import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../domain/relax_mix.dart';
import '../domain/relax_sound.dart';
import 'relax_audio.dart';

RelaxAudio? createWebRelaxAudio() => WebRelaxAudio();

/// Plays a mix with Web Audio.
///
/// Each loop is decoded into memory and repeated by the browser to the sample,
/// so there is no gap; an `<audio loop>` has one. On an iPhone the sum of it
/// goes through an audio element all the same: sound from Web Audio alone
/// stops when the phone is locked, is silenced by the ring switch, and never
/// shows on the lock screen.
class WebRelaxAudio implements RelaxAudio {
  final _events = StreamController<RelaxAudioEvent>.broadcast();
  final Map<RelaxSound, web.AudioBuffer> _buffers = {};
  final Map<RelaxSound, _Voice> _voices = {};

  web.AudioContext? _context;
  late web.GainNode _master;
  web.HTMLAudioElement? _element;
  web.ConstantSourceNode? _alarm;

  RelaxPlayback _playback = RelaxPlayback.stopped;
  RelaxInterruption? _reason;
  RelaxMix _mix = const RelaxMix();

  /// When the element was paused by something else.
  DateTime? _paused;

  /// On the clock of the context, which stands still while paused, so the
  /// sleep timer counts sound that was heard.
  double? _endsAt;

  /// Every start and stop makes what was still loading out of date.
  int _turn = 0;

  static bool get _apple =>
      web.window.navigator.vendor.startsWith('Apple') &&
      web.window.navigator.maxTouchPoints > 0;

  @override
  Future<bool> get available async =>
      (web.window as JSObject).has('AudioContext');

  @override
  Stream<RelaxAudioEvent> get events => _events.stream;

  @override
  Future<RelaxAudioEvent?> current() async => _event();

  RelaxAudioEvent _event() {
    final left = _endsAt == null ? null : _endsAt! - _context!.currentTime;
    return RelaxAudioEvent(
      _playback,
      reason: _reason,
      remaining: left == null
          ? null
          : Duration(milliseconds: (math.max(0, left) * 1000).round()),
    );
  }

  void _say(RelaxPlayback playback, [RelaxInterruption? reason]) {
    _playback = playback;
    _reason = reason;
    _events.add(_event());
    if (_session case final session?) {
      session.playbackState = switch (playback) {
        RelaxPlayback.playing => 'playing',
        RelaxPlayback.paused => 'paused',
        RelaxPlayback.stopped => 'none',
      };
    }
  }

  static web.MediaSession? get _session =>
      web.window.navigator.has('mediaSession')
      ? web.window.navigator.mediaSession
      : null;

  // ── The way out ───────────────────────────────────────────────────────────

  web.AudioContext _open() {
    final open = _context;
    if (open != null) return open;
    // Plays like music and not like the click of a button: with the ring
    // switch off as well. Safari 16.4 and newer.
    final session = web.window.navigator['audioSession'];
    if (session.isA<JSObject>()) {
      (session! as JSObject)['type'] = 'playback'.toJS;
    }
    final context = web.AudioContext(
      web.AudioContextOptions(latencyHint: 'playback'.toJS),
    );
    _master = context.createGain();
    if (_apple) {
      final out = context.createMediaStreamDestination();
      _master.connect(out);
      _element = web.HTMLAudioElement()
        ..setAttribute('playsinline', '')
        ..srcObject = out.stream;
      _element!.addEventListener(
        'pause',
        ((web.Event _) {
          // Not by us: a call, the lock screen, or headphones that came out.
          // Safari does not say which, but a call also takes the context.
          if (_playback != RelaxPlayback.playing) return;
          _halt(null);
          _paused = DateTime.now();
        }).toJS,
      );
    } else {
      _master.connect(context.destination);
    }
    context.addEventListener('statechange', ((web.Event _) => _heard()).toJS);
    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        if (!web.document.hidden) _heard();
      }).toJS,
    );
    if (_session case final session?) {
      void on(String action, void Function() run) {
        try {
          session.setActionHandler(action, ((JSObject _) => run()).toJS);
        } catch (_) {
          // An action this browser does not know.
        }
      }

      on('play', () => unawaited(resume()));
      on('pause', () => _halt(RelaxInterruption.remote));
      on('stop', () => _end(RelaxInterruption.remote));
    }
    return _context = context;
  }

  /// The browser stopped or started the sound by itself.
  void _heard() {
    final context = _context;
    if (context == null) return;
    final justPaused =
        _paused != null &&
        DateTime.now().difference(_paused!) < const Duration(seconds: 2);
    if (_playback != RelaxPlayback.playing &&
        !(_playback == RelaxPlayback.paused &&
            justPaused &&
            context.state == 'interrupted')) {
      return;
    }
    switch (context.state) {
      // Safari only: a call, Siri, or another app that plays.
      case 'interrupted':
        _say(RelaxPlayback.paused, RelaxInterruption.otherAudio);
        _waitForQuiet();
      case 'suspended':
        // We never suspend while playing, so this is a browser waiting for
        // a reason to go on.
        unawaited(_go().catchError((Object _) {}));
    }
  }

  /// After an interruption iOS hands the sound back. Then it goes on.
  void _waitForQuiet() {
    final context = _context!;
    final turn = _turn;
    late final JSFunction listener;
    listener = ((web.Event _) {
      if (context.state == 'interrupted') return;
      context.removeEventListener('statechange', listener);
      if (turn == _turn &&
          _playback == RelaxPlayback.paused &&
          _reason == RelaxInterruption.otherAudio) {
        unawaited(resume());
      }
    }).toJS;
    context.addEventListener('statechange', listener);
  }

  Future<void> _go() async {
    // Both at once, inside the tap: Safari allows it only there.
    final running = _context!.resume().toDart;
    final heard = _element?.play().toDart;
    await running;
    await heard;
  }

  void _halt(RelaxInterruption? reason) {
    if (_playback != RelaxPlayback.playing) return;
    _say(RelaxPlayback.paused, reason);
    _element?.pause();
    if (_context!.state == 'running') unawaited(_context!.suspend().toDart);
  }

  void _end(RelaxInterruption? reason) {
    _turn++;
    for (final voice in _voices.values) {
      voice.stop();
    }
    _voices.clear();
    _silence();
    _endsAt = null;
    final was = _playback;
    _playback = RelaxPlayback.stopped;
    _element?.pause();
    if (_context != null) unawaited(_context!.suspend().toDart);
    if (was != RelaxPlayback.stopped || reason != null) {
      _say(RelaxPlayback.stopped, reason);
    }
  }

  // ── The sounds ────────────────────────────────────────────────────────────

  Future<web.AudioBuffer> _load(RelaxSound sound) async {
    final known = _buffers[sound];
    if (known != null) return known;
    final answer = await web.window
        .fetch('sounds/${sound.id}.mp3'.toJS)
        .toDart;
    if (!answer.ok) throw StateError('No sound');
    final bytes = await answer.arrayBuffer().toDart;
    final buffer = await _context!.decodeAudioData(bytes).toDart;
    _seal(buffer);
    // Decoded, a loop takes about 5 MB.
    _buffers.removeWhere((other, _) => !_mix.contains(other));
    return _buffers[sound] = buffer;
  }

  static double _start(web.AudioBuffer buffer) =>
      (RelaxSound.pad / RelaxSound.rate * buffer.sampleRate).ceilToDouble();

  static double _length(web.AudioBuffer buffer, RelaxSound sound) =>
      sound.frames / RelaxSound.rate * buffer.sampleRate;

  /// The file holds the loop with a piece of itself before and after. Packing
  /// changed each piece a little, so the last milliseconds are led over into
  /// the ones before the start. From there the step back to the start is one
  /// that is in the file anyway.
  static void _seal(web.AudioBuffer buffer) {
    final from = _start(buffer).toInt();
    final length = (24 * buffer.sampleRate).round();
    final fade = math.min(1024, from);
    for (var c = 0; c < buffer.numberOfChannels; c++) {
      final all = buffer.getChannelData(c).toDart;
      final tail = Float32List(fade);
      for (var i = 0; i < fade; i++) {
        final x = (i + 1) / fade;
        tail[i] =
            all[from + length - fade + i] * (1 - x) + all[from - fade + i] * x;
      }
      buffer.copyToChannel(tail.toJS, c, from + length - fade);
    }
  }

  Future<void> _fit(RelaxMix mix, {required double fadeIn}) async {
    final turn = _turn;
    _mix = mix;
    for (final sound in _voices.keys.toList()) {
      if (!mix.contains(sound)) _voices.remove(sound)!.leave();
    }
    await Future.wait([
      for (final layer in mix.layers)
        () async {
          final playing = _voices[layer.sound];
          if (playing != null) {
            playing.volume(layer.gain);
            return;
          }
          final buffer = await _load(layer.sound);
          // Stopped, taken out or moved while it was loading.
          final volume = _mix.volumeOf(layer.sound);
          if (turn != _turn ||
              volume == null ||
              _voices.containsKey(layer.sound)) {
            return;
          }
          final start = _start(buffer) / buffer.sampleRate;
          _voices[layer.sound] = _Voice(
            _context!,
            buffer,
            _master,
            from: start,
            to: start + _length(buffer, layer.sound) / buffer.sampleRate,
            gain: volume * volume,
            fadeIn: fadeIn,
          );
        }(),
    ]);
  }

  // ── The sleep timer ───────────────────────────────────────────────────────

  void _silence() {
    final alarm = _alarm;
    _alarm = null;
    if (alarm == null) return;
    alarm.onended = null;
    alarm.stop();
    alarm.disconnect();
  }

  void _setTimer(Duration? timer) {
    final context = _context!;
    final now = context.currentTime;
    _silence();
    final gain = _master.gain;
    gain.cancelScheduledValues(now);
    gain.setValueAtTime(1, now);
    if (timer == null) {
      _endsAt = null;
      return;
    }
    final end = _endsAt = now + timer.inMilliseconds / 1000;
    final fade = sleepFadeFor(timer);
    final seconds = fade.inMilliseconds / 1000;
    // The whole fade is handed over now. A locked phone lets no timer of ours
    // run, but the sound itself goes on.
    final curve = [
      for (var i = 0; i <= 90; i++)
        sleepFadeGain(fade * (1 - i / 90), fade).toJS,
    ];
    gain.setValueCurveAtTime(curve.toJS, end - seconds, seconds - 0.02);
    _alarm = context.createConstantSource()
      ..offset.value = 0
      ..connect(_master)
      ..onended = ((web.Event _) => _end(RelaxInterruption.timer)).toJS
      ..start()
      ..stop(end);
  }

  // ── Orders ────────────────────────────────────────────────────────────────

  @override
  Future<void> play(RelaxMix mix) async {
    _open();
    for (final voice in _voices.values) {
      voice.stop();
    }
    _voices.clear();
    final turn = ++_turn;
    _mix = mix;
    final going = _go();
    _name(mix);
    try {
      await Future.wait([going, _fit(mix, fadeIn: 0.8)]);
    } catch (_) {
      if (turn == _turn) _end(null);
      rethrow;
    }
    if (turn != _turn) return;
    _setTimer(mix.timer);
    _say(RelaxPlayback.playing);
  }

  @override
  Future<void> update(RelaxMix mix, {bool restartTimer = false}) async {
    if (_playback == RelaxPlayback.stopped) return;
    await _fit(mix, fadeIn: 0.5);
    _name(mix);
    if (restartTimer) {
      _setTimer(mix.timer);
      _events.add(_event());
    }
  }

  @override
  Future<void> pause() async => _halt(null);

  @override
  Future<void> resume() async {
    if (_playback == RelaxPlayback.stopped) return;
    await _go();
    _say(RelaxPlayback.playing);
  }

  @override
  Future<void> stop() async => _end(null);

  /// What the lock screen shows. No picture and no name of the app.
  void _name(RelaxMix mix) {
    _session?.metadata = web.MediaMetadata(
      web.MediaMetadataInit(
        title: [
          for (final (i, l) in mix.layers.indexed)
            i == 0 ? l.sound.title : l.sound.title.toLowerCase(),
        ].join(', '),
      ),
    );
  }
}

/// One loop that plays.
class _Voice {
  _Voice(
    this._context,
    web.AudioBuffer buffer,
    web.AudioNode out, {
    required double from,
    required double to,
    required double gain,
    required double fadeIn,
  }) : _gain = _context.createGain(),
       _source = _context.createBufferSource() {
    final now = _context.currentTime;
    _gain.gain
      ..setValueAtTime(0, now)
      ..linearRampToValueAtTime(gain, now + fadeIn);
    _source
      ..buffer = buffer
      ..loop = true
      ..loopStart = from
      ..loopEnd = to
      ..connect(_gain);
    _gain.connect(out);
    _source.start(0, from);
  }

  final web.AudioContext _context;
  final web.GainNode _gain;
  final web.AudioBufferSourceNode _source;

  void volume(double gain) {
    final now = _context.currentTime;
    _gain.gain
      ..cancelScheduledValues(now)
      ..setTargetAtTime(gain, now, 0.04);
  }

  /// Fades out and goes.
  void leave() {
    final now = _context.currentTime;
    _gain.gain
      ..cancelScheduledValues(now)
      ..setTargetAtTime(0, now, 0.12);
    _source.stop(now + 0.8);
  }

  void stop() {
    _source.stop();
    _gain.disconnect();
  }
}
