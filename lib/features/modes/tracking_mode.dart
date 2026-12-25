import 'package:flutter/material.dart';

import '../../core/theme/app_icons.dart';
import '../tracking/domain/cycle_models.dart';

class TrackingModeDescription {
  const TrackingModeDescription(this.title, this.intro, this.focus, this.icon);
  final String title, intro;
  final List<String> focus;
  final IconData icon;
}

TrackingModeDescription describeTrackingMode(TrackingGoal goal) =>
    switch (goal) {
      TrackingGoal.trackPeriods => const TrackingModeDescription(
        'Your cycle',
        'Keep period dates, daily observations and estimates together.',
        [
          'Period dates and cycle calendar',
          'Daily check-ins and reminders',
          'Cycle history and reports',
        ],
        AppIcons.goalTrack,
      ),
      TrackingGoal.tryingToConceive => const TrackingModeDescription(
        'Your fertility journal',
        'Bring calendar estimates and recorded fertility signs into one view.',
        [
          'Your estimated fertile days, and why',
          'Temperature, LH, mucus and sex on one chart',
          'When a test is worth taking, and when to ask for help',
        ],
        AppIcons.goalConceive,
      ),
      TrackingGoal.pregnancy => const TrackingModeDescription(
        'Your pregnancy space',
        'Follow your pregnancy from a scan, last period, conception or IVF date.',
        [
          'Your week, and when to get help',
          'Appointments with questions to ask',
          'Lists, birth preferences and a contraction timer',
        ],
        AppIcons.goalPregnancy,
      ),
      TrackingGoal.perimenopause => const TrackingModeDescription(
        'Your changing patterns',
        'Keep a clear record of cycle changes and how you feel.',
        [
          'One-tap hot flush log',
          'Sleep, and months since your last period',
          'What your cycles show, in plain words',
        ],
        AppIcons.goalPerimenopause,
      ),
      TrackingGoal.symptomWellness => const TrackingModeDescription(
        'Your daily wellbeing',
        'Focus on symptoms, mood and daily care at your own pace.',
        [
          'Symptoms, mood, sleep and energy',
          'Coverage and patterns from recorded days',
          'Pain diary and care-team reports',
        ],
        AppIcons.goalWellness,
      ),
    };

String modeBoundary(TrackingGoal goal) => switch (goal) {
  TrackingGoal.tryingToConceive =>
    'Calendar estimates and LH results do not confirm ovulation or contraceptive safe days.',
  TrackingGoal.pregnancy =>
    'Period and fertility estimates pause during pregnancy. Follow your care team’s guidance.',
  TrackingGoal.perimenopause =>
    'Logged changes do not diagnose perimenopause. Estimates can be less useful when cycles vary.',
  _ =>
    'Patterns describe your records. Estimates are not diagnoses or contraception.',
};
