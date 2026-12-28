import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/security_service.dart';
import '../../../core/storage/web/web_records.dart';
import '../../../core/storage/web/web_vault.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../app/web/web_unlock_page.dart';
import '../application/app_lock_controller.dart';
import '../passphrase_field.dart';
import 'page_intro.dart';

/// Whether this browser can offer Face ID or Touch ID for the records.
final webPasskeyAvailableProvider = FutureProvider.autoDispose<bool>(
  (_) async => await WebRecords.instance?.vault.passkeys.available ?? false,
);

/// The lock that encrypts, for the web version: a passphrase, and Face ID or
/// Touch ID beside it.
class WebLockSection extends ConsumerStatefulWidget {
  const WebLockSection({super.key, required this.records});

  final WebRecords records;

  @override
  ConsumerState<WebLockSection> createState() => _WebLockSectionState();
}

class _WebLockSectionState extends ConsumerState<WebLockSection> {
  bool _busy = false;

  WebVault get _vault => widget.records.vault;

  Future<void> _openPassphrase() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WebPassphraseScreen(records: widget.records),
      ),
    );
    ref.invalidate(lockStatusProvider);
    if (mounted) setState(() {});
  }

  Future<void> _setPasskey(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      if (on) {
        await _vault.addPasskey(await _vault.newPasskey());
      } else {
        await _vault.removePasskey();
        // The PIN page must not wait for something that is gone.
        final security = ref.read(securityServiceProvider);
        if (await security.lockType == LockType.biometric) {
          await security.setBiometric(false);
        }
      }
    } on PasskeyFailure catch (failure) {
      message = passkeyMessage(failure.problem);
    } catch (_) {
      message = 'That could not be saved. Nothing changed.';
    }
    ref.invalidate(lockStatusProvider);
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) {
      showAppToast(context, message: message, kind: ToastKind.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.records.lookingAround) return const SizedBox.shrink();
    final can = ref.watch(webPasskeyAvailableProvider).valueOrNull ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          title: 'Lock the records themselves',
          children: [
            ListRow(
              icon: AppIcons.key,
              title: 'Passphrase',
              subtitle: _vault.protected
                  ? 'On. Needed each time CycleCare starts.'
                  : 'Off',
              showDivider: false,
              showChevron: true,
              onTap: _busy ? null : _openPassphrase,
            ),
            if (_vault.protected)
              ListRow(
                icon: AppIcons.fingerprint,
                title: 'Face ID or Touch ID',
                subtitle: _vault.hasPasskey
                    ? 'Opens your records. The passphrase still works.'
                    : can
                    ? 'Opens your records without typing'
                    : 'This browser cannot unlock records with it. Use the '
                          'passphrase.',
                showDivider: false,
                trailing: AppToggle(
                  value: _vault.hasPasskey,
                  semanticLabel: 'Open the records with Face ID or Touch ID',
                  onChanged: _busy || !(can || _vault.hasPasskey)
                      ? null
                      : _setPasskey,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          _vault.protected
              ? 'Files copied from this browser cannot be read without your '
                    'passphrase. The PIN only covers the open app.'
              : 'The PIN stops someone who picks up your phone. It does not '
                    'stop someone who copies this browser\'s files. A '
                    'passphrase does.',
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
      ],
    );
  }
}

/// Sets, changes or removes the passphrase.
class WebPassphraseScreen extends StatefulWidget {
  const WebPassphraseScreen({super.key, required this.records});

  final WebRecords records;

  /// What is wrong with [phrase], or null.
  static String? problemWith(String phrase) {
    if (phrase.length < WebVault.minPhraseLength) {
      return 'Use at least ${WebVault.minPhraseLength} characters';
    }
    if (RegExp(r'^\d+$').hasMatch(phrase) ||
        phrase.toLowerCase().split('').toSet().length < 5) {
      return 'Too easy to guess. Use a few words.';
    }
    return null;
  }

  @override
  State<WebPassphraseScreen> createState() => _WebPassphraseScreenState();
}

class _WebPassphraseScreenState extends State<WebPassphraseScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;
  String? _currentError;
  String? _nextError;
  String? _repeatError;
  String? _notice;

  WebVault get _vault => widget.records.vault;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() work, String done) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _currentError = _nextError = _repeatError = _notice = null;
    });
    await WidgetsBinding.instance.endOfFrame;
    try {
      if (await work()) {
        if (!mounted) return;
        showAppToast(context, message: done);
        Navigator.of(context).pop();
        return;
      }
    } catch (_) {
      _notice = 'That did not work. Your records are as they were.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _isCurrent() async {
    if (await _vault.confirmWithPhrase(_current.text)) return true;
    _currentError = 'That is not your passphrase';
    return false;
  }

  void _save() {
    final changing = _vault.protected;
    // Asked in the tap itself; a browser does not allow it later.
    final passkey = changing && _vault.hasPasskey
        ? _vault.currentPasskey().then<PasskeyGrant?>(
            (grant) => grant,
            onError: (Object _) => null,
          )
        : null;
    _run(() async {
      _nextError = WebPassphraseScreen.problemWith(_next.text);
      _repeatError = _next.text == _repeat.text
          ? null
          : 'This does not match the one above';
      final grant = await passkey;
      if (_nextError != null || _repeatError != null) return false;
      if (changing && !await _isCurrent()) return false;
      if (passkey != null && grant == null) {
        _notice =
            'Face ID or Touch ID did not confirm. Try again, or switch it off '
            'on the page before.';
        return false;
      }
      await widget.records.protect(_next.text, passkey: grant);
      return true;
    }, changing ? 'Passphrase changed' : 'Your records are locked');
  }

  void _turnOff() => _run(() async {
    if (!await _isCurrent()) return false;
    await _vault.unprotect();
    return true;
  }, 'Passphrase is off');

  @override
  Widget build(BuildContext context) {
    final changing = _vault.protected;
    const gap = SizedBox(height: AppSpacing.md);
    return GlassPageScaffold(
      title: 'Passphrase',
      children: [
        const PageIntro(
          'privacy_lock',
          'Your records are encrypted with it. Nobody can read them without '
              'it, and nobody can reset it. Three or four words that do not '
              'belong together work well.',
        ),
        const SectionGap(),
        if (_notice case final notice?) ...[
          Semantics(liveRegion: true, child: InfoBanner(message: notice)),
          gap,
        ],
        if (changing) ...[
          PassphraseField(
            key: const ValueKey('phrase-current'),
            controller: _current,
            label: 'Current passphrase',
            error: _currentError,
            enabled: !_busy,
          ),
          gap,
        ],
        PassphraseField(
          key: const ValueKey('phrase-new'),
          controller: _next,
          label: changing ? 'New passphrase' : 'Passphrase',
          error: _nextError,
          enabled: !_busy,
        ),
        gap,
        PassphraseField(
          key: const ValueKey('phrase-repeat'),
          controller: _repeat,
          label: 'Once more',
          error: _repeatError,
          enabled: !_busy,
        ),
        gap,
        const InfoBanner(
          icon: AppIcons.warning,
          title: 'Write it down',
          message:
              'If you forget it, only a backup file brings your records back.',
        ),
        const SectionGap(),
        PrimaryButton(
          key: const ValueKey('phrase-save'),
          label: changing ? 'Change it' : 'Lock my records',
          loading: _busy,
          onPressed: _save,
        ),
        if (changing) ...[
          gap,
          PrimaryButton(
            label: 'Turn it off',
            outlined: true,
            onPressed: _busy ? null : _turnOff,
          ),
        ],
      ],
    );
  }
}
