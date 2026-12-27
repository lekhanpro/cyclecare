import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'domain/partner_about.dart';
import 'partner_kit.dart';
import 'partner_offers_screen.dart' show AboutWords;

/// The small things on the partner's Us page.
class AboutPane extends StatelessWidget {
  const AboutPane({
    super.key,
    required this.name,
    required this.shared,
    required this.own,
    required this.onWrite,
  });

  final String? name;

  /// Written by the person themself.
  final Map<AboutLine, String> shared;

  /// Written down on this phone, by asking.
  final Map<AboutLine, String> own;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final mine = {
      for (final MapEntry(:key, :value) in own.entries)
        if (!shared.containsKey(key)) key: value,
    };
    final empty = shared.isEmpty && mine.isEmpty;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              name == null
                  ? 'The small things'
                  : 'The small things about $name',
              style: AppTextStyles.heading(
                fontSize: 21,
                height: 1.2,
              ).copyWith(color: context.inkColor),
            ),
          ),
          if (empty) ...[
            const SizedBox(height: AppSpacing.md),
            // What could stand here, so the card explains itself.
            const ExcludeSemantics(
              child: Row(
                children: [
                  AppSymbol('nutrition', size: 52),
                  SizedBox(width: AppSpacing.sm),
                  AppSymbol('warm_drink', size: 52),
                  SizedBox(width: AppSpacing.sm),
                  AppSymbol('film_night', size: 52),
                  SizedBox(width: AppSpacing.sm),
                  AppSymbol('not_that', size: 52),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const PartnerText(
              'Comfort food, tea or coffee, a film for a bad day, what not to '
              'do. Ask over dinner, and write it down here.',
            ),
          ],
          for (final MapEntry(:key, :value) in shared.entries) ...[
            const SizedBox(height: AppSpacing.lg),
            AboutWords(line: key, words: value),
          ],
          if (mine.isNotEmpty) ...[
            if (shared.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              const PartnerText.muted('You wrote these down', size: 13),
            ],
            for (final MapEntry(:key, :value) in mine.entries) ...[
              const SizedBox(height: AppSpacing.lg),
              AboutWords(line: key, words: value),
            ],
          ],
          const SizedBox(height: AppSpacing.lg),
          GlassButton(
            key: const ValueKey('partner-about-write'),
            label: mine.isEmpty ? 'Write something down' : 'Change your notes',
            icon: AppIcons.edit,
            kind: GlassButtonKind.tonal,
            expand: true,
            onPressed: onWrite,
          ),
          const SizedBox(height: AppSpacing.sm),
          const PartnerText.muted(
            'What you write stays on this phone.',
            size: 13,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
