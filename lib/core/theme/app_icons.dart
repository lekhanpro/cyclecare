import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Icon registry
//
// The app shipped with 125 emoji used as icons across 13 files. Emoji are the
// wrong tool for an interface and the screenshots show every reason why:
//
//  - They are font glyphs owned by the platform, so the same code renders a
//    different picture on Android, iOS and web, and some render as a bare
//    coloured circle (the Health screen's condition markers did exactly that).
//  - They ignore the palette. A multicolour glyph next to palette-tinted text
//    is the loudest thing on the card and it is pointing at nothing.
//  - They do not respond to state, theme, or text scale the way an IconData
//    does, and they carry no semantic label.
//
// So every emoji resolves through this one file instead. Centralising it is
// what keeps the mapping consistent — thirteen screens each inventing their
// own icon for "temperature" is how an interface stops looking designed.
//
// Material's rounded set is used throughout: it matches the app's soft radii,
// and it is already bundled, so this costs no new dependency and no new asset.
// ─────────────────────────────────────────────────────────────────────────────

/// Semantic icons, named for what they mean rather than what they depict.
///
/// A call site should read `AppIcons.flow`, not `Icons.water_drop_rounded` —
/// then changing the app's idea of "flow" is one edit here instead of a sweep
/// through every screen that happens to mention it.
class AppIcons {
  AppIcons._();

  // ── Cycle and tracking ──────────────────────────────────────────────────
  static const IconData flow = Icons.water_drop_rounded;
  static const IconData period = Icons.water_drop_rounded;
  static const IconData spotting = Icons.blur_on_rounded;
  static const IconData cycle = Icons.autorenew_rounded;
  static const IconData calendar = Icons.calendar_month_rounded;
  static const IconData calendarRange = Icons.date_range_rounded;
  static const IconData fertile = Icons.eco_rounded;
  static const IconData ovulation = Icons.wb_sunny_rounded;
  static const IconData luteal = Icons.nights_stay_rounded;
  static const IconData pms = Icons.nights_stay_rounded;
  static const IconData temperature = Icons.thermostat_rounded;
  static const IconData notes = Icons.edit_note_rounded;
  static const IconData log = Icons.add_circle_rounded;

  // ── Body and symptoms ───────────────────────────────────────────────────
  static const IconData pain = Icons.healing_rounded;
  static const IconData cramps = Icons.bolt_rounded;
  static const IconData headache = Icons.psychology_rounded;
  static const IconData bloating = Icons.bubble_chart_rounded;
  static const IconData sleep = Icons.bedtime_rounded;
  static const IconData energy = Icons.bolt_rounded;
  static const IconData water = Icons.local_drink_rounded;
  static const IconData nutrition = Icons.restaurant_rounded;
  static const IconData weight = Icons.monitor_weight_rounded;
  static const IconData exercise = Icons.fitness_center_rounded;
  static const IconData discharge = Icons.opacity_rounded;
  static const IconData medicine = Icons.medication_rounded;

  // ── Mood ────────────────────────────────────────────────────────────────
  //
  // Faces, because mood is the one place a face is the honest icon. Material's
  // sentiment set carries the expression in the glyph, so the meaning survives
  // without colour — which the emoji version did not.
  static const IconData moodHappy = Icons.sentiment_very_satisfied_rounded;
  static const IconData moodCalm = Icons.sentiment_satisfied_rounded;
  static const IconData moodNeutral = Icons.sentiment_neutral_rounded;
  static const IconData moodFocused = Icons.center_focus_strong_rounded;
  static const IconData moodIrritable = Icons.sentiment_dissatisfied_rounded;
  static const IconData moodSad = Icons.sentiment_very_dissatisfied_rounded;
  // No "worried"/"stressed" face exists in this Flutter version's icon set, so
  // anxious takes the cyclone — a churn rather than a frown, which also keeps
  // it distinct from [moodSad] at a glance.
  static const IconData moodAnxious = Icons.cyclone_rounded;
  static const IconData moodEnergetic = Icons.mood_rounded;
  static const IconData moodSleepy = Icons.bedtime_rounded;
  static const IconData moodExcited = Icons.celebration_rounded;

  // ── Birth control ───────────────────────────────────────────────────────
  static const IconData pill = Icons.medication_rounded;
  static const IconData progestinPill = Icons.medication_liquid_rounded;
  static const IconData patch = Icons.healing_rounded;
  static const IconData ring = Icons.radio_button_unchecked_rounded;
  static const IconData iud = Icons.vaccines_rounded;
  static const IconData copperIud = Icons.hexagon_rounded;
  static const IconData implant = Icons.linear_scale_rounded;
  static const IconData injection = Icons.vaccines_rounded;
  static const IconData condom = Icons.shield_rounded;
  static const IconData naturalFamily = Icons.thermostat_rounded;
  static const IconData methodOther = Icons.extension_rounded;
  static const IconData methodNone = Icons.remove_circle_outline_rounded;

  // ── Education and content ───────────────────────────────────────────────
  static const IconData basics = Icons.spa_rounded;
  static const IconData symptoms = Icons.monitor_heart_rounded;
  static const IconData conditions = Icons.medical_information_rounded;
  static const IconData wellbeing = Icons.self_improvement_rounded;
  static const IconData article = Icons.menu_book_rounded;
  static const IconData science = Icons.science_rounded;
  static const IconData microscope = Icons.biotech_rounded;
  static const IconData library = Icons.local_library_rounded;
  static const IconData document = Icons.description_rounded;
  static const IconData clinician = Icons.medical_services_rounded;

  // ── Pregnancy ───────────────────────────────────────────────────────────
  static const IconData pregnancy = Icons.pregnant_woman_rounded;
  static const IconData kicks = Icons.child_care_rounded;
  static const IconData appointment = Icons.event_available_rounded;
  static const IconData weekByWeek = Icons.auto_stories_rounded;

  // ── Pet and rewards ─────────────────────────────────────────────────────
  static const IconData petBunny = Icons.cruelty_free_rounded;
  static const IconData petCat = Icons.pets_rounded;
  static const IconData petBear = Icons.emoji_nature_rounded;
  static const IconData petFox = Icons.pets_rounded;
  static const IconData streak = Icons.local_fire_department_rounded;
  static const IconData trophy = Icons.emoji_events_rounded;
  static const IconData locked = Icons.lock_rounded;
  static const IconData star = Icons.star_rounded;
  static const IconData sparkle = Icons.auto_awesome_rounded;
  static const IconData feed = Icons.restaurant_rounded;
  static const IconData cuddle = Icons.favorite_rounded;

  // ── Goals ───────────────────────────────────────────────────────────────
  static const IconData goalTrack = Icons.track_changes_rounded;
  static const IconData goalConceive = Icons.eco_rounded;
  static const IconData goalPregnancy = Icons.pregnant_woman_rounded;
  static const IconData goalPerimenopause = Icons.nights_stay_rounded;
  static const IconData goalWellness = Icons.favorite_rounded;

  // ── App furniture ───────────────────────────────────────────────────────
  static const IconData home = Icons.favorite_rounded;
  static const IconData insights = Icons.insights_rounded;
  static const IconData settings = Icons.settings_rounded;
  static const IconData reminders = Icons.notifications_active_rounded;
  static const IconData partner = Icons.favorite_border_rounded;
  static const IconData partnerPair = Icons.people_alt_rounded;
  static const IconData privacy = Icons.lock_rounded;
  static const IconData shield = Icons.verified_user_rounded;
  static const IconData help = Icons.help_outline_rounded;
  static const IconData blocked = Icons.block_rounded;
  static const IconData success = Icons.check_circle_rounded;
  static const IconData chart = Icons.bar_chart_rounded;
  static const IconData compass = Icons.explore_rounded;
  static const IconData ai = Icons.auto_awesome_rounded;
  static const IconData chat = Icons.forum_rounded;
}
