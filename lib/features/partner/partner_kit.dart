import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import 'domain/partner_help.dart';
import 'domain/partner_share_settings.dart';

// Small pieces shared by the owner's and the partner's screens.

String partnerCategorySymbol(PartnerCategory c) => switch (c) {
  PartnerCategory.phase => 'cycle_basics',
  PartnerCategory.periodEstimate => 'period_coming',
  PartnerCategory.history => 'goal_track_cycle',
  PartnerCategory.tips => 'library',
  PartnerCategory.help => 'comfort',
  PartnerCategory.fertileWindow => 'fertile_window',
  PartnerCategory.ovulation => 'phase_ovulation',
  PartnerCategory.pms => 'premenstrual_days',
  PartnerCategory.mood => 'mood',
  PartnerCategory.symptoms => 'symptoms',
  PartnerCategory.pain => 'pain_diary',
  PartnerCategory.name => 'profile',
  PartnerCategory.note => 'a_message',
  PartnerCategory.about => 'care_other',
};

String helpIdeaSymbol(HelpIdea idea) => switch (idea) {
  HelpIdea.heat => 'heat_pad',
  HelpIdea.food => 'nutrition',
  HelpIdea.rest => 'resting',
  HelpIdea.sleep => 'restful_sleep',
  HelpIdea.company => 'partner',
  HelpIdea.space => 'some_space',
  HelpIdea.hug => 'self_care',
  HelpIdea.walk => 'walking',
  HelpIdea.chores => 'help_with_chores',
  HelpIdea.listen => 'someone_to_listen',
};

String partnerReactionSymbol(PartnerReaction reaction) => switch (reaction) {
  PartnerReaction.thinking => 'in_love',
  PartnerReaction.proud => 'proud',
  PartnerReaction.help => 'partner',
  PartnerReaction.dinner => 'nutrition',
};

/// Body copy at one of the three sizes these screens use.
class PartnerText extends StatelessWidget {
  const PartnerText(
    this.text, {
    super.key,
    this.size = 15,
    this.strong = false,
    this.muted = false,
    this.align,
  });

  const PartnerText.muted(this.text, {super.key, this.size = 14, this.align})
    : strong = false,
      muted = true;

  final String text;
  final double size;
  final bool strong;
  final bool muted;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: AppTextStyles.body(
      fontSize: size,
      height: 1.45,
      fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
    ).copyWith(color: muted ? context.mutedColor : context.inkColor),
  );
}

/// Rows on one glass panel, sized for [ListRow], which brings its own gutter.
class PartnerGroup extends StatelessWidget {
  const PartnerGroup({
    super.key,
    this.title,
    this.subtitle,
    required this.children,
  });
  final String? title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlassGroup(
    title: title,
    subtitle: subtitle,
    padding: EdgeInsets.zero,
    dividerInset: AppSpacing.lg + 44 + AppSpacing.md,
    children: [
      for (final child in children)
        child is ListRow
            ? child
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: child,
              ),
    ],
  );
}

/// "today", "yesterday" or "12 Dec". Never a clock time: an update leaves right
/// after a change, so a time would say when the other person was awake with the
/// app open. Another time zone can make it tomorrow, which is today as well.
String partnerWhen(DateTime when, DateTime now) {
  final local = when.toLocal();
  return switch (calendarDaysBetween(local, now)) {
    <= 0 => 'today',
    1 => 'yesterday',
    _ => DateFormat('d MMM').format(local),
  };
}

/// "482 913", easier to compare aloud than six digits in a row.
String groupedSafetyNumber(String digits) =>
    '${digits.substring(0, 3)} ${digits.substring(3)}';

/// A pane in the wash of one [tone], for what should stand out from the white
/// cards. Its corners cut what is drawn in it.
class TonedPane extends StatelessWidget {
  const TonedPane({
    super.key,
    required this.tone,
    required this.child,
    this.radius = AppRadii.hero,
    this.onTap,
    this.semanticLabel,
  });

  final AppTone tone;
  final Widget child;
  final double radius;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    final pane = LiquidBox(
      width: double.infinity,
      decoration: tonedGlass(context, tone, corners),
      child: ClipRRect(borderRadius: corners, child: child),
    );
    final tap = onTap;
    if (tap == null) return pane;
    return SpringPressable(
      onTap: tap,
      growth: -4,
      semanticLabel: semanticLabel,
      excludeChildSemantics: semanticLabel != null,
      borderRadius: corners,
      child: pane,
    );
  }
}

/// Something to say aloud, in a bubble with its tail to the lower left.
class SayBubble extends StatelessWidget {
  const SayBubble(this.words, {super.key, this.size = 17});
  final String words;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(context.cardColor),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11 + _BubblePainter.tail),
      child: Text(
        '“$words”',
        style: AppTextStyles.body(
          fontSize: size,
          height: 1.35,
          fontWeight: FontWeight.w500,
        ).copyWith(color: context.inkColor),
      ),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.color);
  final Color color;

  static const double tail = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromLTRBR(
      0,
      0,
      size.width,
      size.height - tail,
      const Radius.circular(20),
    );
    final base = size.height - tail;
    final path = Path()
      ..addRRect(body)
      ..moveTo(24, base - 2)
      ..cubicTo(24, base + 5, 21, base + 8, 15, size.height)
      ..cubicTo(27, size.height - 1, 37, base + 5, 40, base - 2)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}

/// A symbol and a word in a pill that is read, not pressed.
class PartnerWord extends StatelessWidget {
  const PartnerWord({super.key, required this.symbol, required this.text});
  final String symbol;
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: const StadiumBorder(),
      color: AppTone.neutral.of(context).surface.withValues(alpha: 0.8),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 14, 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSymbol(symbol, size: 32),
          const SizedBox(width: AppSpacing.sm),
          Flexible(child: PartnerText(text, size: 14)),
        ],
      ),
    ),
  );
}
