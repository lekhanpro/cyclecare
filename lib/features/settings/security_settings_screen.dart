import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/platform_parts.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/services/security_service.dart';
import '../../core/storage/secure_preferences.dart';
import '../../core/storage/web/web_records.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../app/pin_entry.dart';
import '../widgets/application/home_widget_preferences.dart';
import 'application/app_lock_controller.dart';
import 'presentation/web_lock_section.dart';

/// "Privacy and lock": the app lock and what other people can see.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  bool _busy = false;

  SecurityService get _security => ref.read(securityServiceProvider);

  /// Runs one change, refreshes what the screens show, and reports failure.
  Future<void> _change(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'That could not be saved. Nothing changed.',
          kind: ToastKind.error,
        );
      }
    } finally {
      ref.invalidate(lockStatusProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPin(
    Widget Function(VoidCallback done) entry,
    String success,
  ) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => GlassPageScaffold(
          title: 'App lock',
          children: [
            const SizedBox(height: AppSpacing.lg),
            entry(() => Navigator.of(context).pop(true)),
          ],
        ),
      ),
    );
    if (done != true) return;
    ref.invalidate(lockStatusProvider);
    if (mounted) showAppToast(context, message: success);
  }

  Future<void> _turnOn() => _openPin(
    (done) => NewPinEntry(
      onChosen: (pin) async {
        await _security.setPin(pin);
        done();
        return null;
      },
    ),
    'App lock is on',
  );

  Future<void> _turnOff() => _openPin(
    (done) => CurrentPinEntry(
      title: 'Enter your PIN',
      message: 'To turn the app lock off',
      security: _security,
      check: _security.turnOffLock,
      onAccepted: done,
    ),
    'App lock is off',
  );

  Future<void> _changePin() => _openPin(
    (done) => _ChangePin(security: _security, onChanged: done),
    'PIN changed',
  );

  Future<void> _setBiometric(bool enabled) => _change(() async {
    // Tried once first. A sensor that cannot read someone now should not
    // be what greets them next time.
    if (enabled && !await _security.authenticateWithBiometric()) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Your phone did not confirm it was you',
          kind: ToastKind.warning,
        );
      }
      return;
    }
    await _security.setBiometric(enabled);
  });

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(lockStatusProvider).valueOrNull;
    final settings = ref.watch(appSettingsSyncProvider);
    final discreet = ref.watch(homeWidgetDiscreetProvider).valueOrNull ?? false;
    final web = WebRecords.instance;
    final on = lock?.enabled ?? false;
    final ready = lock != null && !_busy;
    final note = AppTextStyles.body(
      fontSize: 13,
      height: 1.45,
    ).copyWith(color: context.mutedColor);

    return GlassPageScaffold(
      title: 'Privacy and lock',
      children: [
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              symbol: 'privacy_lock',
              title: 'App lock',
              subtitle: lock?.summary ?? 'Checking',
              showDivider: false,
              trailing: AppToggle(
                key: const ValueKey('lock-toggle'),
                value: on,
                semanticLabel: 'App lock',
                onChanged: ready
                    ? (value) => value ? _turnOn() : _turnOff()
                    : null,
              ),
            ),
            if (on) ...[
              ListRow(
                icon: AppIcons.pin,
                title: 'Change PIN',
                showDivider: false,
                showChevron: true,
                onTap: _busy ? null : _changePin,
              ),
              // A browser has neither of these two of its own. The passkey for
              // the records is offered here once there is one.
              if (web == null || web.vault.hasPasskey) ListRow(
                icon: AppIcons.fingerprint,
                title: 'Face or fingerprint',
                subtitle: lock!.biometricAvailable
                    ? 'Your PIN still works'
                    : 'Not set up on this phone',
                showDivider: false,
                trailing: AppToggle(
                  value: lock.usesBiometric,
                  semanticLabel: 'Unlock with face or fingerprint',
                  onChanged:
                      ready && (lock.biometricAvailable || lock.usesBiometric)
                      ? _setBiometric
                      : null,
                ),
              ),
              if (web == null) ListRow(
                icon: AppIcons.key,
                title: 'Forgotten PIN help',
                subtitle: lock!.deviceResetAvailable
                    ? 'This phone\'s screen lock can set a new PIN. Turn off '
                          'if someone else knows it.'
                    : 'Needs a screen lock on this phone',
                showDivider: false,
                trailing: AppToggle(
                  value: lock!.deviceResetAvailable && lock.allowsDeviceReset,
                  semanticLabel: 'Let the phone\'s screen lock set a new PIN',
                  onChanged: ready && lock!.deviceResetAvailable
                      ? (value) =>
                            _change(() => _security.setAllowsDeviceReset(value))
                      : null,
                ),
              ),
            ],
          ],
        ),
        if (on) ...[
          const SectionGap(),
          Semantics(
            header: true,
            child: const SectionHeader(
              title: 'Lock after leaving',
              subtitle: 'What you were writing is kept',
            ),
          ),
          SegmentedTabs<Duration>(
            semanticLabel: 'Lock after leaving',
            segments: const [
              SegmentOption(value: Duration.zero, label: 'At once'),
              SegmentOption(value: Duration(minutes: 1), label: '1 min'),
              SegmentOption(value: Duration(minutes: 5), label: '5 min'),
            ],
            value: lock!.gracePeriod,
            onChanged: ready
                ? (value) => _change(() => _security.setGracePeriod(value))
                : null,
          ),
        ],
        if (web != null) WebLockSection(records: web) else ...[const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          title: 'What others can see',
          children: [
            ListRow(
              icon: AppIcons.eyeOff,
              title: 'Hide in recent apps',
              subtitle: isIphone
                  ? '${on ? 'Always on with the app lock. ' : ''}'
                        'Covers CycleCare in the app switcher. Screenshots '
                        'still work.'
                  : on
                  ? 'Always on with the app lock. Also blocks screenshots.'
                  : 'Also blocks screenshots',
              showDivider: false,
              trailing: AppToggle(
                value: on || settings.privacyMode,
                semanticLabel: isIphone
                    ? 'Hide in recent apps'
                    : 'Hide in recent apps and block screenshots',
                onChanged: on
                    ? null
                    : ref.read(appSettingsProvider.notifier).setPrivacy,
              ),
            ),
            if (hasAndroidParts) ListRow(
              icon: AppIcons.widget,
              title: 'Discreet widgets',
              subtitle: on
                  ? 'Always on with the app lock'
                  : 'Home screen widgets show no cycle details',
              showDivider: false,
              trailing: AppToggle(
                value: on || discreet,
                semanticLabel: 'Discreet home screen widgets',
                onChanged: on
                    ? null
                    : ref.read(homeWidgetDiscreetProvider.notifier).setDiscreet,
              ),
            ),
            if (hasAndroidParts) ListRow(icon: AppIcons.widget, title: 'Widgets and tile', showDivider: false, showChevron: true, onTap: () => context.push(AppRoutes.widgets)),
            if (hasAndroidParts) ListRow(icon: AppIcons.sparkle, title: 'App icon and name', showDivider: false, showChevron: true, onTap: () => context.push(AppRoutes.discreet)),
          ],
        )],
        const SectionGap(),
        Text(
          'After five wrong PINs, each new try has to wait longer.',
          style: note,
        ),
        if (SecurePreferences.instance case final store?) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            web != null
                ? 'Your records are encrypted in this browser.'
                : store.active
                ? 'Your records are encrypted on this phone. The key is held '
                      'by its secure key storage.'
                : 'This phone\'s secure key storage did not respond, so your '
                      'records are not encrypted yet. CycleCare tries again '
                      'each time it opens.',
            style: note,
          ),
        ],
      ],
    );
  }
}

/// The current PIN, then the new one twice.
class _ChangePin extends StatefulWidget {
  const _ChangePin({required this.security, required this.onChanged});

  final SecurityService security;
  final VoidCallback onChanged;

  @override
  State<_ChangePin> createState() => _ChangePinState();
}

class _ChangePinState extends State<_ChangePin> {
  String? _current;

  @override
  Widget build(BuildContext context) {
    final current = _current;
    if (current == null) {
      String entered = '';
      return CurrentPinEntry(
        title: 'Enter your current PIN',
        security: widget.security,
        check: (pin) {
          entered = pin;
          return widget.security.checkPin(pin);
        },
        onAccepted: () => setState(() => _current = entered),
      );
    }
    return NewPinEntry(
      onChosen: (next) async {
        final check = await widget.security.changePin(
          current: current,
          next: next,
        );
        if (check is! PinAccepted) return 'The PIN was not changed. Try again.';
        widget.onChanged();
        return null;
      },
    );
  }
}
