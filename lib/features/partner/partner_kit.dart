import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import 'domain/partner_help.dart';
import 'domain/partner_share_settings.dart';

// Small pieces shared by the owner's and the partner's screens.

IconData partnerCategoryIcon(PartnerCategory c) => switch (c) {
  PartnerCategory.phase => AppIcons.cycle,
  PartnerCategory.periodEstimate => AppIcons.period,
  PartnerCategory.history => AppIcons.calendarRange,
  PartnerCategory.tips => AppIcons.lightbulb,
  PartnerCategory.help => AppIcons.cuddle,
  PartnerCategory.fertileWindow => AppIcons.fertile,
  PartnerCategory.ovulation => AppIcons.ovulation,
  PartnerCategory.pms => AppIcons.pms,
  PartnerCategory.mood => AppIcons.moodHappy,
  PartnerCategory.symptoms => AppIcons.symptoms,
  PartnerCategory.pain => AppIcons.pain,
  PartnerCategory.name => AppIcons.person,
  PartnerCategory.note => AppIcons.quote,
};

/// Each kind of thing keeps one colour, the same as in the log.
AppTone partnerCategoryTone(PartnerCategory c) => switch (c) {
  PartnerCategory.phase => AppTone.violet,
  PartnerCategory.periodEstimate || PartnerCategory.history => AppTone.rose,
  PartnerCategory.tips || PartnerCategory.help => AppTone.sage,
  PartnerCategory.fertileWindow || PartnerCategory.ovulation => AppTone.teal,
  PartnerCategory.pms || PartnerCategory.symptoms => AppTone.violet,
  PartnerCategory.mood => AppTone.peach,
  PartnerCategory.pain => AppTone.clay,
  PartnerCategory.name => AppTone.neutral,
  PartnerCategory.note => AppTone.magenta,
};

IconData helpIdeaIcon(HelpIdea idea) => switch (idea) {
  HelpIdea.heat => AppIcons.temperature,
  HelpIdea.food => AppIcons.cookie,
  HelpIdea.rest => AppIcons.selfCare,
  HelpIdea.sleep => AppIcons.sleep,
  HelpIdea.chores => AppIcons.home,
  HelpIdea.company => AppIcons.people,
  HelpIdea.space => AppIcons.waves,
  HelpIdea.hug => AppIcons.cuddle,
  HelpIdea.walk => AppIcons.exercise,
  HelpIdea.listen => AppIcons.chat,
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

/// A rounded icon tile in a phase colour or the accent.
class PartnerTile extends StatelessWidget {
  const PartnerTile({super.key, required this.icon, this.swatch});
  final IconData icon;
  final PhaseSwatch? swatch;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: swatch?.surface ?? context.accent.surface,
      borderRadius: BorderRadius.circular(AppRadii.compact + 2),
    ),
    child: Icon(icon, size: 20, color: swatch?.text ?? context.accent.text),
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
