import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/insights_summary.dart';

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
        const SizedBox(height: AppSpacing.lg),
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
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('insights-finding'),
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xs,
      AppSpacing.sm,
      AppSpacing.xs,
      AppSpacing.sm,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            finding.text,
            style: AppTextStyles.heading(
              fontSize: 26,
              height: 1.22,
            ).copyWith(color: context.inkColor),
          ),
        ),
        if (finding.basis.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(finding.basis, style: insightNote(context)),
        ],
      ],
    ),
  );
}

/// How long cycles and periods usually are, each with where that stands.
class UsualNumbers extends StatelessWidget {
  const UsualNumbers({
    super.key,
    required this.cycle,
    required this.period,
    required this.cycleStanding,
    required this.periodStanding,
    required this.onTap,
  });

  /// In days. Null until one is known.
  final int? cycle;
  final int? period;

  /// Null leaves the mark out: the checks are paused or turned off.
  final Standing? cycleStanding;
  final Standing? periodStanding;

  /// Opens the page that explains the marks.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UsualRow(
          name: 'Cycle',
          icon: AppIcons.cycle,
          tone: AppTone.violet,
          days: cycle,
          standing: cycleStanding,
          onTap: onTap,
        ),
        Divider(height: 1, indent: 70, color: context.lineColor),
        _UsualRow(
          name: 'Period',
          icon: AppIcons.period,
          tone: AppTone.rose,
          days: period,
          standing: periodStanding,
          onTap: onTap,
        ),
      ],
    ),
  );
}

class _UsualRow extends StatelessWidget {
  const _UsualRow({
    required this.name,
    required this.icon,
    required this.tone,
    required this.days,
    required this.standing,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final AppTone tone;
  final int? days;
  final Standing? standing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final days = this.days;
    final number = days == null ? 'Not known yet' : countOf(days, 'day');
    final standing = this.standing;
    return SpringPressable(
      onTap: onTap,
      growth: -4,
      semanticLabel: '$name, $number',
      semanticValue: standing?.label,
      semanticHint: 'Opens the pattern checks',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: roles.surface,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 40,
                child: Icon(icon, size: 21, color: roles.ink),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              // The mark drops under the number when they do not fit.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  Column(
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
                    ],
                  ),
                  if (standing != null) CalmMark(standing: standing),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where something stands: a word, a picture and a quiet colour. Never red.
class CalmMark extends StatelessWidget {
  const CalmMark({super.key, required this.standing, this.label});
  final Standing standing;

  /// In place of the usual words.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = switch (standing) {
      Standing.usual => (AppTone.sage, AppIcons.check),
      Standing.worthNoting => (AppTone.honey, AppIcons.flag),
      Standing.notYet => (AppTone.neutral, AppIcons.hourglass),
    };
    final roles = tone.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: roles.surface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(9, 6, 12, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: roles.ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label ?? standing.label,
                style: AppTextStyles.body(
                  fontSize: 13,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
  final VoidCallback onYear;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // PictureCard grows with the text up to this much.
      final scale = (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(
        1.0,
        1.5,
      );
      final stacked = scale > 1.25;
      final width = stacked
          ? constraints.maxWidth
          : (constraints.maxWidth - AppSpacing.md) / 2;
      final height = stacked ? 92.0 : 156.0;
      final cards = [
        PictureCard(
          key: const ValueKey('insights-report'),
          title: 'Report for an appointment',
          tone: AppTone.blue,
          width: width / scale,
          height: height,
          picture: const CustomPaint(painter: _ReportPicture()),
          onTap: onReport,
        ),
        PictureCard(
          key: const ValueKey('insights-cycle-review'),
          eyebrow: patterns == 0
              ? null
              : countOf(patterns, 'pattern to note', 'patterns to note'),
          title: 'Your year in review',
          tone: AppTone.peach,
          width: width / scale,
          height: height,
          picture: const CustomPaint(painter: _YearPicture()),
          onTap: onYear,
        ),
      ];
      return Flex(
        direction: stacked ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          cards.first,
          const SizedBox.square(dimension: AppSpacing.md),
          cards.last,
        ],
      );
    },
  );
}

/// A sheet of paper with a chart on it, running off the bottom of the card.
class _ReportPicture extends CustomPainter {
  const _ReportPicture();

  @override
  void paint(Canvas canvas, Size size) {
    final blue = AppTone.blue.seed;
    final page = Rect.fromLTWH(
      size.width - 96,
      size.height * 0.10,
      78,
      size.height,
    );
    canvas
      ..save()
      ..translate(page.center.dx, page.center.dy)
      ..rotate(0.09)
      ..translate(-page.center.dx, -page.center.dy)
      ..drawRRect(
        RRect.fromRectAndRadius(page.shift(const Offset(2, 4)), _corner),
        Paint()..color = blue.withValues(alpha: 0.28),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(page, _corner),
        Paint()..color = Colors.white.withValues(alpha: 0.96),
      );
    void line(double y, double width, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        page.left + 11,
        page.top + y,
        page.left + 11 + width,
        page.top + y + 5,
        const Radius.circular(2.5),
      ),
      Paint()..color = color,
    );
    line(11, 34, blue);
    line(21, 54, blue.withValues(alpha: 0.25));
    for (final (i, height) in const [14.0, 22.0, 11.0, 18.0, 26.0].indexed) {
      final left = page.left + 12 + i * 11.5;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          page.top + 62 - height,
          left + 7,
          page.top + 62,
          const Radius.circular(2.5),
        ),
        Paint()
          ..color = i == 1 || i == 4
              ? AppTone.rose.seed
              : blue.withValues(alpha: 0.55),
      );
    }
    canvas.restore();
  }

  static const _corner = Radius.circular(9);

  @override
  bool shouldRepaint(_ReportPicture old) => false;
}

/// Twelve months as a ring of dots, one for each period.
class _YearPicture extends CustomPainter {
  const _YearPicture();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 54, size.height * 0.62);
    final peach = AppTone.peach.seed;
    canvas.drawCircle(
      center,
      46,
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
    for (var i = 0; i < 12; i++) {
      final at = center + Offset.fromDirection(math.pi * (i / 6 - 0.5), 34);
      canvas.drawCircle(
        at,
        i % 3 == 0 ? 6.5 : 4.5,
        Paint()..color = i % 3 == 0 ? AppTone.rose.seed : peach,
      );
    }
    canvas.drawCircle(center, 14, Paint()..color = peach);
    canvas.drawCircle(
      center,
      7,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_YearPicture old) => false;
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
