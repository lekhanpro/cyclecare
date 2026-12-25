import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/haptics.dart';
import '../../core/services/security_service.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';

/// Checks what was typed. Null means it was right; anything else says why not.
typedef PinSubmit = Future<String?> Function(String pin);

/// PIN dots and an in-app keypad.
///
/// The keypad is drawn by the app on purpose: a phone keyboard may learn or
/// sync what is typed on it, and it slides over the lock screen each time.
/// A connected keyboard works too.
class PinEntry extends StatefulWidget {
  const PinEntry({
    super.key,
    required this.title,
    required this.onSubmit,
    this.message,
    this.submitLabel = 'Continue',
    this.heldUntil,
  });

  final String title;
  final String? message;
  final String submitLabel;
  final PinSubmit onSubmit;

  /// Set while earlier wrong tries hold the lock. The keypad is off until
  /// then and the time left is shown.
  final DateTime? heldUntil;

  @override
  State<PinEntry> createState() => _PinEntryState();
}

class _PinEntryState extends State<PinEntry> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void didUpdateWidget(PinEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.heldUntil != widget.heldUntil) _startCountdown();
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  Duration? get _held {
    final until = widget.heldUntil;
    if (until == null) return null;
    final left = until.difference(DateTime.now());
    return left > Duration.zero ? left : null;
  }

  void _startCountdown() {
    _countdown?.cancel();
    if (_held == null) return;
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_held == null) {
        timer.cancel();
        _error = null;
      }
      setState(() {});
    });
  }

  bool get _ready => !_busy && _held == null;

  void _add(String digit) {
    if (!_ready || _pin.length >= SecurityService.maxPinLength) return;
    Haptics.selection();
    setState(() {
      _pin += digit;
      _error = null;
    });
  }

  void _removeLast() {
    if (!_ready || _pin.isEmpty) return;
    Haptics.selection();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (!_ready) return;
    if (_pin.length < SecurityService.minPinLength) {
      setState(() => _error = 'A PIN has at least '
          '${SecurityService.minPinLength} digits');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      error = await widget.onSubmit(_pin);
    } catch (_) {
      error = 'This phone could not check that. Try again.';
    }
    if (!mounted) return;
    if (error != null) Haptics.warn();
    setState(() {
      _busy = false;
      _pin = '';
      _error = error;
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _removeLast();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter && _pin.isNotEmpty) {
      _submit();
      return KeyEventResult.handled;
    }
    final character = event.character;
    if (character != null && RegExp(r'^\d$').hasMatch(character)) {
      _add(character);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final held = _held;
    final error = held == null ? _error : null;

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(color: context.inkColor),
            ),
          ),
          if (widget.message case final message?) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: context.mutedColor),
            ),
          ],
          const SizedBox(height: AppSpacing.xxl),
          _Dots(length: _pin.length, error: error != null, busy: _busy),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            // Room for one line, so the keypad stays put when a line appears.
            constraints: const BoxConstraints(minHeight: AppSpacing.xxl),
            child: held != null
                ? Column(
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Too many tries',
                          style: text.labelLarge
                              ?.copyWith(color: context.inkColor),
                        ),
                      ),
                      Text(
                        'Try again in ${_clockText(held)}',
                        style: text.bodyMedium
                            ?.copyWith(color: context.mutedColor),
                      ),
                    ],
                  )
                : Semantics(
                    liveRegion: true,
                    child: Text(
                      error ?? (_busy ? 'Checking' : ''),
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                        color: error == null
                            ? context.mutedColor
                            : AccentRoles.dangerText(
                                Theme.of(context).brightness,
                              ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 312),
            child: Column(
              children: [
                for (final row in const [
                  ['1', '2', '3'],
                  ['4', '5', '6'],
                  ['7', '8', '9'],
                ])
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [for (final digit in row) _digit(digit)],
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Key(
                      label: 'Delete last digit',
                      onTap: _ready && _pin.isNotEmpty ? _removeLast : null,
                      child: const Icon(AppIcons.back, size: 26),
                    ),
                    _digit('0'),
                    _Key(
                      label: widget.submitLabel,
                      filled: true,
                      onTap: _ready && _pin.isNotEmpty ? _submit : null,
                      child: const Icon(AppIcons.check, size: 26),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _digit(String digit) => _Key(
        label: digit,
        onTap: _ready ? () => _add(digit) : null,
        child: Text(
          digit,
          style: AppTextStyles.body(
            fontSize: 28,
            height: 1.1,
            fontWeight: FontWeight.w500,
          ),
        ),
      );

  static String _clockText(Duration left) {
    // Rounded up, so it never says 0:00 while the keypad is still off.
    final seconds = (left.inMilliseconds / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.length, required this.error, required this.busy});

  final int length;
  final bool error;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final fill = error
        ? AccentRoles.dangerText(Theme.of(context).brightness)
        : context.accentColor;
    final duration = Motion.of(context).reduced
        ? Duration.zero
        : const Duration(milliseconds: 140);
    return Semantics(
      label: 'PIN',
      value: length == 1 ? '1 digit entered' : '$length digits entered',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < SecurityService.maxPinLength; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: AnimatedOpacity(
                  duration: duration,
                  opacity: busy ? 0.5 : 1,
                  child: AnimatedContainer(
                    duration: duration,
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < length ? fill : Colors.transparent,
                      border: Border.all(
                        // The last two are optional, so they are fainter.
                        color: i < length
                            ? fill
                            : context.mutedColor.withValues(
                                alpha:
                                    i < SecurityService.minPinLength ? 1 : 0.45,
                              ),
                        width: AppStrokes.selected,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.child,
    required this.onTap,
    this.filled = false,
  });

  static const double size = 72;

  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.pill);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Pressable(
        onTap: onTap,
        enabled: onTap != null,
        haptic: false,
        scale: 0.92,
        bloom: true,
        borderRadius: radius,
        semanticLabel: label,
        excludeChildSemantics: true,
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: radius,
              color: filled
                  ? accent.fill
                  : context.inkColor.withValues(
                      alpha: context.isDark ? 0.10 : 0.06,
                    ),
            ),
            child: IconTheme.merge(
              data: IconThemeData(
                color: filled ? accent.onFill : context.inkColor,
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: context.inkColor),
                // Large text shrinks to the key instead of leaving it.
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for the current PIN and shows the wait after wrong tries.
class CurrentPinEntry extends StatefulWidget {
  const CurrentPinEntry({
    super.key,
    required this.title,
    required this.security,
    required this.check,
    required this.onAccepted,
    this.message,
    this.submitLabel = 'Continue',
  });

  final String title;
  final String? message;
  final String submitLabel;
  final SecurityService security;

  /// What to do with the PIN; [SecurityService.checkPin] or a change that
  /// checks it first.
  final Future<PinCheck> Function(String pin) check;
  final VoidCallback onAccepted;

  @override
  State<CurrentPinEntry> createState() => _CurrentPinEntryState();
}

class _CurrentPinEntryState extends State<CurrentPinEntry> {
  DateTime? _heldUntil;

  @override
  void initState() {
    super.initState();
    _readHold();
  }

  Future<void> _readHold() async {
    try {
      final remaining = await widget.security.holdRemaining();
      if (mounted && remaining != null) _hold(remaining);
    } catch (_) {
      // The next check reports a keystore that cannot be read.
    }
  }

  void _hold(Duration wait) =>
      setState(() => _heldUntil = DateTime.now().add(wait));

  Future<String?> _submit(String pin) async {
    // A throw reaches PinEntry, which says so and stays closed.
    final check = await widget.check(pin);
    if (!mounted) return null;
    switch (check) {
      case PinAccepted():
        widget.onAccepted();
        return null;
      case PinHeld(remaining: final wait) || PinRejected(wait: final wait?):
        _hold(wait);
      case PinRejected():
        break;
    }
    return 'That is not your PIN';
  }

  @override
  Widget build(BuildContext context) => PinEntry(
        title: widget.title,
        message: widget.message,
        submitLabel: widget.submitLabel,
        heldUntil: _heldUntil,
        onSubmit: _submit,
      );
}

/// Choosing a PIN: typed once, then once more.
class NewPinEntry extends StatefulWidget {
  const NewPinEntry({super.key, required this.onChosen});

  /// Stores the PIN. Null when it worked.
  final PinSubmit onChosen;

  @override
  State<NewPinEntry> createState() => _NewPinEntryState();
}

class _NewPinEntryState extends State<NewPinEntry> {
  String? _first;
  String? _message;

  /// PINs a stranger would try first.
  static bool isEasyToGuess(String pin) {
    if (pin.split('').toSet().length == 1) return true;
    final steps = {
      for (var i = 1; i < pin.length; i++)
        pin.codeUnitAt(i) - pin.codeUnitAt(i - 1),
    };
    return steps.length == 1 && steps.single.abs() == 1;
  }

  Future<String?> _choose(String pin) async {
    if (isEasyToGuess(pin)) return 'Too easy to guess. Pick another.';
    setState(() => _first = pin);
    return null;
  }

  Future<String?> _confirm(String pin) async {
    if (pin != _first) {
      setState(() {
        _first = null;
        _message = 'Those two were different. Choose your PIN again.';
      });
      return null;
    }
    return widget.onChosen(pin);
  }

  @override
  Widget build(BuildContext context) => _first == null
      ? PinEntry(
          key: const ValueKey('choose-pin'),
          title: 'Choose a PIN',
          message: _message ?? '4 to 6 digits',
          onSubmit: _choose,
        )
      : PinEntry(
          key: const ValueKey('repeat-pin'),
          title: 'Enter it again',
          message: 'To be sure it is the one you meant',
          onSubmit: _confirm,
        );
}
