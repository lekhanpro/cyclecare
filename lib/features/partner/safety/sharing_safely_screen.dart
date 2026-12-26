import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/help_region_controller.dart';
import '../../health/domain/help_lines.dart';
import '../../health/presentation/get_help_sheet.dart'
    show helpLauncherProvider;
import '../partner_kit.dart';
import 'abuse_lines.dart';

/// "Sharing safely": the same plain page for both people.
///
/// It keeps nothing, not even that it was opened or which country was looked at,
/// and nothing that anybody logged ever leads here. A partner who looks through
/// the phone finds the same row whatever has happened.
class SharingSafelyScreen extends ConsumerStatefulWidget {
  const SharingSafelyScreen({super.key});

  @override
  ConsumerState<SharingSafelyScreen> createState() =>
      _SharingSafelyScreenState();
}

class _SharingSafelyScreenState extends ConsumerState<SharingSafelyScreen> {
  HelpRegion? _picked;
  bool _choosing = false;
  String? _failed;

  /// The advice, from the safety plans of NNEDV's Safety Net project
  /// (techsafety.org) in our own words.
  static const _advice = [
    (
      'some_space',
      'Pausing and stopping look the same',
      'Both look like a day without an update. We do not tell them, but they '
          'may notice.',
    ),
    (
      'partner',
      'You can share less',
      'You do not have to stop. Switch one thing off, or a few. You never have '
          'to give a reason.',
    ),
    (
      'journal',
      'They may have kept a copy',
      'Anything they have seen can be a photo or a note by now. Stopping does '
          'not take that back.',
    ),
    (
      'privacy_lock',
      'If someone checks your phone',
      'Look for help on another one. A call can stay in the call list of this '
          'phone, and a page in its browser.',
    ),
    (
      'someone_to_listen',
      'If you are afraid of what they would do',
      'Talk to trained people before you change anything here. They can help '
          'you plan the safest way.',
    ),
  ];

  Future<void> _open(Uri uri, String fallback) async {
    var ok = false;
    try {
      ok = await ref.read(helpLauncherProvider)(uri);
    } catch (_) {
      // Said below. The number stays readable either way.
    }
    if (mounted) setState(() => _failed = ok ? null : fallback);
  }

  Widget _call(HelpNumber number, String symbol) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: ActionTile(
      symbol: symbol,
      title: number.number.replaceAll(' ', '\u00A0'),
      subtitle: [number.label, ?number.note].join('. '),
      trailing: const SizedBox.shrink(),
      onTap: () => _open(
        Uri(scheme: 'tel', path: number.dialable),
        'Could not open the phone app. Dial ${number.number}.',
      ),
    ),
  );

  Widget _page(String url, String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: ActionTile(
      icon: AppIcons.external,
      title: title,
      subtitle: subtitle,
      trailing: const SizedBox.shrink(),
      onTap: () => _open(
        Uri.parse(url),
        'Could not open the page. Go to ${Uri.parse(url).host}.',
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final HelpRegion region = _picked ?? ref.watch(helpRegionProvider);
    final lines = abuseLinesFor(region);
    final local = abuseLinePageFor(region);
    final emergency = region.emergency;
    return GlassPageScaffold(
      title: 'Sharing safely',
      bottomBar: PrimaryButton(
        key: const ValueKey('safety-leave'),
        label: 'Leave',
        // Replaces the pages underneath, so Back does not come here again.
        onPressed: () => context.go(AppRoutes.home),
      ),
      children: [
        const PartnerText(
          'What you share is yours. Nobody should push you to share, or to keep '
          'sharing.',
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final (symbol, title, text) in _advice) ...[
          MergeSemantics(
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSymbol(symbol, size: 44),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PartnerText(title, strong: true),
                        const SizedBox(height: AppSpacing.xxs),
                        PartnerText.muted(text),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const SectionGap(),
        const SectionHeader(title: 'In danger now'),
        if (emergency != null)
          _call(emergency, 'help_now')
        else
          const InfoBanner(
            symbol: 'help_now',
            tone: AppColors.error,
            title: 'Call your local emergency number',
            message: '112 works on mobile phones in many countries.',
          ),
        const SectionGap(),
        const SectionHeader(title: 'People who can help you plan'),
        for (final line in lines) _call(line, 'someone_to_listen'),
        if (local != null)
          _page(
            local,
            'Lines in ${region.name}',
            'The government’s list, one for each place',
          ),
        _page(
          findAHelplineUrl,
          lines.isEmpty ? 'Find a line in your country' : 'More lines',
          'findahelpline.com, opens in your browser',
        ),
        if (_failed != null)
          Semantics(
            liveRegion: true,
            child: InfoBanner(icon: AppIcons.info, message: _failed!),
          ),
        const SizedBox(height: AppSpacing.md),
        ListRow(
          key: const ValueKey('safety-country'),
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
                  onSelected: (_) => setState(() {
                    _picked = option;
                    _choosing = false;
                    _failed = null;
                  }),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.md),
        PartnerText.muted(
          [
            'Tapping a number opens your phone app. Nothing is called until you '
                'press call.',
            if (lines.isNotEmpty)
              'Checked ${DateFormat.yMMMMd().format(abuseLinesChecked)} on '
                  '${{for (final l in lines) Uri.parse(l.source).host}.join(', ')}.',
            'CycleCare does not note that you opened this page.',
          ].join(' '),
          size: 13,
        ),
      ],
    );
  }
}

/// The way in, the same plain row on both people's pages.
class SharingSafelyRow extends StatelessWidget {
  const SharingSafelyRow({super.key});

  @override
  Widget build(BuildContext context) => PartnerGroup(
    children: [
      ListRow(
        key: const ValueKey('partner-safety'),
        symbol: 'privacy_lock',
        title: 'Sharing safely',
        showDivider: false,
        showChevron: true,
        onTap: () => context.push(AppRoutes.partnerSafety),
      ),
    ],
  );
}
