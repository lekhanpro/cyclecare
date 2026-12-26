import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_glance.dart';
import '../domain/insights_summary.dart';
import 'log_tiles.dart' show recordedSymbol;

TextStyle insightBody(BuildContext context) => AppTextStyles.body(
  fontSize: 15,
  height: 1.4,
).copyWith(color: context.inkColor);

TextStyle insightNote(BuildContext context) => AppTextStyles.body(
  fontSize: 13,
  height: 1.4,
).copyWith(color: context.mutedColor);

String countOf(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// One question: its name, the answer in words, then the picture.
class InsightSection extends StatelessWidget {
  const InsightSection({
    super.key,
    required this.title,
    required this.answer,
    required this.children,
    this.note,
  });

  final String title;
  final String answer;
  final List<Widget> children;

  /// What was counted, in small type under everything.
  final String? note;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.mutedColor),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          answer,
          style: AppTextStyles.body(
            fontSize: 18,
            height: 1.32,
            letterSpacing: -0.3,
            fontWeight: FontWeight.w700,
          ).copyWith(color: context.inkColor),
        ),
        if (children.isNotEmpty) const SizedBox(height: AppSpacing.lg),
        ...children,
        if (note != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(note!, style: insightNote(context)),
        ],
      ],
    ),
  );
}

/// The finding the page opens with.
class FindingCard extends StatelessWidget {
  const FindingCard({super.key, required this.finding});
  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final symbol = switch (finding.about) {
      final word? => recordedSymbol(word),
      null => null,
    };
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            finding.text,
            style: AppTextStyles.heading(
              fontSize: 24,
              height: 1.24,
            ).copyWith(color: context.inkColor),
          ),
        ),
        if (finding.basis.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(finding.basis, style: insightNote(context)),
        ],
      ],
    );
    return Padding(
      key: const ValueKey('insights-finding'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: symbol == null
          ? words
          : Flex(
              direction: large ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppSymbol(symbol, size: 72),
                const SizedBox.square(dimension: AppSpacing.md),
                if (large) words else Expanded(child: words),
              ],
            ),
    );
  }
}

/// How long cycles and periods usually are, each with where that stands.
class UsualNumbers extends StatelessWidget {
  const UsualNumbers({super.key, required this.usual, required this.onTap});

  final UsualLengths usual;

  /// Opens the page that explains the marks.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UsualRow(
          name: 'Average cycle',
          symbol: 'cycle_basics',
          days: usual.cycle,
          mark: usual.cycleMark,
          words: usual.cycleWords,
          onTap: onTap,
        ),
        Divider(height: 1, indent: 74, color: context.lineColor),
        _UsualRow(
          name: 'Average period',
          symbol: 'period',
          days: usual.period,
          mark: usual.periodMark,
          words: usual.periodWords,
          onTap: onTap,
        ),
      ],
    ),
  );
}

class _UsualRow extends StatelessWidget {
  const _UsualRow({
    required this.name,
    required this.symbol,
    required this.days,
    required this.mark,
    required this.words,
    required this.onTap,
  });

  final String name;
  final String symbol;
  final int? days;

  /// Null leaves the line out: there is nothing to compare, or the checks are
  /// turned off.
  final UsualMark? mark;
  final String? words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = this.days;
    final number = days == null ? 'Not known yet' : countOf(days, 'day');
    return SpringPressable(
      onTap: onTap,
      growth: -4,
      semanticLabel: '$name, $number',
      semanticValue: words,
      semanticHint: 'Opens the pattern checks',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
        child: Row(
          children: [
            AppSymbol(symbol, size: 44),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: insightNote(context)),
                  Text(
                    number,
                    style: AppTextStyles.body(
                      fontSize: days == null ? 16 : 19,
                      height: 1.25,
                      letterSpacing: -0.3,
                      fontWeight: FontWeight.w700,
                    ).copyWith(color: context.inkColor),
                  ),
                  if (words != null) ...[
                    const SizedBox(height: 3),
                    CalmMark(
                      standing: switch (mark) {
                        UsualMark.usual => Standing.usual,
                        UsualMark.notYet => Standing.notYet,
                        _ => Standing.worthNoting,
                      },
                      label: words,
                    ),
                  ],
                ],
              ),
            ),
            Icon(AppIcons.forward, size: 18, color: context.mutedColor),
          ],
        ),
      ),
    );
  }
}

/// Where something stands: words, a picture and a quiet colour. Never red.
class CalmMark extends StatelessWidget {
  const CalmMark({super.key, required this.standing, this.label});
  final Standing standing;

  /// In place of the usual words.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = switch (standing) {
      Standing.usual => (AppTone.sage, AppIcons.checkCircle),
      Standing.worthNoting => (AppTone.honey, AppIcons.flag),
      Standing.notYet => (AppTone.neutral, AppIcons.hourglass),
    };
    final style = AppTextStyles.body(
      fontSize: 13,
      height: 1.3,
      fontWeight: FontWeight.w500,
    ).copyWith(color: context.inkColor);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: tone.of(context).ink),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(label ?? standing.label, style: style)),
      ],
    );
  }
}

/// Keeps [child] only while its page is in front. A tab stays alive behind the
/// others, and a card that reads years of records there would work them out
/// again on every change. Its place is held, so nothing moves on the way back.
class WhileSeen extends StatefulWidget {
  const WhileSeen({super.key, required this.child});

  final Widget child;

  @override
  State<WhileSeen> createState() => _WhileSeenState();
}

class _WhileSeenState extends State<WhileSeen> {
  bool _seen = true;

  /// The room [WhileSeen.child] took. Null while it is there.
  double? _height;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = TickerMode.valuesOf(context).enabled;
    if (_seen) {
      _height = null;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _seen || _height != null) return;
        setState(() => _height = context.size?.height);
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      _height == null ? widget.child : SizedBox(height: _height);
}

/// The two pages that go further with the same records.
class FurtherCards extends StatelessWidget {
  const FurtherCards({
    super.key,
    required this.patterns,
    required this.onReport,
    required this.onYear,
  });

  /// Patterns the checks found worth a look.
  final int patterns;
  final VoidCallback onReport;

  /// Null leaves the review out: after a loss nothing here is about cycles.
  final VoidCallback? onYear;

  static Widget _picture(String symbol, double height) => Align(
    alignment: AlignmentDirectional.bottomEnd,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: AppSymbol(symbol, size: height * 0.44),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // PictureCard grows with the text up to this much.
      final scale = (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(
        1.0,
        1.5,
      );
      final stacked = scale > 1.25;
      final width = stacked || onYear == null
          ? constraints.maxWidth
          : (constraints.maxWidth - AppSpacing.md) / 2;
      final height = stacked ? 92.0 : 136.0;
      final cards = [
        PictureCard(
          key: const ValueKey('insights-report'),
          title: 'Report for an appointment',
          tone: AppTone.blue,
          width: width / scale,
          height: height,
          picture: _picture('report_for_doctor', height),
          onTap: onReport,
        ),
        if (onYear != null)
          PictureCard(
            key: const ValueKey('insights-cycle-review'),
            eyebrow: patterns == 0
                ? null
                : countOf(patterns, 'pattern to note', 'patterns to note'),
            title: 'Cycle review',
            tone: AppTone.peach,
            width: width / scale,
            height: height,
            picture: _picture('year_review', height),
            onTap: onYear,
          ),
      ];
      return Flex(
        direction: stacked ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          cards.first,
          if (cards.length > 1) ...[
            const SizedBox.square(dimension: AppSpacing.md),
            cards.last,
          ],
        ],
      );
    },
  );
}

/// The picture of a recorded symptom or mood, or a tag for a person's own word.
class WordSymbol extends StatelessWidget {
  const WordSymbol(this.word, {super.key, this.size = 32});
  final String word;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (recordedSymbol(word) case final symbol?) {
      return AppSymbol(symbol, size: size);
    }
    final roles = AppTone.neutral.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: roles.surface, shape: BoxShape.circle),
      child: SizedBox.square(
        dimension: size,
        child: Icon(AppIcons.tag, size: size * 0.5, color: roles.ink),
      ),
    );
  }
}

/// Symptoms or moods with how many days each was on, side by side.
class RecordedCounts extends StatelessWidget {
  const RecordedCounts({super.key, required this.counts});
  final List<(String word, int days)> counts;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.lg,
    runSpacing: AppSpacing.sm,
    children: [
      for (final (word, days) in counts)
        MergeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              WordSymbol(word),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    text: word,
                    style: insightBody(
                      context,
                    ).copyWith(fontWeight: FontWeight.w600),
                    children: [
                      TextSpan(
                        // The number and its word stay on one line.
                        text:
                            '  ${countOf(days, 'day').replaceAll(' ', '\u00A0')}',
                        style: insightNote(
                          context,
                        ).copyWith(fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Nothing recorded yet: what the page needs and ways to begin.
class NothingYet extends StatelessWidget {
  const NothingYet({
    super.key,
    required this.symbol,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.other,
  });

  final String symbol;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  /// A quieter second way.
  final Widget? other;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.xxxl,
    ),
    child: Column(
      children: [
        AppSymbol(symbol, size: 104),
        const SizedBox(height: AppSpacing.xl),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.heading(
              fontSize: 24,
              height: 1.24,
            ).copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          message,
          textAlign: TextAlign.center,
          style: insightBody(context).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.xl),
        GlassButton(label: actionLabel, onPressed: onAction),
        if (other != null) ...[const SizedBox(height: AppSpacing.sm), other!],
      ],
    ),
  );
}

class InsightNote extends StatelessWidget {
  const InsightNote({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xs,
      vertical: AppSpacing.sm,
    ),
    child: Text(text, style: insightNote(context)),
  );
}

class MissingInsight {
  const MissingInsight({
    required this.title,
    required this.needs,
    required this.action,
    required this.onTap,
  });
  final String title;
  final String needs;
  final String action;
  final VoidCallback onTap;
}

class MissingSection extends StatelessWidget {
  const MissingSection({super.key, required this.items});
  final List<MissingInsight> items;

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'What shows next',
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.mutedColor),
          ),
        ),
        for (final item in items) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            item.title,
            style: insightBody(context).copyWith(fontWeight: FontWeight.w600),
          ),
          Text(item.needs, style: insightNote(context)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: item.onTap,
              child: Text(
                item.action,
                semanticsLabel: '${item.action}, for ${item.title}',
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
