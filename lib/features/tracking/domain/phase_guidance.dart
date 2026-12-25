import 'package:flutter/widgets.dart' show IconData;

import '../../../core/theme/app_icons.dart';
import 'cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Phase guidance
//
// Short notes for the current estimated phase, rotated by day.
//
// Rules for every line:
//  • Suggest, never prescribe. No doses, no diagnoses, no "you should".
//  • Say nothing about focus, mood or energy "peaking". A 2025 meta-analysis
//    of 102 articles found no reliable change in thinking across the cycle
//    (PMC11913300), and a 2020 review of 78 studies found a trivial change in
//    exercise performance (PMC7497427).
//  • An estimated phase is an estimate, and never contraception.
// ─────────────────────────────────────────────────────────────────────────────

class PhaseTip {
  const PhaseTip({required this.title, required this.body, required this.icon});

  final String title;
  final String body;
  final IconData icon;
}

class PhaseGuidance {
  const PhaseGuidance._();

  static const _menstrual = <PhaseTip>[
    PhaseTip(
      icon: AppIcons.wellbeing,
      title: 'Go at your own pace',
      body:
          'Some people feel tired or crampy, others feel as usual. Heat or '
          'gentle movement may help with cramps.',
    ),
    PhaseTip(
      icon: AppIcons.nutrition,
      title: 'Iron in food',
      body:
          'Beans, lentils, red meat, nuts and fortified cereals contain iron. '
          'If periods are heavy and you feel worn out, ask about a blood test.',
    ),
    PhaseTip(
      icon: AppIcons.waves,
      title: 'Know what heavy means',
      body:
          'Changing a pad or tampon every 1 to 2 hours, or large clots, is '
          'worth mentioning to a doctor.',
    ),
    PhaseTip(
      icon: AppIcons.notes,
      title: 'Log the first day',
      body: 'The start date does the most for your next estimate.',
    ),
  ];

  static const _follicular = <PhaseTip>[
    PhaseTip(
      icon: AppIcons.insights,
      title: 'Your own pattern',
      body:
          'Some people notice more energy after their period, others notice no '
          'change. Your logs will show what is true for you.',
    ),
    PhaseTip(
      icon: AppIcons.cycle,
      title: 'The part that varies',
      body:
          'The time before ovulation changes most from cycle to cycle. That is '
          'why estimates are ranges.',
    ),
    PhaseTip(
      icon: AppIcons.exercise,
      title: 'Move how you like',
      body:
          'Large reviews have not found that most people need to change '
          'workouts by cycle phase.',
    ),
  ];

  static const _ovulation = <PhaseTip>[
    PhaseTip(
      icon: AppIcons.fertile,
      title: 'Estimated fertile days',
      body:
          'Based on past cycles. Ovulation can fall outside them. Not '
          'contraception.',
    ),
    PhaseTip(
      icon: AppIcons.discharge,
      title: 'Signs some people notice',
      body:
          'Discharge may become clear and stretchy. Some people feel a short '
          'twinge low on one side.',
    ),
    PhaseTip(
      icon: AppIcons.temperature,
      title: 'After, not before',
      body:
          'Resting temperature rises slightly after ovulation. It can suggest '
          'that ovulation has passed, not that it is coming.',
    ),
  ];

  static const _luteal = <PhaseTip>[
    PhaseTip(
      icon: AppIcons.luteal,
      title: 'Before a period',
      body:
          'Some people notice mood changes, tender breasts or poorer sleep. '
          'Others notice nothing.',
    ),
    PhaseTip(
      icon: AppIcons.pms,
      title: 'If it disrupts your life',
      body:
          'Rating how you feel each day for two cycles can help a clinician '
          'see the pattern.',
    ),
    PhaseTip(
      icon: AppIcons.nutrition,
      title: 'Hungrier than usual?',
      body: 'Appetite can rise before a period. Eating a little more is fine.',
    ),
    PhaseTip(
      icon: AppIcons.bloating,
      title: 'Bloating',
      body:
          'Drinking to thirst, regular movement and smaller meals help some '
          'people.',
    ),
  ];

  /// A tip for [phase], varied by [day] so the home screen changes daily
  /// without needing stored state.
  static PhaseTip tipFor(CyclePhase phase, {int day = 0}) {
    final tips = switch (phase) {
      CyclePhase.menstrual => _menstrual,
      CyclePhase.follicular => _follicular,
      CyclePhase.ovulation => _ovulation,
      CyclePhase.luteal => _luteal,
    };
    return tips[day.abs() % tips.length];
  }

  /// All tips for a phase, for the education and phase-detail views.
  static List<PhaseTip> allFor(CyclePhase phase) => switch (phase) {
    CyclePhase.menstrual => _menstrual,
    CyclePhase.follicular => _follicular,
    CyclePhase.ovulation => _ovulation,
    CyclePhase.luteal => _luteal,
  };
}
