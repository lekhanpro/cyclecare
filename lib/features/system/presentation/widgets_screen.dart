import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pet/pet_provider.dart';
import '../../widgets/application/home_widget_preferences.dart';
import '../../widgets/application/home_widget_source.dart';
import '../../widgets/domain/home_widget_snapshot.dart';
import '../application/look_controller.dart';
import '../data/system_bridge.dart';
import 'home_stage.dart';
import 'widget_previews.dart';

/// Today as the widgets would show it, with the choices in force.
final _todaySnapshotProvider = Provider.autoDispose<HomeWidgetSnapshot?>(
  (ref) => homeWidgetSnapshot(
    ref.watch,
    today: ref.watch(todayProvider),
    days: 1,
  ),
);

final _canPinProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(systemBridgeProvider).canPin(),
);

final _canOfferTileProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(systemBridgeProvider).canOfferTile(),
);

const String _byHand =
    'Hold an empty spot on your home screen, then choose Widgets and look for '
    'CycleCare.';

/// The home screen widgets, each as it would look today, with a button that asks
/// the launcher to place it.
class WidgetsScreen extends ConsumerWidget {
  const WidgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final private = ref.watch(widgetsPrivateProvider).valueOrNull;
    final chosen = ref.watch(homeWidgetDiscreetProvider).valueOrNull ?? false;
    final canPin = ref.watch(_canPinProvider).valueOrNull ?? false;
    final canOffer = ref.watch(_canOfferTileProvider).valueOrNull ?? false;
    // Hidden means no companion outside its own settings.
    final pet = ref.watch(petProvider).valueOrNull;
    return GlassPageScaffold(
      title: 'Widgets',
      children: [
        if (private != null) ...[
          InlineBanner(
            title: 'Widgets show no details now',
            message: switch (private) {
              WidgetsPrivate.appLock =>
                'The app lock is on, so they show the name and open the app.',
              WidgetsPrivate.discreetIcon =>
                'The app has another name on your home screen, so they show '
                    'only that and open the app.',
              WidgetsPrivate.chosen =>
                'Discreet widgets is on, at the end of this page.',
            },
          ),
          const SectionGap(),
        ],
        for (final kind in HomeWidgetKind.values)
          if (kind != HomeWidgetKind.companion || (pet?.visible ?? false)) ...[
            _WidgetCard(kind: kind, canPin: canPin),
            const SectionGap(large: true),
          ],
        if (!canPin) ...[
          const InlineBanner(
            title: 'Place one from your home screen',
            message: _byHand,
          ),
          const SectionGap(),
        ],
        GlassGroup(
          title: 'More ways in',
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              icon: AppIcons.edit,
              title: 'Log today in quick settings',
              subtitle: canOffer
                  ? 'Pull down from the top of the phone to log. Shows only '
                        'the name while the phone is locked.'
                  : 'Pull down from the top of the phone, edit the tiles and '
                        'drag Log today up.',
              showDivider: false,
              trailing: canOffer
                  ? GlassButton(
                      label: 'Add',
                      kind: GlassButtonKind.tonal,
                      compact: true,
                      semanticHint: 'Adds Log today to quick settings',
                      onPressed: () =>
                          ref.read(systemBridgeProvider).offerTile(),
                    )
                  : null,
            ),
            const ListRow(
              icon: AppIcons.pin,
              title: 'Hold the app icon',
              subtitle: 'For Log today, Period started, Partner and Breathe',
              showDivider: false,
            ),
          ],
        ),
        const SectionGap(large: true),
        GlassGroup(
          title: 'Privacy',
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              icon: AppIcons.eyeOff,
              title: 'Discreet widgets',
              subtitle: private == null || private == WidgetsPrivate.chosen
                  ? 'Show the name and nothing else'
                  : 'Always on for now',
              showDivider: false,
              trailing: AppToggle(
                value: chosen || private != null,
                semanticLabel: 'Discreet widgets',
                onChanged:
                    private == null || private == WidgetsPrivate.chosen
                    ? ref.read(homeWidgetDiscreetProvider.notifier).setDiscreet
                    : null,
              ),
            ),
            ListRow(
              icon: AppIcons.sparkle,
              title: 'App icon and name',
              subtitle: ref.watch(appLookProvider).title,
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(AppRoutes.discreet),
            ),
          ],
        ),
      ],
    );
  }
}

class _WidgetCard extends ConsumerWidget {
  const _WidgetCard({required this.kind, required this.canPin});

  final HomeWidgetKind kind;
  final bool canPin;

  (String, String) get _words => switch (kind) {
    HomeWidgetKind.ring => (
      'Ring',
      'The day of your cycle. Wider, it adds what comes next.',
    ),
    HomeWidgetKind.week => (
      'Week',
      'Seven days with their marks. A dot means you recorded something.',
    ),
    HomeWidgetKind.quickLog => (
      'Quick log',
      'One tap saves a mood or symptom for today. Your favourites from the log '
          'come first.',
    ),
    HomeWidgetKind.countdown => (
      'Countdown',
      'Days until your next period, estimated.',
    ),
    HomeWidgetKind.overview => (
      'Overview',
      'Ring and countdown together. Taller, it adds the week and a button to '
          'log.',
    ),
    HomeWidgetKind.companion => (
      'Companion',
      'Your companion, and a new line each day.',
    ),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, about) = _words;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomeStage(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xxl,
          ),
          child: Center(
            heightFactor: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: HomeWidgetPreview(
                kind: kind,
                look: ref.watch(appLookProvider),
                snapshot: ref.watch(_todaySnapshotProvider),
                today: ref.watch(todayProvider),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ListRow(
          title: title,
          subtitle: about,
          showDivider: false,
          verticalPadding: 0,
          trailing: canPin
              ? GlassButton(
                  key: ValueKey('add-${kind.name}'),
                  label: 'Add',
                  kind: GlassButtonKind.tonal,
                  compact: true,
                  semanticHint: 'Adds the $title widget to your home screen',
                  onPressed: () async {
                    final asked = await ref.read(systemBridgeProvider).pin(kind);
                    if (!asked && context.mounted) {
                      showAppToast(
                        context,
                        message: 'Your launcher did not take it. $_byHand',
                        kind: ToastKind.info,
                      );
                    }
                  },
                )
              : null,
        ),
      ],
    );
  }
}
