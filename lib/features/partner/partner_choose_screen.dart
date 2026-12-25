import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/today_provider.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'application/partner_live_controller.dart';
import 'application/partner_policy.dart';
import 'application/partner_share_settings_controller.dart';
import 'domain/partner_help.dart';
import 'domain/partner_share_settings.dart';
import 'partner_kit.dart';
import 'partner_view.dart';

/// What the owner is about to do once they have chosen.
enum PartnerChoosePurpose { createCode, sendSnapshot, change }

/// One page to choose what is shared: a live miniature of the other phone, a
/// switch for each thing, and one sentence of consent on the button.
///
/// Returns true once the choices are saved. Nothing is saved before that.
class PartnerChooseScreen extends ConsumerStatefulWidget {
  const PartnerChooseScreen({super.key, required this.purpose});
  final PartnerChoosePurpose purpose;

  @override
  ConsumerState<PartnerChooseScreen> createState() =>
      _PartnerChooseScreenState();
}

const List<(String, List<PartnerCategory>)> _groups = [
  (
    'Your cycle',
    [
      PartnerCategory.phase,
      PartnerCategory.periodEstimate,
      PartnerCategory.history,
    ],
  ),
  ('Being supportive', [PartnerCategory.help, PartnerCategory.tips]),
  (
    'How you are today',
    [PartnerCategory.mood, PartnerCategory.symptoms, PartnerCategory.pain],
  ),
  (
    'Fertility estimates',
    [
      PartnerCategory.fertileWindow,
      PartnerCategory.ovulation,
      PartnerCategory.pms,
    ],
  ),
  ('About you', [PartnerCategory.name, PartnerCategory.note]),
];

class _PartnerChooseScreenState extends ConsumerState<PartnerChooseScreen> {
  PartnerShareSettings? _draft;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// The saved choices, or the suggestions for somebody new.
  PartnerShareSettings _start(PartnerShareSettings saved) {
    _note.text = saved.note;
    // 2.x could switch history on and set it to "None", which shared nothing.
    final none = saved.historyWindow == PartnerHistoryWindow.todayOnly;
    return saved.copyWith(
      categories: !saved.isSetUp
          ? PartnerShareSettings.suggestedCategories
          : none
          ? saved.categories.difference({PartnerCategory.history})
          : saved.categories,
      historyWindow: none ? PartnerHistoryWindow.oneCycle : null,
      paused: false,
      consentedAt: DateTime.now(),
    );
  }

  void _change(PartnerShareSettings next) => setState(() => _draft = next);

  void _toggle(PartnerCategory c, bool on) => _change(
    _draft!.copyWith(
      categories: on
          ? {..._draft!.categories, c}
          : _draft!.categories.difference({c}),
    ),
  );

  Future<void> _done() async {
    final policy = ref.read(partnerPolicyProvider);
    final draft = _draft;
    if (policy == null || draft == null) return;
    final settings = ref.read(partnerShareSettingsProvider.notifier);
    try {
      await settings.agree(draft, stage: policy);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'That could not be saved. Try again.',
          kind: ToastKind.error,
        );
      }
      return;
    }
    if (widget.purpose == PartnerChoosePurpose.createCode) {
      await ref.read(partnerLiveProvider.notifier).createCode();
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(partnerShareSettingsProvider).valueOrNull;
    if (saved == null) {
      return const GlassPageScaffold(
        title: 'What to share',
        children: [SkeletonListRows()],
      );
    }
    final draft = _draft ??= _start(saved);
    final preview = ref.watch(partnerPreviewProvider(draft));
    final busy = ref.watch(
      partnerLiveProvider.select((s) => s.valueOrNull?.busy ?? false),
    );
    final live = ref.watch(
      partnerLiveProvider.select((s) => s.valueOrNull?.available ?? false),
    );
    return GlassPageScaffold(
      title: 'What to share',
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PartnerText.muted(
            widget.purpose == PartnerChoosePurpose.sendSnapshot
                ? 'You agree to share this with anyone who gets the code.'
                : 'You agree to share this with the person you connect. You '
                      'can pause or stop at any time.',
            size: 13,
            align: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            key: const ValueKey('partner-choose-done'),
            label: switch (widget.purpose) {
              PartnerChoosePurpose.createCode => 'Create code',
              PartnerChoosePurpose.sendSnapshot => 'Make a snapshot code',
              PartnerChoosePurpose.change => 'Save',
            },
            loading: busy,
            onPressed: draft.categories.isEmpty || preview == null
                ? null
                : _done,
          ),
        ],
      ),
      children: [
        const PartnerText.muted('This is what they would see now.'),
        const SizedBox(height: AppSpacing.sm),
        if (preview == null)
          const LoadingSkeleton.block()
        else
          PartnerMiniPreview(
            snapshot: preview,
            today: ref.watch(todayProvider),
          ),
        for (final (title, categories) in _groups) ...[
          const SectionGap(),
          GlassGroup(
            title: title,
            dividerInset: 0,
            children: [
              for (final c in categories) ...[
                SwitchRow(
                  key: ValueKey('partner-choose-${c.wire}'),
                  title: c.label,
                  description: c.description,
                  value: draft.categories.contains(c),
                  showDivider: false,
                  onChanged: (on) => _toggle(c, on),
                ),
                if (draft.categories.contains(c)) ?_detail(c, draft),
              ],
            ],
          ),
        ],
        const SectionGap(),
        const _NeverShared(),
        const SizedBox(height: AppSpacing.md),
        if (live)
          const PartnerText.muted(
            'Updates are encrypted on this phone before they are sent. The '
            'server can see that two phones are linked and when, not what is '
            'shared.',
            size: 13,
          ),
      ],
    );
  }

  Widget? _detail(PartnerCategory c, PartnerShareSettings draft) => switch (c) {
    PartnerCategory.history => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: SegmentedTabs<PartnerHistoryWindow>(
        semanticLabel: 'How far back',
        segments: [
          for (final w in PartnerHistoryWindow.values)
            if (w != PartnerHistoryWindow.todayOnly)
              SegmentOption(value: w, label: w.label),
        ],
        value: draft.historyWindow,
        onChanged: (w) => _change(draft.copyWith(historyWindow: w)),
      ),
    ),
    PartnerCategory.help => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final idea in HelpIdea.values)
            SelectableChip(
              key: ValueKey('partner-help-${idea.name}'),
              label: idea.label,
              selected: draft.helps.contains(idea),
              onSelected: (on) => _change(
                draft.copyWith(
                  helps: on
                      ? {...draft.helps, idea}
                      : draft.helps.difference({idea}),
                ),
              ),
            ),
        ],
      ),
    ),
    PartnerCategory.note => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: TextField(
        key: const ValueKey('partner-choose-note-text'),
        controller: _note,
        maxLength: PartnerShareSettings.maxNoteLength,
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Quiet evening tonight?',
          labelText: 'Message',
        ),
        onChanged: (text) => _change(draft.copyWith(note: text)),
      ),
    ),
    _ => null,
  };
}

class _NeverShared extends StatelessWidget {
  const _NeverShared();

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PartnerText('Never shared', strong: true),
        for (final item in PartnerShareSettings.neverShared)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(
                    AppIcons.locked,
                    size: 15,
                    color: context.mutedColor,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: PartnerText.muted(item)),
              ],
            ),
          ),
      ],
    ),
  );
}
