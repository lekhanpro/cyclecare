import 'package:flutter/material.dart';

import '../../core/storage/encrypted_preferences_store.dart';
import '../../core/storage/secure_preferences.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/liquid_backdrop.dart';
import '../../widgets/widgets.dart';

/// Shown instead of the app when the encrypted records cannot be opened.
///
/// Nothing has been changed when this appears. Every choice here keeps the
/// unreadable files on the phone; only "Erase everything" later removes them.
class StorageRecoveryApp extends StatelessWidget {
  const StorageRecoveryApp({
    super.key,
    required this.problem,
    required this.onOpened,
  });

  final StoreBlocked problem;

  /// Called once the store is open.
  final ValueChanged<StoreOpening> onOpened;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'CycleCare',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(AppPalette.values.first.seed),
        darkTheme: AppTheme.dark(AppPalette.values.first.seed),
        home: MotionScope(
          reduced: true,
          child: LiquidBackdrop(
            child: StorageRecoveryScreen(problem: problem, onOpened: onOpened),
          ),
        ),
      );
}

class StorageRecoveryScreen extends StatefulWidget {
  const StorageRecoveryScreen({
    super.key,
    required this.problem,
    required this.onOpened,
    this.store,
  });

  final StoreBlocked problem;
  final ValueChanged<StoreOpening> onOpened;

  /// Replaced in tests.
  final SecurePreferences? store;

  @override
  State<StorageRecoveryScreen> createState() => _StorageRecoveryScreenState();
}

class _StorageRecoveryScreenState extends State<StorageRecoveryScreen> {
  late StoreBlocked _problem = widget.problem;
  bool _busy = false;
  String? _notice;

  Future<void> _run(
    Future<StoreOpening> Function(SecurePreferences store) work,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    StoreOpening? result;
    try {
      final store = widget.store ?? await SecurePreferences.prepare();
      if (store != null) result = await work(store);
    } catch (_) {
      // Reported below. The files are as they were.
    }
    if (!mounted) return;
    if (result is StoreOpened || result is StoreUnprotected) {
      widget.onOpened(result!);
      return;
    }
    setState(() {
      _busy = false;
      if (result is StoreBlocked) _problem = result;
      _notice = 'That did not work yet. Nothing was changed.';
    });
  }

  Future<void> _startFresh() async {
    final confirmed = await confirmAction(
      context,
      title: 'Start with an empty app?',
      message: 'The unreadable records stay on this phone but CycleCare will '
          'not show them. You can then restore a backup from Settings, Your '
          'data.',
      confirmLabel: 'Start empty',
    );
    if (confirmed) await _run((store) => store.startFresh());
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partial =
        _problem.problem == StoreProblem.damaged && _problem.readable > 0;
    final reason = switch (_problem.problem) {
      StoreProblem.keyUnavailable =>
        'Your records are encrypted, and this phone\'s secure key storage did '
            'not answer. Restarting the phone often fixes this.',
      StoreProblem.keyMissing =>
        'Your records are encrypted, and the key for them is no longer on '
            'this phone. This can happen after a system reset or repair.',
      StoreProblem.damaged => partial
          ? '${_problem.damaged} of '
              '${_problem.damaged + _problem.readable} saved items are '
              'damaged. The others can be opened.'
          : 'Your saved records are damaged and cannot be read.',
      StoreProblem.unreadable =>
        'This phone could not read your records. It may be out of space, or '
            'need a restart.',
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    AppIcons.locked,
                    size: AppSpacing.huge,
                    color: context.accentColor,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Semantics(
                    header: true,
                    child: Text(
                      'Your records could not be opened',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall
                          ?.copyWith(color: context.inkColor),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    reason,
                    textAlign: TextAlign.center,
                    style:
                        text.bodyMedium?.copyWith(color: context.mutedColor),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Nothing has been deleted.',
                    textAlign: TextAlign.center,
                    style:
                        text.bodyMedium?.copyWith(color: context.mutedColor),
                  ),
                  if (_notice case final notice?) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Semantics(
                      liveRegion: true,
                      child: InfoBanner(message: notice),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xxl),
                  PrimaryButton(
                    label: 'Try again',
                    icon: AppIcons.refresh,
                    loading: _busy,
                    onPressed: () => _run((store) => store.open()),
                  ),
                  if (partial) ...[
                    const SizedBox(height: AppSpacing.md),
                    PrimaryButton(
                      label: 'Open what can be read',
                      outlined: true,
                      onPressed: _busy
                          ? null
                          : () => _run((store) => store.openWithoutDamaged()),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: 'Start with an empty app',
                    outlined: true,
                    destructive: true,
                    onPressed: _busy ? null : _startFresh,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
