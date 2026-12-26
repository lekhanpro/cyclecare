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
  PartnerCategory.note => 'journal',
};

/// Null where no drawing shows it yet: [helpIdeaIcon] stands in.
String? helpIdeaSymbol(HelpIdea idea) => switch (idea) {
  HelpIdea.heat => 'heat_pad',
  HelpIdea.food => 'nutrition',
  HelpIdea.rest => 'resting',
  HelpIdea.sleep => 'restful_sleep',
  HelpIdea.company => 'partner',
  HelpIdea.space => 'peaceful',
  HelpIdea.hug => 'self_care',
  HelpIdea.walk => 'walking',
  HelpIdea.chores || HelpIdea.listen => null,
};

IconData? helpIdeaIcon(HelpIdea idea) => switch (idea) {
  HelpIdea.chores => AppIcons.home,
  HelpIdea.listen => AppIcons.chat,
  _ => null,
};

String partnerReactionSymbol(PartnerReaction reaction) => switch (reaction) {
  PartnerReaction.thinking => 'in_love',
  PartnerReaction.proud => 'proud',
  PartnerReaction.help => 'partner',
  PartnerReaction.dinner => 'nutrition',
};

/// The picture of an article on the partner's reading list.
String partnerArticleSymbol(String id) => switch (id) {
  'normal-period' => 'period',
  'predictions-are-ranges' => 'predictions',
  'cramps' => 'cramps',
  'pms-pmdd' => 'premenstrual_days',
  'cycle-headaches' => 'headache',
  'period-products' => 'bleeding',
  'irregular-periods' => 'late_period',
  'heavy-periods' => 'condition_heavy_bleeding',
  'endometriosis' => 'condition_endometriosis',
  'pcos' => 'condition_pcos',
  'perimenopause' => 'goal_perimenopause',
  'when-to-get-help' => 'help_now',
  _ => 'cycle_basics',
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

/// "14:20", "yesterday 14:20" or "12 Dec, 14:20".
String partnerWhen(DateTime when, DateTime now) {
  final local = when.toLocal();
  final time = DateFormat('HH:mm').format(local);
  return switch (calendarDaysBetween(local, now)) {
    0 => time,
    1 => 'yesterday $time',
    _ => '${DateFormat('d MMM').format(local)}, $time',
  };
}

/// "482 913", easier to compare aloud than six digits in a row.
String groupedSafetyNumber(String digits) =>
    '${digits.substring(0, 3)} ${digits.substring(3)}';
