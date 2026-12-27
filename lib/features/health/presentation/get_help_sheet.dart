import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/help_region_controller.dart';
import '../domain/help_lines.dart';
import '../domain/urgent_advice.dart';

/// Opens the dialler with a number filled in, or a page in the browser. The
/// person still has to press call. Replaceable in tests.
final helpLauncherProvider = Provider<Future<bool> Function(Uri uri)>(
  (_) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// Emergency, health and crisis numbers for the person's country. Works
/// offline. Pass [reason] to lead with the advice that fits.
Future<void> showGetHelpSheet(BuildContext context, {UrgentReason? reason}) =>
    showAppSheet<void>(
      context: context,
      title: 'Get help',
      child: GetHelpContent(reason: reason),
    );

class GetHelpContent extends ConsumerStatefulWidget {
  const GetHelpContent({super.key, this.reason});

  final UrgentReason? reason;

  @override
  ConsumerState<GetHelpContent> createState() => _GetHelpContentState();
}

class _GetHelpContentState extends ConsumerState<GetHelpContent> {
  bool _choosing = false;
  String? _failed;

  Future<void> _open(Uri uri, String fallback) async {
    var ok = false;
    try {
      ok = await ref.read(helpLauncherProvider)(uri);
    } catch (_) {
      // Reported below: the number stays readable either way.
    }
    if (mounted) setState(() => _failed = ok ? null : fallback);
  }

  @override
  Widget build(BuildContext context) {
    final region = ref.watch(helpRegionProvider);
    final reason = widget.reason;
    final advice = reason == null ? null : urgentAdvice(reason);
    final muted = AppTextStyles.body(
      fontSize: 13,
      height: 1.45,
    ).copyWith(color: context.mutedColor);
    final numbers = [...region.numbers];
    // Someone in crisis should not have to read past a general health line.
    if (advice?.isCrisis ?? false) {
      numbers.sort(
        (a, b) => (a == region.crisis ? 0 : 1) - (b == region.crisis ? 0 : 1),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (advice != null) ...[
          UrgentAdviceText(advice: advice),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (region.emergency == null)
          const InfoBanner(
            symbol: 'help_now',
            tone: AppColors.error,
            title: 'Call your local emergency number',
            message:
                'CycleCare has no checked numbers for your country. 112 works '
                'on mobile phones in many countries.',
          ),
        for (final number in numbers)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ActionTile(
              symbol: 'help_now',
              title: '${number.label}: ${number.number}',
              subtitle: number.note,
              // It opens the phone, not a page.
              trailing: const SizedBox.shrink(),
              onTap: () => _open(
                Uri(scheme: 'tel', path: number.dialable),
                'Could not open the phone app. Dial ${number.number}.',
              ),
            ),
          ),
        if (region.crisis == null) ...[
          const SizedBox(height: AppSpacing.sm),
          ActionTile(
            icon: AppIcons.external,
            title: 'Find a crisis line',
            subtitle: 'findahelpline.com, opens in your browser',
            trailing: const SizedBox.shrink(),
            onTap: () => _open(
              Uri.parse(findAHelplineUrl),
              'Could not open the page. Go to findahelpline.com.',
            ),
          ),
        ],
        if (_failed != null) ...[
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: InfoBanner(icon: AppIcons.info, message: _failed!),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        ListRow(
          icon: AppIcons.location,
          title: 'Country',
          value: region.name,
          showDivider: false,
          onTap: () => setState(() => _choosing = !_choosing),
        ),
        if (_choosing)
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final option in helpRegions)
                SelectableChip(
                  label: option.name,
                  selected: option.code == region.code,
                  onSelected: (_) {
                    ref.read(helpRegionProvider.notifier).choose(option);
                    setState(() {
                      _choosing = false;
                      _failed = null;
                    });
                  },
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          numbers.isEmpty
              ? 'Tapping a number opens your phone app. Nothing is called '
                    'until you press call.'
              : 'Tapping a number opens your phone app. Nothing is called '
                    'until you press call. Checked '
                    '${DateFormat.yMMMMd().format(helpLinesChecked)} on '
                    '${{for (final n in numbers) Uri.parse(n.source).host}.join(', ')}.',
          style: muted,
        ),
      ],
    );
  }
}

/// The fixed words of an [UrgentAdvice]: heading, then one idea per line.
class UrgentAdviceText extends StatelessWidget {
  const UrgentAdviceText({super.key, required this.advice});

  final UrgentAdvice advice;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          advice.title,
          style: AppTextStyles.body(
            fontSize: 17,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ).copyWith(color: context.inkColor),
        ),
        for (final line in advice.body)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              line,
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: context.inkColor),
            ),
          ),
      ],
    ),
  );
}
