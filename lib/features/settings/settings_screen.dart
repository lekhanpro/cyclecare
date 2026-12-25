import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'data_settings_screen.dart';
import 'presentation/about_settings_page.dart';
import 'presentation/appearance_settings_page.dart';
import 'presentation/companion_settings_page.dart';
import 'presentation/predictions_settings_page.dart';
import 'presentation/profile_settings_page.dart';
import 'presentation/tools_settings_page.dart';
import 'security_settings_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Settings
//
// Ten short pages and one search field. Each setting lives on exactly one
// page, and SettingsSection.entries lists every one of them by the words on
// screen plus the words people may look for instead.
// ─────────────────────────────────────────────────────────────────────────────

/// Something a person may search for. [title] is the text on the page.
typedef SettingsEntry = ({String title, String words});

enum SettingsSection {
  profile(
    'Profile and goal',
    'Your name, what you track, contraception',
    AppIcons.person,
    [
      (title: 'Your name', words: 'profile call'),
      (title: 'Birth year', words: 'age born'),
      (title: 'Tracking for', words: 'goal mode pregnancy conceive menopause'),
      (title: 'Contraception', words: 'birth control pill iud implant patch'),
      (title: 'Daily water goal', words: 'hydration drink'),
    ],
  ),
  predictions(
    'Predictions',
    'Period and fertile estimates, usual lengths',
    AppIcons.timeline,
    [
      (title: 'Estimate my next period', words: 'predict forecast off'),
      (title: 'Fertile window', words: 'fertility hide'),
      (title: 'Ovulation day', words: 'fertility hide'),
      (title: 'Cycle pattern checks', words: 'irregular notices alerts'),
      (title: 'Usual cycle length', words: 'average days'),
      (title: 'Usual period length', words: 'average bleeding days'),
      (title: 'Luteal phase', words: 'ovulation length'),
      (title: 'Cycles left out', words: 'exclude ignore unusual'),
    ],
  ),
  reminders(
    'Reminders',
    'Dates, contraception, medicine, quiet hours',
    AppIcons.reminders,
    [
      (title: 'Period and cycle reminders', words: 'notifications alerts late'),
      (title: 'Pill and medicine reminders', words: 'dose contraception'),
      (title: 'On the lock screen', words: 'discreet hidden notification text'),
      (title: 'Quiet hours', words: 'night sleep silent'),
    ],
  ),
  appearance(
    'Appearance and units',
    'Theme, colours, motion, °C or °F',
    AppIcons.palette,
    [
      (title: 'Theme', words: 'dark light mode night'),
      (title: 'Colours', words: 'palette'),
      (title: 'Motion', words: 'animation reduce'),
      (title: 'Glass', words: 'clear frosted simple blur battery smooth slow'),
      (title: 'Reduce transparency', words: 'glass blur contrast'),
      (title: 'Haptics', words: 'vibration touch'),
      (title: 'Temperature', words: 'celsius fahrenheit units'),
      (title: 'Weight', words: 'kg lb pounds units'),
      (title: 'Water', words: 'ml oz ounces units'),
      (title: 'Week starts on', words: 'monday sunday saturday calendar'),
    ],
  ),
  companion(
    'Companion',
    'Choose one, or have none',
    AppIcons.paw,
    [(title: 'Your companion', words: 'pet bunny cat bear fox off')],
  ),
  partner(
    'Partner',
    'Share what you choose, stop any time',
    AppIcons.partnerPair,
    [(title: 'Partner sharing', words: 'code invite connect boyfriend wife')],
  ),
  privacy(
    'Privacy and lock',
    'PIN, fingerprint, recent apps, widgets',
    AppIcons.locked,
    [
      (title: 'App lock', words: 'pin password fingerprint face biometric'),
      (title: 'Hide in recent apps', words: 'screenshot privacy mode'),
      (title: 'Discreet widgets', words: 'home screen'),
    ],
  ),
  data(
    'Your data',
    'Back up, restore, export, erase',
    AppIcons.inventory,
    [
      (title: 'Back up', words: 'save copy new phone'),
      (title: 'Restore a backup', words: 'import new phone'),
      (title: 'Export as spreadsheet', words: 'csv'),
      (title: 'Erase everything', words: 'delete remove reset'),
    ],
  ),
  tools(
    'Health tools',
    'Journal, reports, pregnancy, learning',
    AppIcons.heartbeat,
    [
      (title: 'Journal', words: 'notes search diary'),
      (title: 'Cycle review', words: 'year history'),
      (title: 'Health report', words: 'doctor pdf share'),
      (title: 'Conditions and pain diary', words: 'pcos pmos endometriosis'),
      (title: 'Pregnancy', words: 'due date baby kicks'),
      (title: 'Birth control', words: 'pill pack contraception'),
      (title: 'Self-care', words: 'breathing comfort cramps'),
      (title: 'Learn', words: 'articles library'),
      (title: 'Assistant connection', words: 'ai chat'),
      (title: 'My dashboard', words: 'mode focus'),
    ],
  ),
  about(
    'About and help',
    'Version, privacy policy, support',
    AppIcons.info,
    [
      (title: 'Version', words: 'update build'),
      (title: 'Privacy policy', words: 'legal'),
      (title: 'Terms', words: 'legal conditions'),
      (title: 'Get support', words: 'help contact email problem'),
      (title: 'Medical disclaimer', words: 'device legal'),
      (title: 'Open-source licences', words: 'legal'),
      (title: 'Look around', words: 'tour guide'),
      (title: 'Show tips again', words: 'hints'),
    ],
  );

  const SettingsSection(this.title, this.summary, this.icon, this.entries);

  final String title;
  final String summary;
  final IconData icon;
  final List<SettingsEntry> entries;

  Future<void> open(BuildContext context) {
    final page = switch (this) {
      reminders => AppRoutes.reminders,
      partner => AppRoutes.partner,
      profile => const ProfileSettingsPage(),
      predictions => const PredictionsSettingsPage(),
      appearance => const AppearanceSettingsPage(),
      companion => const CompanionSettingsPage(),
      privacy => const SecuritySettingsScreen(),
      data => const DataSettingsScreen(),
      tools => const ToolsSettingsPage(),
      about => const AboutSettingsPage(),
    };
    return page is Widget
        ? Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => page))
        : context.push(page as String);
  }
}

/// Settings matching every word of [query], in page order.
List<(SettingsSection, SettingsEntry)> searchSettings(String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty) return const [];
  return [
    for (final section in SettingsSection.values)
      for (final entry in section.entries)
        if ('${entry.title} ${entry.words} ${section.title}'.toLowerCase()
            case final text when words.every(text.contains))
          (section, entry),
  ];
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searching = _search.text.trim().isNotEmpty;
    final results = searchSettings(_search.text);
    final preferences = ref
        .watch(cycleTrackerControllerProvider)
        .valueOrNull
        ?.preferences;
    final name = preferences?.profileName.trim() ?? '';

    return GlassPageScaffold(
      title: 'Settings',
      children: [
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Search settings',
            prefixIcon: const Icon(AppIcons.search),
            suffixIcon: searching
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(AppIcons.close),
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (!searching)
          GlassGroup(
            children: [
              for (final section in SettingsSection.values)
                ListRow(
                  icon: section.icon,
                  title: section == SettingsSection.profile && name.isNotEmpty
                      ? name
                      : section.title,
                  subtitle: section == SettingsSection.profile &&
                          preferences != null
                      ? preferences.goal.label
                      : section.summary,
                  semanticLabel: '${section.title}, ${section.summary}',
                  showDivider: false,
                  onTap: () => section.open(context),
                ),
            ],
          )
        else if (results.isEmpty)
          const EmptyState(
            icon: AppIcons.search,
            title: 'Nothing found',
            message: 'Try another word, such as “lock” or “backup”.',
          )
        else
          GlassGroup(
            children: [
              for (final (section, entry) in results)
                ListRow(
                  icon: section.icon,
                  title: entry.title,
                  subtitle: section.title,
                  showDivider: false,
                  onTap: () => section.open(context),
                ),
            ],
          ),
      ],
    );
  }
}
