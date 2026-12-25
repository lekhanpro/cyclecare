import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/services/haptics.dart';
import '../rig/pet_assets.dart';
import '../rig/pet_rig_engine.dart';

/// Drives one character, and anything around it that should move on the same
/// clock. A scene listens to [frame]; there is never a second ticker.
class PetController {
  /// Ticks once for every picture. Listen from painters, not from widgets.
  final ValueNotifier<int> frame = ValueNotifier<int>(0);

  /// Seconds of movement so far. Stands still while paused.
  double time = 0;

  /// Called with each step, before the character moves.
  void Function(double dt)? onTick;

  PetBrain? _brain;
  PetDeformer? _deformer;
  PetBrain? get brain => _brain;
  PetDeformer? get deformer => _deformer;

  PetMood _resting = PetMood.calm;
  bool _quiet = false;
  bool _still = false;
  bool _holding = false;
  double? _breath;
  double _away = 0;
  bool _disposed = false;

  /// A record to answer once the character is there to do it.
  bool? _waiting;

  /// Seconds without a touch before it goes back to how it was.
  static const double _backToRest = 12;

  void attach(PetAssets assets) {
    if (_brain?.rig == assets.rig) return;
    _brain = PetBrain(assets.rig)
      ..mood = _resting
      ..reduced = _still
      ..holding = _holding
      ..breatheLevel = _breath
      ..onLand = Haptics.tap;
    _deformer = PetDeformer(assets.rig)..apply(_brain!.pose);
    if (_still) settle(2);
    final gentle = _waiting;
    _waiting = null;
    if (gentle != null) answerRecord(gentle: gentle);
  }

  /// How it is when left alone, and whether it stays low key about everything.
  void rest(PetMood mood, {bool quiet = false}) {
    if (mood == _resting && quiet == _quiet) return;
    _resting = mood;
    _quiet = quiet;
    _brain?.mood = mood;
    if (_still) settle(2);
  }

  set still(bool value) {
    if (value == _still) return;
    _still = value;
    _brain?.reduced = value;
    if (value) {
      _brain?.calmDown();
      settle(2);
    }
  }

  set holding(bool value) {
    if (value == _holding) return;
    _holding = value;
    _brain?.holding = value;
    if (_still) settle(1);
  }

  /// 0 empty, 1 full, null to breathe by itself.
  set breath(double? level) {
    _breath = level;
    _brain?.breatheLevel = level;
  }

  /// A record was saved. A hop on an ordinary day; on a painful day or during
  /// a period it leans in instead, and after a loss it only looks up.
  void answerRecord({required bool gentle}) {
    final brain = _brain;
    if (brain == null) {
      _waiting = gentle;
      return;
    }
    _away = 0;
    if (_quiet) {
      brain.blink();
    } else if (gentle) {
      if (brain.mood == PetMood.asleep) brain.mood = PetMood.tender;
      brain.play(PetGesture.nuzzle);
    } else {
      brain.delight();
    }
    if (_still) settle(.6);
  }

  /// Says hello, for a screen reader or a keyboard.
  void greet() {
    final brain = _brain;
    if (brain == null) return;
    _away = 0;
    if (brain.mood == PetMood.asleep) brain.mood = PetMood.calm;
    brain.play(_quiet ? PetGesture.nod : PetGesture.wave);
    if (_still) settle(.6);
  }

  void touchDown(double x, double y) {
    final brain = _brain;
    if (brain == null) return;
    _away = 0;
    brain.pointerDown(x, y);
    switch (brain.region) {
      case PetRegion.none:
        break;
      case PetRegion.paw || PetRegion.belly || PetRegion.foot:
        Haptics.tap();
      default:
        Haptics.selection();
    }
    if (_still) settle(.5);
  }

  void touchMove(double x, double y) {
    _brain?.pointerMove(x, y);
    if (_still) settle(.1);
  }

  void touchUp() {
    _brain?.pointerUp();
    if (_still) settle(.3);
  }

  /// One step of the clock.
  void advance(double dt) {
    if (_disposed) return;
    time += dt;
    onTick?.call(dt);
    final brain = _brain, deformer = _deformer;
    if (brain != null && deformer != null) {
      _return(brain, dt);
      brain.update(math.min(dt, .05));
      deformer.apply(brain.pose);
    }
    frame.value++;
  }

  void _return(PetBrain brain, double dt) {
    if (brain.touching || brain.mood == _resting) {
      _away = 0;
      return;
    }
    _away += dt;
    if (_away > _backToRest) brain.mood = _resting;
  }

  /// Without motion: works out where [seconds] of movement would end, and
  /// shows that.
  void settle(double seconds) {
    final brain = _brain, deformer = _deformer;
    if (_disposed || brain == null || deformer == null) return;
    for (var i = 0; i < seconds * 60; i++) {
      brain.update(1 / 60);
    }
    deformer.apply(brain.pose);
    frame.value++;
  }

  /// Back to how it rests, after a touch while still.
  void relax() {
    final brain = _brain;
    if (brain == null) return;
    brain.mood = _resting;
    settle(3);
  }

  void dispose() {
    _disposed = true;
    frame.dispose();
  }
}
