import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/security_service.dart';
import '../../core/storage/web/web_records.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../settings/application/app_lock_controller.dart';
import '../settings/passphrase_field.dart';
import '../system/domain/app_look.dart';
import 'erase_confirm.dart';
import 'pin_entry.dart';

// ─────────────────────────────────────────────────────────────────────────────
// App lock gate
//
// Sits between the router and everything the person came for.
//
//  * After a cold start nothing beneath the lock is even built until it opens.
//  * Once opened, locking again covers the app instead of removing it: it is
//    not painted, cannot be touched or focused, its animations stop and screen
//    readers cannot reach it, but a half-written log is still there after the
//    PIN.
//  * It locks when the app leaves the foreground, or after the time chosen in
//    Settings. `inactive` alone never locks: a notification shade is not
//    leaving the app.
//  * It never offers something that cannot work. Biometrics appear only when
//    they are set up here and on the phone.
//  * Every failure keeps it closed.
// ─────────────────────────────────────────────────────────────────────────────

enum _Gate { checking, locked, open }

enum _Page { pin, forgot, phrase, newPin, erase }

class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({
    super.key,
    required this.child,
    this.clock = DateTime.now,
  });

  final Widget child;
  final DateTime Function() clock;

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen>
    with WidgetsBindingObserver {
  _Gate _gate = _Gate.checking;
  _Page _page = _Page.pin;

  /// Set at the first unlock. From then on the app stays mounted.
  bool _revealed = false;

  // What the lock was set to when last read. Kept here because locking has to
  // happen in the same frame the app goes away, without waiting for storage.
  bool _enabled = false;
  LockType _type = LockType.none;
  Duration _grace = Duration.zero;

  bool _biometricUsable = false;
  bool _deviceReset = false;
  String? _notice;

  /// True while the phone's own prompt is up. Some phones report that as the
  /// app going to the background.
  bool _promptInFlight = false;

  /// When the app went away with a grace period running.
  DateTime? _leftAt;

  /// The next resume should offer biometrics by itself, once.
  bool _promptOnResume = false;

  SecurityService get _security => ref.read(securityServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Changes made in Settings while the app is open.
    ref.listenManual(lockStatusProvider, (_, next) {
      final status = next.valueOrNull;
      if (status == null) return;
      _enabled = status.enabled;
      _type = status.type;
      _grace = status.gracePeriod;
    });
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    try {
      _enabled = await _security.isLockEnabled;
      if (_enabled) {
        _type = await _security.lockType;
        _grace = await _security.gracePeriod;
      }
    } catch (_) {
      _enabled = true;
      _type = LockType.pin;
    }
    if (!mounted) return;
    // In a browser the passphrase or passkey was asked for a moment ago.
    final unlocked = WebRecords.instance?.takeJustUnlocked() ?? false;
    if (!_enabled || unlocked) {
      _open();
      return;
    }
    setState(() => _gate = _Gate.locked);
    await _prepareUnlock(prompt: true);
  }

  // ── Leaving and coming back ───────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_promptInFlight) return;
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (_gate != _Gate.open || !_enabled) return;
        if (_grace == Duration.zero) {
          _lock();
        } else {
          _leftAt ??= widget.clock();
        }
      case AppLifecycleState.inactive:
        // Also the first step on the way back, before anything is drawn.
        _lockIfAwayTooLong();
      case AppLifecycleState.resumed:
        _lockIfAwayTooLong();
        _leftAt = null;
        if (_promptOnResume) {
          _promptOnResume = false;
          unawaited(_prepareUnlock(prompt: true));
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  void _lockIfAwayTooLong() {
    final leftAt = _leftAt;
    if (leftAt == null || _gate != _Gate.open || !_enabled) return;
    final away = widget.clock().difference(leftAt);
    // Negative means the clock was changed while away.
    if (away >= _grace || away.isNegative) _lock();
  }

  void _lock() {
    _leftAt = null;
    _promptOnResume = true;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _gate = _Gate.locked;
      _page = _Page.pin;
      _notice = null;
    });
  }

  void _open() => setState(() {
        _gate = _Gate.open;
        _page = _Page.pin;
        _revealed = true;
        _notice = null;
      });

  /// Back must never reach the screens under the lock.
  @override
  Future<bool> didPopRoute() async {
    if (_gate == _Gate.open) return false;
    if (_gate == _Gate.locked && _page != _Page.pin) {
      setState(() => _page = _page == _Page.forgot ? _Page.pin : _Page.forgot);
    } else {
      await SystemNavigator.pop();
    }
    return true;
  }

  // ── Unlocking ─────────────────────────────────────────────────────────────

  Future<void> _prepareUnlock({required bool prompt}) async {
    final security = _security;
    Future<bool> ask(Future<bool> question) async {
      try {
        return await question;
      } catch (_) {
        return false;
      }
    }

    final usable =
        _type == LockType.biometric && await ask(security.canUseBiometric);
    final reset = await ask(security.allowsDeviceReset) &&
        await ask(security.canUseDeviceCredential);
    if (!mounted || _gate != _Gate.locked) return;
    setState(() {
      _biometricUsable = usable;
      _deviceReset = reset;
      _notice = _type == LockType.biometric && !usable
          ? 'Biometric unlock is not available right now. Use your PIN.'
          : null;
    });
    if (prompt && usable) await _authenticate(announceFailure: false);
  }

  Future<void> _authenticate({bool announceFailure = true}) async {
    if (_promptInFlight || !_biometricUsable) return;
    setState(() {
      _promptInFlight = true;
      _notice = null;
    });
    final confirmed = await _security.authenticateWithBiometric();
    if (!mounted) return;
    _promptInFlight = false;
    if (confirmed) {
      _open();
    } else {
      setState(
        () => _notice = announceFailure
            ? 'That was not recognised. Try again, or use your PIN.'
            : null,
      );
    }
  }

  Future<void> _confirmOwner() async {
    setState(() {
      _promptInFlight = true;
      _notice = null;
    });
    final confirmed = await _security.confirmDeviceOwner();
    if (!mounted) return;
    setState(() {
      _promptInFlight = false;
      if (confirmed) {
        _page = _Page.newPin;
      } else {
        _notice = 'Your phone did not confirm it was you.';
      }
    });
  }

  /// The records only open with a passphrase, so it can replace the PIN.
  bool get _phraseReset => WebRecords.instance?.vault.protected ?? false;

  Future<String?> _confirmPhrase(String phrase) async {
    final confirmed = await _security.confirmDeviceOwner(
      proof: () => WebRecords.instance!.vault.confirmWithPhrase(phrase),
    );
    if (!confirmed) return 'That is not your passphrase';
    if (mounted) setState(() => _page = _Page.newPin);
    return null;
  }

  Future<String?> _resetPin(String pin) async {
    await _security.resetPin(pin);
    if (mounted) _open();
    return null;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final covered = _gate != _Gate.open;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_revealed)
          Offstage(
            key: const ValueKey('app-behind-lock'),
            offstage: covered,
            child: TickerMode(
              enabled: !covered,
              child: ExcludeFocus(
                excluding: covered,
                child: ExcludeSemantics(
                  excluding: covered,
                  child: widget.child,
                ),
              ),
            ),
          ),
        if (_gate == _Gate.checking) const _CheckingSurface(),
        if (_gate == _Gate.locked)
          // Text selection needs an overlay, and the app's own is covered.
          Overlay.wrap(
            key: const ValueKey('app-lock'),
            child: _LockSurface(
              icon: _biometricUsable ? AppIcons.fingerprint : AppIcons.locked,
              notice: _notice,
              children: _pageContent(context),
            ),
          ),
      ],
    );
  }

  List<Widget> _pageContent(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget heading(String value) => Semantics(
          header: true,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(color: context.inkColor),
          ),
        );
    Widget copy(String value) => Text(
          value,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: context.mutedColor),
        );
    const gap = SizedBox(height: AppSpacing.lg);
    const smallGap = SizedBox(height: AppSpacing.md);

    return switch (_page) {
      _Page.pin => [
          CurrentPinEntry(
            key: const ValueKey('unlock-pin'),
            title: 'Enter your PIN',
            submitLabel: 'Unlock',
            security: _security,
            check: _security.checkPin,
            onAccepted: _open,
          ),
          gap,
          if (_biometricUsable) ...[
            PrimaryButton(
              label: 'Use face or fingerprint',
              icon: AppIcons.fingerprint,
              outlined: true,
              loading: _promptInFlight,
              onPressed: _authenticate,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          _TextAction(
            label: 'Forgot PIN?',
            onTap: () => setState(() => _page = _Page.forgot),
          ),
        ],
      _Page.forgot => [
          heading('Forgot your PIN?'),
          smallGap,
          copy(
            _phraseReset
                ? 'Your PIN cannot be looked up. Your passphrase lets you '
                    'choose a new one. Your records stay.'
                : _deviceReset
                ? 'Your PIN cannot be looked up. Unlock with this phone\'s '
                    'own screen lock to choose a new one. Your records stay.'
                : 'Your PIN cannot be looked up. The only other way in is to '
                    'erase ${CurrentLook.value.appName} on this phone and start over.',
          ),
          gap,
          if (_phraseReset) ...[
            PrimaryButton(
              label: 'Use my passphrase',
              icon: AppIcons.key,
              onPressed: () => setState(() => _page = _Page.phrase),
            ),
            smallGap,
          ],
          if (_deviceReset) ...[
            PrimaryButton(
              label: 'Use phone screen lock',
              icon: AppIcons.unlock,
              loading: _promptInFlight,
              onPressed: _confirmOwner,
            ),
            smallGap,
          ],
          PrimaryButton(
            label: 'Erase and start over',
            outlined: true,
            destructive: true,
            onPressed: () => setState(() {
              _notice = null;
              _page = _Page.erase;
            }),
          ),
          smallGap,
          _TextAction(
            label: 'Back to PIN',
            onTap: () => setState(() {
              _notice = null;
              _page = _Page.pin;
            }),
          ),
        ],
      _Page.phrase => [
          heading('Enter your passphrase'),
          gap,
          _PhraseCheck(onSubmit: _confirmPhrase),
          smallGap,
          _TextAction(
            label: 'Back',
            onTap: () => setState(() => _page = _Page.forgot),
          ),
        ],
      _Page.newPin => [NewPinEntry(onChosen: _resetPin)],
      _Page.erase => [
          heading('Erase ${CurrentLook.value.appName}?'),
          smallGap,
          copy(
            'Every period, log, note and setting on this phone is deleted. '
            'You can bring them back only from a backup file you saved.',
          ),
          gap,
          const EraseConfirm(),
          smallGap,
          _TextAction(
            label: 'Cancel',
            onTap: () => setState(() => _page = _Page.forgot),
          ),
        ],
    };
  }
}

class _PhraseCheck extends StatefulWidget {
  const _PhraseCheck({required this.onSubmit});

  /// Null when it was right.
  final Future<String?> Function(String phrase) onSubmit;

  @override
  State<_PhraseCheck> createState() => _PhraseCheckState();
}

class _PhraseCheckState extends State<_PhraseCheck> {
  final _phrase = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phrase.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _phrase.text.isEmpty) return;
    setState(() => _busy = true);
    await WidgetsBinding.instance.endOfFrame;
    final error = await widget.onSubmit(_phrase.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PassphraseField(
            controller: _phrase,
            label: 'Passphrase',
            error: _error,
            enabled: !_busy,
            onSubmitted: _submit,
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(label: 'Continue', loading: _busy, onPressed: _submit),
        ],
      );
}

/// Quiet on purpose: this is the app keeping itself closed, not a page.
class _LockSurface extends StatelessWidget {
  const _LockSurface({
    required this.icon,
    required this.notice,
    required this.children,
  });

  static const double _badge = AppLayout.minTouchTarget + AppSpacing.lg;

  final IconData icon;
  final String? notice;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
            const padding = AppSpacing.xl;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: gutter,
                vertical: padding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - padding * 2)
                      .clamp(0.0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ExcludeSemantics(
                            child: Container(
                              width: _badge,
                              height: _badge,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: context.accentColor.withValues(
                                  alpha: context.isDark ? 0.22 : 0.12,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                icon,
                                size: AppSpacing.xxxl,
                                color: context.accentColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (notice case final notice?) ...[
                          Semantics(
                            container: true,
                            liveRegion: true,
                            child: InfoBanner(message: notice),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
        child: Pressable(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: context.accent.text),
            ),
          ),
        ),
      );
}

/// Shown for the moment before the lock setting has been read. Named, because
/// a bare spinner on an empty screen looks like a hang.
class _CheckingSurface extends StatelessWidget {
  const _CheckingSurface();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: SizedBox.square(
            dimension: AppSpacing.xxl,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              semanticsLabel: 'Opening ${CurrentLook.value.appName}',
            ),
          ),
        ),
      );
}
