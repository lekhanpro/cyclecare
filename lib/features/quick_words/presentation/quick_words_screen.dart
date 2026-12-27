import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/presentation/log_fields.dart';
import '../../tracking/presentation/log_tiles.dart';
import 'quick_words_card.dart';

/// The page at [route]: the card, and a few things people say.
class QuickWordsScreen extends StatelessWidget {
  const QuickWordsScreen({super.key, this.day});

  static const route = '/quick-words';

  /// [route] for the log of [day].
  static String routeFor(DateTime day) =>
      '$route?day=${DateFormat('yyyy-MM-dd').format(day)}';

  /// The day to record for unless the words name one. Null is today.
  final DateTime? day;

  static const _examples = [
    'Mild headache and bloated, slept 7 hours',
    'Yesterday: light flow, tired, 2 litres of water',
    'Bad cramps since morning, took ibuprofen, used a heat pad',
    'Temp 36.4, weight 58 kg, walked 30 minutes',
    'No cramps today, feeling great',
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Tell CycleCare',
    children: [
      QuickWordsCard(autofocus: true, showTitle: false, day: day),
      const SectionGap(),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Things you can say', style: logTitleStyle(context)),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Symptoms and how strong they were, moods, flow, sleep, water, '
              'temperature, weight, movement and medicines. Words it does not '
              'know are shown, never guessed, and you can keep them as a note.',
              style: logNoteStyle(context),
            ),
            for (final example in _examples)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  '"$example"',
                  style: AppTextStyles.body(
                    fontSize: 15,
                  ).copyWith(color: context.inkColor),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
