import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/health_connect_controller.dart';
import '../data/health_connect_bridge.dart';
import '../domain/phone_record.dart';
import 'phone_words.dart';

/// Health Connect: what is read, what is written, and how to undo both.
class HealthConnectScreen extends ConsumerStatefulWidget {
  const HealthConnectScreen({super.key});

  @override
  ConsumerState<HealthConnectScreen> createState() =>
      _HealthConnectScreenState();
}

class _HealthConnectScreenState extends ConsumerState<HealthConnectScreen>
    with WidgetsBindingObserver {
  /// The switch whose permission is being asked for. It already shows as on.
  Object? _asking;

  HealthConnectController get _phone =>
      ref.read(healthConnectProvider.notifier);
  PhoneBridge get _bridge => ref.read(phoneBridgeProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _phone.look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from Health Connect, where permissions may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _asking == null) _phone.look();
  }

  Future<void> _switch(Object type, bool on) async {
    if (_asking != null) return;
    setState(() => _asking = on ? type : null);
    var done = false;
    try {
      done = switch (type) {
        PhoneType() => await _phone.setReading(type, on),
        PhoneWrite() => await _phone.setWriting(type, on),
        _ => true,
      };
    } catch (_) {
      // Told below, like a permission that was not given.
    }
    if (!mounted) return;
    setState(() => _asking = null);
    if (!done) {
      showAppToast(
        context,
        message: 'Not turned on. Health Connect did not allow it.',
        kind: ToastKind.info,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: 'Open', onPressed: _bridge.open),
      );
    }
  }

  Future<void> _read() async {
    final read = await _phone.refresh();
    if (!mounted) return;
    showAppToast(
      context,
      message: read ? 'Up to date' : 'Health Connect did not answer.',
      kind: read ? ToastKind.success : ToastKind.warning,
    );
  }

  Future<void> _forget() async {
    final undo = await _phone.forget();
    if (!mounted) return;
    showUndoToast(
      context,
      message: 'Forgotten, and reading is off',
      onUndo: undo,
    );
  }

  Future<void> _removeWritten() async {
    final sure = await confirmAction(
      context,
      title: 'Take it out of Health Connect?',
      message:
          'Everything CycleCare wrote there is deleted, and writing is '
          'turned off. Your records here stay.',
      confirmLabel: 'Take it out',
    );
    if (!sure) return;
    final done = await _phone.removeWritten();
    if (!mounted) return;
    showAppToast(
      context,
      message: done
          ? 'Taken out of Health Connect'
          : 'Not allowed. You can delete it in Health Connect.',
      kind: done ? ToastKind.success : ToastKind.warning,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(healthConnectProvider);
    final phone = loaded.valueOrNull;
    if (phone == null || phone.access == null) {
      return GlassPageScaffold(
        title: 'Health Connect',
        children: [
          if (loaded.hasError)
            ErrorRetryView(
              noteTitle: 'Could not open this page',
              noteMessage: 'Nothing was changed. Try again.',
              retryLabel: 'Try again',
              onRetry: () => ref.invalidate(healthConnectProvider),
            )
          else
            const SkeletonListRows(count: 6),
        ],
      );
    }
    if (phone.access == PhoneAccess.unsupported) {
      return const GlassPageScaffold(
        title: 'Health Connect',
        children: [
          EmptyState(
            title: 'Not on this phone',
            message:
                'Health Connect needs Android 9 or later. Everything else in '
                'CycleCare works without it.',
          ),
        ],
      );
    }

    final settings = phone.settings;
    final ready = phone.access == PhoneAccess.ready;
    final refused = [
      for (final type in phone.refused) type.title,
      for (final type in phone.refusedWrites)
        'writing ${type.title.toLowerCase()}',
    ];
    Widget reading(PhoneType type) => _SwitchLine(
      key: ValueKey('phone-read-${type.name}'),
      symbol: type.symbol,
      title: type.title,
      about: phone.refused.contains(type)
          ? 'Not allowed in Health Connect'
          : type.about,
      value: _asking == type || settings.reading.containsKey(type),
      onChanged: ready || settings.reading.containsKey(type)
          ? (on) => _switch(type, on)
          : null,
    );

    return GlassPageScaffold(
      title: 'Health Connect',
      children: [
        Text(
          'Fill in days from your watch or other apps, or share what you '
          'record with them. All of it is off until you turn it on.',
          style: AppTextStyles.body(
            fontSize: 16,
            height: 1.45,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.md),
        const InfoBanner(
          icon: AppIcons.locked,
          message:
              'What is read stays on this phone, encrypted. Nothing is sent to '
              'us. CycleCare reads only while it is open.',
        ),
        if (!ready) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.download,
            tone: AppColors.warning,
            title: 'Health Connect is missing or out of date',
            message: 'It is a free app from Google. Come back here after.',
            actionLabel: 'Get Health Connect',
            onAction: _bridge.open,
          ),
        ] else if (refused.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.warning,
            tone: AppColors.warning,
            title: 'No longer allowed',
            message:
                '${refused.join(', ')}. What was read before is still here. '
                'Allow it again in Health Connect, or turn it off.',
            actionLabel: 'Open Health Connect',
            onAction: _bridge.open,
          ),
        ] else if (phone.failed) ...[
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            icon: AppIcons.warning,
            tone: AppColors.warning,
            message:
                'The last reading did not finish. Nothing was lost, and '
                'CycleCare tries again next time.',
          ),
        ],
        const SectionGap(),
        GlassGroup(
          title: 'Read: your cycle',
          subtitle: 'Only where you have logged nothing yourself',
          children: [
            for (final type in _cycle) reading(type),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          title: 'Read: your body',
          children: [
            for (final type in PhoneType.values)
              if (!_cycle.contains(type)) reading(type),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          title: 'Write',
          subtitle:
              'Only what you recorded yourself. Apps you allow in Health '
              'Connect can read it.',
          children: [
            for (final type in PhoneWrite.values)
              _SwitchLine(
                key: ValueKey('phone-write-${type.name}'),
                symbol: type.symbol,
                title: type.title,
                about: phone.refusedWrites.contains(type)
                    ? 'Not allowed in Health Connect'
                    : null,
                value: _asking == type || settings.writing.contains(type),
                onChanged: ready || settings.writing.contains(type)
                    ? (on) => _switch(type, on)
                    : null,
              ),
          ],
        ),
        const SectionGap(),
        if (settings.isOn) ...[
          GlassButton(
            key: const ValueKey('phone-read-now'),
            label: 'Read now',
            icon: AppIcons.refresh,
            kind: GlassButtonKind.tonal,
            expand: true,
            state: phone.busy ? GlassButtonState.loading : GlassButtonState.idle,
            onPressed: ready && !phone.busy ? _read : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            settings.lastRead == null
                ? 'Not read yet'
                : 'Last read ${_when(context, settings.lastRead!)}. The first '
                      'reading goes back 30 days.',
            textAlign: TextAlign.center,
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
          const SectionGap(),
        ],
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              icon: AppIcons.external,
              title: 'Open Health Connect',
              subtitle: 'Permissions, and what other apps can read',
              onTap: _bridge.open,
            ),
            if (phone.hasRead)
              ListRow(
                icon: AppIcons.undo,
                title: 'Forget what was read',
                subtitle: 'Your own entries and changes stay',
                onTap: _forget,
              ),
            if (settings.written.isNotEmpty)
              ListRow(
                icon: AppIcons.deleteForever,
                title: 'Take out what was written',
                subtitle: 'Deletes the copies in Health Connect',
                danger: true,
                onTap: _removeWritten,
              ),
          ],
        ),
      ],
    );
  }

  static const _cycle = [
    PhoneType.menstruation,
    PhoneType.basalTemperature,
    PhoneType.cervicalMucus,
    PhoneType.ovulationTest,
    PhoneType.sexualActivity,
  ];

  /// "today at 10:42".
  String _when(BuildContext context, DateTime time) {
    final ago = calendarDaysBetween(time, ref.read(todayProvider));
    final clock = TimeOfDay.fromDateTime(time).format(context);
    return switch (ago) {
      0 => 'today at $clock',
      1 => 'yesterday at $clock',
      _ => '${DateFormat.yMMMd().format(time)} at $clock',
    };
  }
}

/// A switch with the picture of what it is about. The whole line answers.
class _SwitchLine extends StatelessWidget {
  const _SwitchLine({
    super.key,
    required this.symbol,
    required this.title,
    required this.about,
    required this.value,
    required this.onChanged,
  });

  final String symbol;
  final String title;
  final String? about;
  final bool value;
  final ValueChanged<bool>? onChanged;

  void _toggle() {
    Haptics.tap();
    onChanged!(!value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Semantics(
      container: true,
      toggled: value,
      enabled: enabled,
      label: title,
      hint: about,
      onTap: enabled ? _toggle : null,
      excludeSemantics: true,
      child: SpringPressable(
        onTap: enabled ? _toggle : null,
        haptic: false,
        growth: 0,
        glowColor: Colors.transparent,
        child: ListRow(
          leading: AppSymbol(symbol, size: 44, muted: !enabled),
          title: title,
          subtitle: about,
          enabled: enabled,
          trailing: AppToggle(value: value, onChanged: onChanged),
        ),
      ),
    );
  }
}

/// The way in, for "Your data". Takes no room on a phone without Health
/// Connect.
class HealthConnectEntry extends ConsumerStatefulWidget {
  const HealthConnectEntry({super.key});

  @override
  ConsumerState<HealthConnectEntry> createState() => _HealthConnectEntryState();
}

class _HealthConnectEntryState extends ConsumerState<HealthConnectEntry> {
  @override
  void initState() {
    super.initState();
    ref.read(healthConnectProvider.notifier).look();
  }

  @override
  Widget build(BuildContext context) {
    final (access, on) = ref.watch(
      healthConnectProvider.select(
        (s) => (
          s.valueOrNull?.access ?? PhoneAccess.unsupported,
          s.valueOrNull?.settings.isOn ?? false,
        ),
      ),
    );
    if (access == PhoneAccess.unsupported) return const SizedBox.shrink();
    return Column(
      children: [
        const SectionGap(),
        GlassGroup(
          title: 'Other apps',
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              icon: AppIcons.heartbeat,
              title: 'Health Connect',
              subtitle: on ? 'On' : 'Sleep, steps and more from your watch',
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(AppRoutes.healthConnect),
            ),
          ],
        ),
      ],
    );
  }
}
