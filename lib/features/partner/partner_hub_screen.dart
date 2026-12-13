import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'application/partner_live_controller.dart';
import 'application/partner_share_settings_controller.dart';
import 'data/partner_sync_repository.dart';
import 'domain/partner_share_settings.dart';
import 'partner_flows.dart';
import 'partner_live_owner_screen.dart';
import 'partner_receiver_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner hub (owner side)
//
// One place for everything about sharing: status, what is shared, how far
// back, sending an update, live sync, pause and stop. Setup is a short guided
// flow that ends in an explicit consent tick; until then nothing can leave the
// phone. The supporter side ("I'm supporting someone") is one tap away.
// ─────────────────────────────────────────────────────────────────────────────

/// Groups shown on the hub, in order.
const List<(String, List<PartnerCategory>)> _categoryGroups = [
  (
    'Your cycle',
    [
      PartnerCategory.phase,
      PartnerCategory.periodEstimate,
      PartnerCategory.history,
      PartnerCategory.tips,
    ],
  ),
  (
    'Fertility estimates',
    [
      PartnerCategory.fertileWindow,
      PartnerCategory.ovulation,
      PartnerCategory.pms,
    ],
  ),
  (
    'How you are today',
    [PartnerCategory.mood, PartnerCategory.symptoms, PartnerCategory.pain],
  ),
  ('About you', [PartnerCategory.name, PartnerCategory.note]),
];

IconData partnerCategoryIcon(PartnerCategory c) => switch (c) {
  PartnerCategory.phase => AppIcons.cycle,
  PartnerCategory.periodEstimate => AppIcons.period,
  PartnerCategory.history => AppIcons.calendarRange,
  PartnerCategory.tips => AppIcons.cuddle,
  PartnerCategory.fertileWindow => AppIcons.fertile,
  PartnerCategory.ovulation => AppIcons.ovulation,
  PartnerCategory.pms => AppIcons.pms,
  PartnerCategory.mood => AppIcons.moodHappy,
  PartnerCategory.symptoms => AppIcons.symptoms,
  PartnerCategory.pain => AppIcons.pain,
  PartnerCategory.name => AppIcons.person,
  PartnerCategory.note => AppIcons.quote,
};

class PartnerHubScreen extends ConsumerWidget {
  const PartnerHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(partnerShareSettingsProvider);
    return GlassPageScaffold(
      title: 'Partner',
      children: [
        async.when(
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not open partner sharing',
            noteMessage: 'Nothing was shared or changed. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(partnerShareSettingsProvider),
          ),
          data: (settings) => settings.isSetUp
              ? _SharingHub(settings: settings)
              : const _Welcome(),
        ),
        const SectionGap(large: true),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'Supporting someone?',
          children: [
            ListRow(
              key: const ValueKey('partner-open-receiver'),
              icon: AppIcons.partnerPair,
              title: 'I’m supporting someone',
              subtitle: 'See what your partner chooses to share with you',
              showDivider: false,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const PartnerReceiverScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Before setup: what sharing is, and one clear way in.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    const points = [
      (
        AppIcons.eye,
        'You choose',
        'Phase and period dates to start; add more '
            'only if you want to.',
      ),
      (
        AppIcons.locked,
        'Private stays private',
        'Intimacy, tests and notes '
            'can never be shared.',
      ),
      (
        AppIcons.pauseCircle,
        'Stop any time',
        'Pause or stop with one tap. '
            'Nothing is sent without you.',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Share your cycle with someone you trust.',
          style: AppTextStyles.heading(fontSize: 30),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Give a partner a gentle view of how your cycle is going, with tips '
          'on how to support you. Works offline, no account needed.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              for (final (icon, title, body) in points)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.surface,
                          borderRadius: BorderRadius.circular(
                            AppRadii.compact + 2,
                          ),
                        ),
                        child: Icon(icon, size: 20, color: accent.text),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTextStyles.body(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ).copyWith(color: context.inkColor),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              body,
                              style: AppTextStyles.body(
                                fontSize: 14,
                                height: 1.4,
                              ).copyWith(color: context.mutedColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SectionGap(),
        PrimaryButton(
          key: const ValueKey('partner-start-setup'),
          label: 'Set up sharing',
          icon: AppIcons.partner,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const PartnerSetupScreen()),
          ),
        ),
      ],
    );
  }
}

/// After setup: status, actions and every control.
class _SharingHub extends ConsumerWidget {
  const _SharingHub({required this.settings});

  final PartnerShareSettings settings;

  Future<void> _set(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (context.mounted) {
        showAppToast(
          context,
          message: 'Could not save. Your sharing is unchanged.',
          kind: ToastKind.error,
        );
      }
    }
  }

  Future<void> _stop(BuildContext context, WidgetRef ref) async {
    final confirmed = await showAppSheet<bool>(
      context: context,
      title: 'Stop sharing?',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nothing more leaves this phone, and live connections are '
              'revoked on the server straight away. A code you already sent '
              'stays readable to whoever has it until it expires (7 days).',
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              key: const ValueKey('partner-confirm-stop'),
              label: 'Stop sharing',
              destructive: true,
              icon: AppIcons.blocked,
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Keep sharing',
              outlined: true,
              onPressed: () => Navigator.of(sheet).pop(false),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final allRevoked = await ref
        .read(partnerShareSettingsProvider.notifier)
        .stopSharing();
    if (!context.mounted) return;
    showAppToast(
      context,
      message: allRevoked
          ? 'Sharing stopped'
          : 'Sharing stopped on this phone. A live connection could not be '
                'revoked yet; retry from Live updates when online.',
      kind: allRevoked ? ToastKind.success : ToastKind.warning,
    );
  }

  Future<void> _editNote(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: settings.note);
    final saved = await showAppSheet<String>(
      context: context,
      title: 'A message from you',
      child: Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sent word for word with your updates, if “A message from you” '
              'is switched on.',
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              maxLength: PartnerShareSettings.maxNoteLength,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'e.g. Low energy this week — takeaway tonight?',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'Save message',
              onPressed: () => Navigator.of(sheet).pop(controller.text),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (saved == null || !context.mounted) return;
    await _set(
      context,
      () => ref.read(partnerShareSettingsProvider.notifier).setNote(saved),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(partnerShareSettingsProvider.notifier);
    final live = ref.watch(partnerLiveProvider).valueOrNull;
    final liveLinks = live == null
        ? 0
        : live.links
              .where((l) => l.ownerId == live.userId && !l.revoked)
              .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusCard(settings: settings, liveLinks: liveLinks),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          key: const ValueKey('partner-send-update'),
          label: 'Send an update',
          icon: AppIcons.share,
          onPressed: settings.isSharing
              ? () => showPartnerShareSheet(context, ref)
              : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        PrimaryButton(
          key: const ValueKey('partner-preview'),
          label: 'Preview what they see',
          icon: AppIcons.eye,
          outlined: true,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const PartnerPreviewScreen(),
            ),
          ),
        ),
        const SectionGap(),
        for (final (title, categories) in _categoryGroups) ...[
          GlassGroup(
            // ListRow has no gutter of its own; the group supplies it.
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            dividerInset: 56,
            title: title,
            subtitle: title == 'Fertility estimates'
                ? 'Estimates only, never contraception'
                : null,
            children: [
              for (final c in categories)
                ListRow(
                  key: ValueKey('partner-category-${c.wire}'),
                  icon: partnerCategoryIcon(c),
                  title: c.label,
                  subtitle:
                      c == PartnerCategory.note && settings.note.isNotEmpty
                      ? '“${settings.note}”'
                      : c.description,
                  showDivider: false,
                  onTap: c == PartnerCategory.note
                      ? () => _editNote(context, ref)
                      : null,
                  trailing: AppToggle(
                    value: settings.categories.contains(c),
                    semanticLabel: 'Share ${c.label}',
                    onChanged: (on) =>
                        _set(context, () => notifier.setCategory(c, on)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Semantics(
          header: true,
          child: const SectionHeader(
            title: 'How far back',
            subtitle: 'Applies to recorded periods',
          ),
        ),
        SegmentedTabs<PartnerHistoryWindow>(
          semanticLabel: 'How far back recorded periods are shared',
          segments: [
            for (final w in PartnerHistoryWindow.values)
              SegmentOption(value: w, label: w.label),
          ],
          value: settings.historyWindow,
          onChanged: (w) => _set(context, () => notifier.setHistoryWindow(w)),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          settings.historyWindow.description,
          style: AppTextStyles.body(
            fontSize: 13,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        const _NeverShared(),
        const SectionGap(),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'Live updates',
          subtitle: 'Optional: keeps your partner’s view current',
          children: [
            ListRow(
              icon: AppIcons.hub,
              title: live != null && live.signedIn
                  ? (liveLinks == 0
                        ? 'No live connections'
                        : '$liveLinks live ${liveLinks == 1 ? 'connection' : 'connections'}')
                  : 'Connect a partner server',
              subtitle: live != null && live.signedIn
                  ? 'Invite, change access or revoke'
                  : 'Without it, send updates as codes',
              showDivider: false,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const PartnerLiveOwnerScreen(),
                ),
              ),
            ),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'Control',
          children: [
            ListRow(
              key: const ValueKey('partner-pause'),
              icon: AppIcons.pauseCircle,
              title: 'Pause sharing',
              subtitle: 'Nothing is sent or shown while paused',
              showDivider: false,
              trailing: AppToggle(
                value: settings.paused,
                semanticLabel: 'Pause sharing',
                onChanged: (v) => _set(context, () => notifier.setPaused(v)),
              ),
            ),
            ListRow(
              key: const ValueKey('partner-stop'),
              icon: AppIcons.blocked,
              title: 'Stop sharing',
              subtitle: 'Withdraws consent and revokes live access',
              danger: true,
              showDivider: false,
              onTap: () => _stop(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.settings, required this.liveLinks});

  final PartnerShareSettings settings;
  final int liveLinks;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final who = settings.partnerName.isEmpty
        ? 'your partner'
        : settings.partnerName;
    final String headline;
    final String detail;
    if (settings.paused) {
      headline = 'Sharing is paused';
      detail = 'Nothing is being sent to $who.';
    } else if (settings.categories.isEmpty) {
      headline = 'Nothing selected';
      detail = 'Switch on at least one thing below to share with $who.';
    } else {
      headline = 'Sharing with $who';
      final n = settings.categories.length;
      detail =
          '$n ${n == 1 ? 'thing' : 'things'} shared'
          '${liveLinks > 0 ? ' · live updates on' : ''}';
    }
    final last = settings.lastSharedAt;
    // Plain glass: the accent lives in the icon disc, so the copy keeps
    // full ink contrast in every palette.
    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: settings.paused ? context.lineColor : accent.fill,
            ),
            child: Icon(
              settings.paused ? AppIcons.pause : AppIcons.partner,
              color: settings.paused ? context.mutedColor : accent.onFill,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headline,
                    style: AppTextStyles.heading(
                      fontSize: 22,
                    ).copyWith(color: context.inkColor),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    detail,
                    style: AppTextStyles.body(
                      fontSize: 14,
                    ).copyWith(color: context.mutedColor),
                  ),
                  Text(
                    last == null
                        ? 'No update sent yet'
                        : 'Last sent ${DateFormat('d MMM, HH:mm').format(last)}',
                    style: AppTextStyles.body(
                      fontSize: 12,
                    ).copyWith(color: context.subtleColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeverShared extends StatelessWidget {
  const _NeverShared();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      emphasis: CardEmphasis.outlined,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.locked, size: 18, color: context.accent.text),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Never shared',
                style: AppTextStyles.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final item in PartnerShareSettings.neverShared)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                item,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.4,
                ).copyWith(color: context.mutedColor),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'These have no switch, so they cannot be sent by mistake.',
            style: AppTextStyles.body(
              fontSize: 12,
            ).copyWith(color: context.subtleColor),
          ),
        ],
      ),
    );
  }
}

// ── Guided setup ─────────────────────────────────────────────────────────────

/// Who → what → consent. Nothing is saved until the last step's tick.
class PartnerSetupScreen extends ConsumerStatefulWidget {
  const PartnerSetupScreen({super.key});

  @override
  ConsumerState<PartnerSetupScreen> createState() => _PartnerSetupScreenState();
}

class _PartnerSetupScreenState extends ConsumerState<PartnerSetupScreen> {
  final _name = TextEditingController();
  int _step = 0;
  final Set<PartnerCategory> _chosen = {
    ...PartnerShareSettings.suggestedCategories,
  };
  PartnerHistoryWindow _window = PartnerHistoryWindow.oneCycle;
  bool _consent = false;
  bool _saving = false;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _who =>
      _name.text.trim().isEmpty ? 'your partner' : _name.text.trim();

  Future<void> _finish() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(partnerShareSettingsProvider.notifier)
          .completeSetup(
            categories: _chosen,
            partnerName: _name.text,
            historyWindow: _window,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppToast(context, message: 'Sharing is set up');
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not save. Nothing is being shared.',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _next() {
    if (_step == 0) {
      final error = PartnerShareSettings.validateName(_name.text);
      setState(() => _nameError = error);
      if (error != null) return;
    }
    if (_step < 2) setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final canContinue = switch (_step) {
      0 => true,
      1 => _chosen.isNotEmpty,
      _ => _consent && !_saving,
    };
    return GlassPageScaffold(
      title: 'Set up sharing',
      bottomBar: Row(
        children: [
          if (_step > 0) ...[
            Expanded(
              child: PrimaryButton(
                label: 'Back',
                outlined: true,
                onPressed: _saving ? null : () => setState(() => _step--),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            flex: 2,
            child: PrimaryButton(
              key: const ValueKey('partner-setup-next'),
              label: _step == 2 ? 'Start sharing' : 'Continue',
              icon: _step == 2 ? AppIcons.check : AppIcons.arrowForward,
              loading: _saving,
              onPressed: canContinue ? (_step == 2 ? _finish : _next) : null,
            ),
          ),
        ],
      ),
      children: [
        _StepDots(step: _step),
        const SizedBox(height: AppSpacing.lg),
        AnimatedSwitcher(
          duration: motion(AppDurations.normal),
          switchInCurve: AppCurves.out,
          child: KeyedSubtree(
            key: ValueKey(_step),
            child: switch (_step) {
              0 => _whoStep(),
              1 => _whatStep(),
              _ => _consentStep(),
            },
          ),
        ),
      ],
    );
  }

  Widget _whoStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Who are you sharing with?',
        style: AppTextStyles.heading(fontSize: 28),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Just for you, so you remember who sees your updates. Optional.',
        style: AppTextStyles.body(
          fontSize: 15,
          height: 1.45,
        ).copyWith(color: context.mutedColor),
      ),
      const SizedBox(height: AppSpacing.lg),
      TextField(
        key: const ValueKey('partner-setup-name'),
        controller: _name,
        textCapitalization: TextCapitalization.words,
        maxLength: PartnerShareSettings.maxNameLength,
        decoration: InputDecoration(
          labelText: 'Their name',
          errorText: _nameError,
        ),
      ),
    ],
  );

  Widget _whatStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'What should $_who see?',
        style: AppTextStyles.heading(fontSize: 28),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'We suggest starting small. You can change this any time.',
        style: AppTextStyles.body(
          fontSize: 15,
          height: 1.45,
        ).copyWith(color: context.mutedColor),
      ),
      const SizedBox(height: AppSpacing.lg),
      for (final (title, categories) in _categoryGroups) ...[
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: title,
          children: [
            for (final c in categories)
              ListRow(
                key: ValueKey('partner-setup-${c.wire}'),
                icon: partnerCategoryIcon(c),
                title: c.label,
                subtitle: c.description,
                showDivider: false,
                trailing: AppToggle(
                  value: _chosen.contains(c),
                  semanticLabel: 'Share ${c.label}',
                  onChanged: (on) =>
                      setState(() => on ? _chosen.add(c) : _chosen.remove(c)),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (_chosen.contains(PartnerCategory.history)) ...[
        const SizedBox(height: AppSpacing.sm),
        SegmentedTabs<PartnerHistoryWindow>(
          semanticLabel: 'How far back recorded periods are shared',
          segments: [
            for (final w in PartnerHistoryWindow.values)
              SegmentOption(value: w, label: w.label),
          ],
          value: _window,
          onChanged: (w) => setState(() => _window = w),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      const _NeverShared(),
    ],
  );

  Widget _consentStep() {
    final chosen = [
      for (final c in PartnerCategory.values)
        if (_chosen.contains(c)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Check and confirm', style: AppTextStyles.heading(fontSize: 28)),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '$_who will be able to see:',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          children: [
            for (final c in chosen)
              ListRow(
                icon: partnerCategoryIcon(c),
                title: c.label,
                subtitle: c == PartnerCategory.history
                    ? _window.description
                    : null,
                showDivider: false,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          emphasis: CardEmphasis.outlined,
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => setState(() => _consent = !_consent),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                key: const ValueKey('partner-setup-consent'),
                value: _consent,
                onChanged: (v) => setState(() => _consent = v ?? false),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'I choose to share these with $_who. I understand I can '
                    'pause or stop at any time, and that estimates are not '
                    'medical advice or contraception.',
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.45,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final motion = Motion.of(context);
    return Semantics(
      label: 'Step ${step + 1} of 3',
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: motion(AppDurations.normal),
                height: 4,
                decoration: BoxDecoration(
                  color: i <= step ? accent.fill : context.lineColor,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            if (i < 2) const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

// ── Partner server setup (live sync) ─────────────────────────────────────────

class PartnerServerSetupScreen extends ConsumerStatefulWidget {
  const PartnerServerSetupScreen({super.key});
  @override
  ConsumerState<PartnerServerSetupScreen> createState() =>
      _PartnerServerSetupScreenState();
}

class _PartnerServerSetupScreenState
    extends ConsumerState<PartnerServerSetupScreen> {
  final _url = TextEditingController(
    text: 'https://wjulenqvpfectkuguwny.supabase.co',
  );
  final _key = TextEditingController();
  bool _agreed = false;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    final config = ref.read(partnerSyncRepositoryProvider).configuration;
    if (config != null) {
      _url.text = config.url;
      _key.text = config.publicKey;
    }
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final ok = await ref
        .read(partnerLiveProvider.notifier)
        .connect(PartnerServerConfig(_url.text.trim(), _key.text.trim()));
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final state =
        ref.watch(partnerLiveProvider).valueOrNull ?? const PartnerLiveState();
    if (!_seeded && state.configured) {
      final configuration = ref
          .read(partnerSyncRepositoryProvider)
          .configuration;
      if (configuration != null) {
        _url.text = configuration.url;
        _key.text = configuration.publicKey;
        _seeded = true;
      }
    }
    return GlassPageScaffold(
      title: 'Connect this device',
      bottomBar: PrimaryButton(
        label: state.busy ? 'Connecting…' : 'Connect device',
        icon: AppIcons.link,
        loading: state.busy,
        onPressed: state.busy || !_agreed ? null : _connect,
      ),
      children: [
        Text('Live updates', style: AppTextStyles.heading(fontSize: 28)),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'A partner server keeps your partner’s view current without new '
          'codes. Your tracking stays on this phone; only what you choose to '
          'share is sent.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Partner server URL'),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _key,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Publishable / anon key',
            helperText:
                'Public key only. Never enter a secret or service-role key.',
            helperMaxLines: 3,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          emphasis: CardEmphasis.outlined,
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => setState(() => _agreed = !_agreed),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Create a device session on this server. It receives your '
                    'connection and network address. Choosing what to share '
                    'is a separate step.',
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.45,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (state.error != null) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            title: 'Connection not ready',
            message: state.error!,
          ),
        ],
        if (state.error != null && state.signedIn) ...[
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Reauthorize with a new device identity',
            outlined: true,
            onPressed: state.busy || !_agreed
                ? null
                : () async {
                    final confirmed = await confirmAction(
                      context,
                      title: 'Create a new device identity?',
                      message:
                          'This forgets the current session. Existing connections belong to the old identity and may no longer be manageable from this phone. Their server permissions are not revoked by forgetting the session. Keep this identity if you still need to revoke access, or ask your server administrator to help.',
                      confirmLabel: 'Forget identity',
                      destructive: true,
                    );
                    if (!confirmed || !mounted) return;
                    await ref
                        .read(partnerSyncRepositoryProvider)
                        .forgetLocalSession();
                    await _connect();
                  },
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const ExpansionTile(
          title: Text('Connection details'),
          children: [
            Text(
              'The server must have CycleCare’s partner migrations (002 and '
              '003) and anonymous sign-in enabled. Session tokens stay in '
              'secure device storage. Uninstalling can lose this anonymous '
              'identity; keep access to this device if you need to revoke a '
              'connection. No service-role credential belongs in the app.',
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> setPartnerStartRole(bool partner) async {
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setBool('cc.partner.start_as_partner', partner)) {
    throw StateError('Could not save start preference');
  }
}
