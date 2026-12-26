import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../ai/ai_connection.dart';
import '../birth_control/application/birth_control_controller.dart';
import '../birth_control/domain/birth_control_method.dart';
import '../modes/mode_screens.dart' show showModeChange;
import '../partner/application/partner_live_controller.dart';
import '../partner/application/partner_policy.dart';
import '../partner/application/partner_share_settings_controller.dart';
import '../pet/pet_provider.dart';
import '../reminders/application/reminders_controller.dart';
import '../reminders/reminders_screen.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import '../tracking/application/life_stage_provider.dart';
import '../tracking/domain/cycle_models.dart';
import '../tracking/presentation/period_import_screen.dart';
import 'app_version.dart';
import 'application/app_lock_controller.dart';
import 'application/full_backup_service.dart';
import 'data_backup_screen.dart';
import 'data_settings_screen.dart';
import 'presentation/about_settings_page.dart';
import 'presentation/about_you_sheet.dart';
import 'presentation/appearance_settings_page.dart';
import 'presentation/companion_settings_page.dart';
import 'presentation/goal_cards.dart';
import 'presentation/predictions_settings_page.dart';
import 'presentation/setting_spotlight.dart';
import 'security_settings_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// You
//
// Who the app is for, what it is for, and everything that can be set. Top to
// bottom: the name, the goal, the four things people come here to do, then rows
// that say what they are set to.
//
// Each setting lives in exactly one place. SettingsSection.entries lists every
// one of them by the words on screen plus the words people may look for instead,
// and a search ends on the setting itself.
// ─────────────────────────────────────────────────────────────────────────────

/// Something a person may search for. [title] is the text on the page.
typedef SettingsEntry = ({String title, String words});

enum SettingsSection {
  /// Set on the You page itself.
  you('You', AppIcons.person, [
    (
      title: 'Your goal',
      words: 'goal mode tracking for pregnancy conceive menopause',
    ),
    (title: 'Birth year', words: 'age born name profile'),
    (title: 'Daily water goal', words: 'hydration drink'),
  ]),
  predictions('Predictions', AppIcons.timeline, [
    (title: 'Estimate my next period', words: 'predict forecast off'),
    (title: 'Fertile window', words: 'fertility hide'),
    (title: 'Ovulation day', words: 'fertility hide'),
    (title: 'Cycle pattern checks', words: 'irregular notices alerts'),
    (title: 'Usual cycle length', words: 'average days'),
    (title: 'Usual period length', words: 'average bleeding days'),
    (title: 'Luteal phase', words: 'ovulation length'),
    (title: 'Cycles left out', words: 'exclude ignore unusual'),
  ]),
  reminders('Reminders', AppIcons.reminders, [
    (title: 'Period and cycle reminders', words: 'notifications alerts late'),
    (title: 'Pill and medicine reminders', words: 'dose contraception'),
    (title: 'On the lock screen', words: 'discreet hidden notification text'),
    (title: 'Quiet hours', words: 'night sleep silent'),
  ]),
  appearance('Appearance and units', AppIcons.palette, [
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
  ]),
  companion('Companion', AppIcons.paw, [
    (title: 'Your companion', words: 'pet bunny cat bear fox off'),
  ]),
  partner('Partner', AppIcons.partnerPair, [
    (title: 'Partner sharing', words: 'code invite connect boyfriend wife'),
  ]),
  privacy('Privacy and lock', AppIcons.locked, [
    (title: 'App lock', words: 'pin password fingerprint face biometric'),
    (title: 'Hide in recent apps', words: 'screenshot privacy mode'),
    (title: 'Discreet widgets', words: 'home screen'),
    (title: 'Widgets and tile', words: 'home screen quick settings'),
    (title: 'App icon and name', words: 'discreet hide change disguise'),
  ]),
  data('Your data', AppIcons.inventory, [
    (title: 'Back up', words: 'save copy new phone'),
    (title: 'Restore a backup', words: 'import new phone'),
    (title: 'Import past periods', words: 'csv other app move dates'),
    (title: 'Export as spreadsheet', words: 'csv'),
    (title: 'Erase everything', words: 'delete remove reset'),
  ]),
  tools('Tools', AppIcons.heartbeat, [
    (
      title: 'Contraception',
      words: 'birth control pill iud implant patch pack',
    ),
    (title: 'Journal', words: 'notes search diary'),
    (title: 'Cycle review', words: 'year history'),
    (title: 'Report', words: 'doctor health pdf share appointment'),
    (title: 'Conditions and pain diary', words: 'pcos pmos endometriosis'),
    (title: 'Pregnancy', words: 'due date baby kicks'),
    (title: 'Self-care', words: 'breathing comfort cramps'),
    (title: 'Library', words: 'articles learn read'),
    (title: 'Assistant connection', words: 'ai chat'),
  ]),
  about('About and help', AppIcons.info, [
    (title: 'Version', words: 'update build'),
    (title: 'Privacy policy', words: 'legal'),
    (title: 'Terms', words: 'legal conditions'),
    (title: 'Get support', words: 'help contact email problem'),
    (title: 'Medical disclaimer', words: 'device legal'),
    (title: 'Open-source licences', words: 'legal'),
    (title: 'Look around', words: 'tour guide'),
    (title: 'Show tips again', words: 'hints'),
  ]);

  const SettingsSection(this.title, this.icon, this.entries);

  final String title;
  final IconData icon;
  final List<SettingsEntry> entries;

  static const Map<String, String> _toolRoutes = {
    'Contraception': AppRoutes.birthControl,
    'Journal': AppRoutes.journal,
    'Cycle review': AppRoutes.cycleReview,
    'Report': AppRoutes.healthReport,
    'Conditions and pain diary': AppRoutes.health,
    'Pregnancy': AppRoutes.pregnancy,
    'Self-care': AppRoutes.selfCare,
    'Library': AppRoutes.education,
    'Assistant connection': AppRoutes.aiConnection,
  };

  /// Opens the page, on [setting] if one was asked for. Settings on the You page
  /// itself are not here: that page scrolls to them.
  Future<void> open(BuildContext context, {String? setting}) {
    final page = switch (this) {
      you => null,
      tools => _toolRoutes[setting],
      partner => AppRoutes.partner,
      reminders =>
        setting == null ? AppRoutes.reminders : const RemindersScreen(),
      predictions => const PredictionsSettingsPage(),
      appearance => const AppearanceSettingsPage(),
      companion => const CompanionSettingsPage(),
      privacy => const SecuritySettingsScreen(),
      data => const DataSettingsScreen(),
      about => const AboutSettingsPage(),
    };
    return switch (page) {
      final Widget page => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => setting == null
              ? page
              : SettingSpotlight(title: setting, child: page),
        ),
      ),
      final String route => context.push(route),
      _ => Future.value(),
    };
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
  final _spotlight = GlobalKey<SettingSpotlightState>();

  Future<void> _search() async {
    final found = await Navigator.of(context)
        .push<(SettingsSection, SettingsEntry)>(
          MaterialPageRoute(builder: (_) => const _SettingsSearchPage()),
        );
    if (found == null || !mounted) return;
    final (section, entry) = found;
    if (section == SettingsSection.you) {
      await _spotlight.currentState?.show(entry.title);
    } else {
      await section.open(context, setting: entry.title);
    }
  }

  Future<void> _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _resumeEstimates() async {
    final confirmed = await confirmAction(
      context,
      title: 'Start estimates again?',
      message:
          'The first cycles after a pregnancy are often irregular, so '
          'early estimates may be well off.',
      confirmLabel: 'Start again',
      destructive: false,
    );
    if (confirmed) await ref.read(postpartumProvider.notifier).end();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref
        .watch(cycleTrackerControllerProvider)
        .valueOrNull
        ?.preferences;
    if (preferences == null) {
      return const GlassPageScaffold(
        title: 'You',
        children: [SkeletonListRows()],
      );
    }
    final settings = ref.watch(appSettingsSyncProvider);
    final policy = ref.watch(estimatePolicyProvider);
    final method = ref.watch(birthControlProvider).valueOrNull?.method;
    final paused = ref.watch(postpartumProvider).valueOrNull;
    final companion = ref.watch(petProvider).valueOrNull;
    final lock = ref.watch(lockStatusProvider).valueOrNull;
    final assistant = ref.watch(aiConnectionProvider).valueOrNull;
    final units = settings.units;

    ListRow link(
      SettingsSection section, {
      required AppTone tone,
      String? value,
    }) => _row(
      icon: section.icon,
      tone: tone,
      title: section.title,
      value: value,
      onTap: () => section.open(context),
    );
    ListRow tool(String title, IconData icon, AppTone tone, {String? value}) =>
        _row(
          icon: icon,
          tone: tone,
          title: title,
          value: value,
          onTap: () => SettingsSection.tools.open(context, setting: title),
        );

    return SettingSpotlight(
      key: _spotlight,
      child: GlassPageScaffold(
        title: 'You',
        actions: [
          IconButton(
            key: const ValueKey('settings-search'),
            tooltip: 'Search settings',
            onPressed: _search,
            icon: const Icon(AppIcons.search),
          ),
        ],
        children: [
          _Name(
            preferences: preferences,
            onTap: () => showAboutYouSheet(context, preferences),
          ),
          const SectionGap(),
          const SectionHeader(title: 'Your goal'),
          GoalCards(
            selected: preferences.goal,
            onSelected: (goal) {
              if (goal != preferences.goal) showModeChange(context, ref, goal);
            },
          ),
          const SectionGap(large: true),
          const _Pictures(),
          const SectionGap(large: true),
          _Group(
            title: 'Your cycle',
            note: 'Hormonal contraception pauses fertile estimates.',
            children: [
              link(
                SettingsSection.predictions,
                tone: AppTone.rose,
                value: !settings.predictPeriods
                    ? 'Off'
                    : policy.period
                    ? 'On'
                    : 'Paused',
              ),
              if (paused != null)
                _row(
                  icon: AppIcons.pauseCircle,
                  tone: AppTone.honey,
                  title: 'Estimates are paused',
                  value: 'Resume',
                  opens: false,
                  onTap: _resumeEstimates,
                ),
              tool(
                'Contraception',
                AppIcons.pill,
                AppTone.sage,
                value: method == null || method == BirthControlMethod.none
                    ? 'Not set'
                    : method.shortLabel,
              ),
              _row(
                icon: AppIcons.calendar,
                tone: AppTone.violet,
                title: 'Birth year',
                value: preferences.profileBirthYear?.toString() ?? 'Not set',
                opens: false,
                onTap: () => showAboutYouSheet(context, preferences),
              ),
              _row(
                icon: AppIcons.water,
                tone: AppTone.blue,
                title: 'Daily water goal',
                value: settings.hydrationGoalMl == null
                    ? 'Off'
                    : units.volume.show(settings.hydrationGoalMl!),
                opens: false,
                onTap: () => showWaterGoalSheet(context, ref),
              ),
            ],
          ),
          _Group(
            title: 'This app',
            children: [
              link(
                SettingsSection.appearance,
                tone: AppTone.magenta,
                value: [
                  switch (settings.themeMode) {
                    ThemeMode.system => 'As phone',
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                  },
                  units.temperature.symbol,
                ].join(', '),
              ),
              link(
                SettingsSection.companion,
                tone: AppTone.peach,
                value: companion == null
                    ? null
                    : companion.visible
                    ? companion.name
                    : 'Hidden',
              ),
              link(
                SettingsSection.privacy,
                tone: AppTone.neutral,
                value: switch (lock) {
                  null => null,
                  final lock when lock.enabled => lock.badge,
                  _ => 'No lock',
                },
              ),
              tool(
                'Assistant connection',
                AppIcons.chat,
                AppTone.teal,
                value: assistant == null
                    ? null
                    : assistant.isRemote
                    ? 'Connected'
                    : 'Off',
              ),
            ],
          ),
          _Group(
            title: 'Your records',
            note: 'They live on this phone only.',
            children: [
              tool('Journal', AppIcons.journal, AppTone.honey),
              tool('Cycle review', AppIcons.story, AppTone.rose),
              _row(
                icon: AppIcons.upload,
                tone: AppTone.blue,
                title: 'Import past periods',
                onTap: () => _push(const PeriodImportScreen()),
              ),
              link(SettingsSection.data, tone: AppTone.neutral),
            ],
          ),
          _Group(
            title: 'Health and learning',
            children: [
              tool(
                'Conditions and pain diary',
                AppIcons.conditions,
                AppTone.clay,
              ),
              tool('Pregnancy', AppIcons.pregnancy, AppTone.peach),
              tool('Self-care', AppIcons.selfCare, AppTone.sage),
              tool('Library', AppIcons.library, AppTone.blue),
            ],
          ),
          _Group(
            children: [
              link(
                SettingsSection.about,
                tone: AppTone.neutral,
                value: appVersion,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One settings row: a small coloured tile, the name, and what it is set to.
/// [opens] is false for one that is answered in a sheet on this page.
ListRow _row({
  required IconData icon,
  required AppTone tone,
  required String title,
  required VoidCallback onTap,
  String? value,
  bool opens = true,
}) => ListRow(
  icon: icon,
  tone: tone,
  iconTileSize: 30,
  verticalPadding: 10,
  title: title,
  value: value,
  showDivider: false,
  showChevron: opens,
  onTap: onTap,
);

/// Rows under a heading, with at most one line of explanation below them.
class _Group extends StatelessWidget {
  const _Group({required this.children, this.title, this.note});

  final String? title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassGroup(
          title: title,
          padding: EdgeInsets.zero,
          dividerInset: AppSpacing.lg + 30 + AppSpacing.md,
          children: children,
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
            child: Text(
              note!,
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
          ),
      ],
    ),
  );
}

class _Name extends StatelessWidget {
  const _Name({required this.preferences, required this.onTap});

  final CyclePreferences preferences;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = preferences.profileName.trim();
    final accent = context.accent;
    return SpringPressable(
      onTap: onTap,
      growth: -2,
      semanticLabel: name.isEmpty ? 'Add your name' : name,
      semanticHint: 'Name and birth year',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.surface,
            ),
            child: SizedBox.square(
              dimension: 84,
              child: Center(
                child: name.isEmpty
                    ? Icon(AppIcons.person, size: 36, color: accent.onSurface)
                    : Text(
                        name.characters.first.toUpperCase(),
                        textScaler: TextScaler.noScaling,
                        style: AppTextStyles.body(
                          fontSize: 36,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: accent.onSurface),
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            name.isEmpty ? 'Add your name' : name,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 24,
              height: 1.2,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w700,
            ).copyWith(color: context.inkColor),
          ),
        ],
      ),
    );
  }
}

/// The four things people come here to do, each saying where it stands.
class _Pictures extends ConsumerWidget {
  const _Pictures();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final links = ref.watch(partnerLiveProvider).valueOrNull?.sharing;
    final linked = links?.where((l) => l.isActive).firstOrNull;
    final sharing = ref.watch(partnerShareSettingsProvider).valueOrNull;
    final held = ref.watch(partnerHeldProvider);
    final reminders = ref.watch(remindersControllerProvider).valueOrNull;
    final on = reminders?.where((r) => r.enabled).length;
    final backup = ref.watch(backupStatusProvider);
    return ChoiceGrid(
      children: [
        _picture(
          key: 'partner',
          title: 'Partner',
          eyebrow: linked == null
              ? 'Not linked'
              : (sharing?.paused ?? false) || held
              ? 'Paused'
              : linked.name.isEmpty
              ? 'Connected'
              : linked.name,
          icon: AppIcons.partnerPair,
          tone: AppTone.magenta,
          onTap: () => context.push(AppRoutes.partner),
        ),
        _picture(
          key: 'reminders',
          title: 'Reminders',
          eyebrow: switch (on) {
            null => null,
            0 => 'None on',
            final n => '$n on',
          },
          icon: AppIcons.reminders,
          tone: AppTone.honey,
          onTap: () => context.push(AppRoutes.reminders),
        ),
        _picture(
          key: 'report',
          title: 'Report',
          eyebrow: 'For an appointment',
          icon: AppIcons.report,
          tone: AppTone.sage,
          onTap: () => context.push(AppRoutes.healthReport),
        ),
        _picture(
          key: 'backup',
          title: 'Backup',
          eyebrow: switch (backup) {
            AsyncData(value: final status) =>
              status.lastAt == null
                  ? 'None yet'
                  : 'Last ${DateFormat('d MMM').format(status.lastAt!)}',
            _ => null,
          },
          icon: AppIcons.download,
          tone: AppTone.blue,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DataBackupScreen()),
            );
            ref.invalidate(backupStatusProvider);
          },
        ),
      ],
    );
  }

  static Widget _picture({
    required String key,
    required String title,
    required String? eyebrow,
    required IconData icon,
    required AppTone tone,
    required VoidCallback onTap,
  }) => PictureCard(
    key: ValueKey('you-$key'),
    title: title,
    eyebrow: eyebrow,
    icon: icon,
    tone: tone,
    height: 116,
    onTap: onTap,
  );
}

/// Finds a setting and hands it back, so the way back from the setting is the
/// You page and not the search.
class _SettingsSearchPage extends StatefulWidget {
  const _SettingsSearchPage();

  @override
  State<_SettingsSearchPage> createState() => _SettingsSearchPageState();
}

class _SettingsSearchPageState extends State<_SettingsSearchPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.text.trim().isNotEmpty;
    final results = searchSettings(_query.text);
    return GlassPageScaffold(
      title: 'Search settings',
      children: [
        TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Lock, backup, °F',
            prefixIcon: const Icon(AppIcons.search),
            suffixIcon: searching
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => setState(_query.clear),
                    icon: const Icon(AppIcons.close),
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (searching && results.isEmpty)
          const EmptyState(
            icon: AppIcons.search,
            title: 'Nothing found',
            message: 'Try another word, such as “lock” or “backup”.',
          )
        else if (searching)
          GlassGroup(
            padding: EdgeInsets.zero,
            dividerInset: 72,
            children: [
              for (final (section, entry) in results)
                ListRow(
                  icon: section.icon,
                  title: entry.title,
                  subtitle: section.title,
                  showDivider: false,
                  showChevron: true,
                  onTap: () => Navigator.of(context).pop((section, entry)),
                ),
            ],
          ),
      ],
    );
  }
}
