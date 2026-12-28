import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/web/web_records.dart';
import '../../../core/storage/web/web_vault.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../settings/passphrase_field.dart';
import '../erase_confirm.dart';
import 'web_page.dart';

/// What to say when a passkey did not open anything.
String passkeyMessage(PasskeyProblem problem) => switch (problem) {
  PasskeyProblem.cancelled => 'That was not confirmed. Try again.',
  PasskeyProblem.noSecret =>
    'This browser can check your face or finger, but cannot unlock records '
        'with it. The passphrase works everywhere.',
  PasskeyProblem.unavailable =>
    'Face ID or Touch ID is not available here. Use your passphrase.',
};

/// The records are encrypted with a passphrase. Nothing of the app is built
/// until it, or the passkey, has opened them.
class WebUnlockPage extends StatefulWidget {
  const WebUnlockPage({
    super.key,
    required this.records,
    required this.onOpened,
  });

  final WebRecords records;
  final ValueChanged<WebOpening> onOpened;

  @override
  State<WebUnlockPage> createState() => _WebUnlockPageState();
}

class _WebUnlockPageState extends State<WebUnlockPage> {
  final _phrase = TextEditingController();
  bool _busy = false;
  bool _forgot = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _phrase.dispose();
    super.dispose();
  }

  Future<void> _open(Future<WebOpening?> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = _notice = null;
    });
    // Drawn before the slow part, which leaves the screen little time.
    await WidgetsBinding.instance.endOfFrame;
    try {
      final opening = await work();
      if (opening != null) return widget.onOpened(opening);
      _error = 'That is not your passphrase';
    } on PasskeyFailure catch (failure) {
      _notice = passkeyMessage(failure.problem);
    } catch (_) {
      _notice = 'That did not work. Nothing was changed. Try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _withPhrase() {
    if (_phrase.text.isEmpty) return;
    _open(() => widget.records.openWithPhrase(_phrase.text));
  }

  @override
  Widget build(BuildContext context) {
    if (_forgot) {
      return WebPage(
        symbol: 'privacy_lock',
        title: 'Forgot your passphrase?',
        text:
            'Nobody can look it up or reset it, not even us. If you have a '
            'backup file, erase CycleCare here, start again and restore it.',
        children: [
          const ProviderScope(child: EraseConfirm()),
          PrimaryButton(
            label: 'Back',
            outlined: true,
            onPressed: () => setState(() => _forgot = false),
          ),
        ],
      );
    }
    final passkey = widget.records.vault.hasPasskey;
    return WebPage(
      symbol: 'privacy_lock',
      title: 'Your records are locked',
      text: passkey
          ? 'Open them with Face ID, Touch ID or your passphrase.'
          : 'Open them with your passphrase.',
      children: [
        if (_notice case final notice?)
          Semantics(liveRegion: true, child: InfoBanner(message: notice)),
        if (passkey)
          PrimaryButton(
            label: 'Use Face ID or Touch ID',
            icon: AppIcons.fingerprint,
            // Straight from the tap: Safari asks for one.
            onPressed: _busy
                ? null
                : () => _open(widget.records.openWithPasskey),
          ),
        PassphraseField(
          key: const ValueKey('unlock-passphrase'),
          controller: _phrase,
          label: 'Passphrase',
          error: _error,
          enabled: !_busy,
          onSubmitted: _withPhrase,
        ),
        PrimaryButton(
          label: 'Open',
          outlined: passkey,
          loading: _busy,
          onPressed: _withPhrase,
        ),
        Center(
          child: TextButton(
            onPressed: _busy ? null : () => setState(() => _forgot = true),
            child: const Text('Forgot it?'),
          ),
        ),
      ],
    );
  }
}
