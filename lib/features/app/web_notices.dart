import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/launch_route_bridge.dart';
import '../../core/platform/platform_parts.dart';
import '../../core/platform/web_releases.dart';
import '../../core/providers/today_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/services/notification_access.dart';
import '../../core/services/notification_actions.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../reminders/application/calendar_controller.dart';
import '../reminders/application/reminders_controller.dart';

final webReleasesProvider = Provider<WebReleases>(
  (_) => WebReleases.instance,
);

/// What the web version has to say by itself, in one card at the top: a
/// reminder that is due, and a new version. On a phone with the real app the
/// system does both, and this is its child.
class WebNotices extends StatelessWidget {
  const WebNotices({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      isWebApp ? _WebNotices(router: router, child: child) : child;
}

class _WebNotices extends ConsumerStatefulWidget {
  const _WebNotices({required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<_WebNotices> createState() => _WebNoticesState();
}

class _WebNoticesState extends ConsumerState<_WebNotices> {
  late final WebReleases _releases = ref.read(webReleasesProvider);
  late final _due = ref.read(inAppNoticesProvider);

  /// Closed for now, after agreeing.
  bool _releaseClosed = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_later);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_later);
    super.dispose();
  }

  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) setState(() {});
  });

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      ListenableBuilder(
        listenable: Listenable.merge([_due.due, _releases.state]),
        builder: (context, _) {
          final card = _card();
          return Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              bottom: false,
              child: AnimatedSwitcher(
                duration: Motion.of(context)(AppDurations.normal),
                child: card == null
                    ? const SizedBox.shrink()
                    : Padding(
                        key: card.key,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          0,
                        ),
                        // It stands above the pages, so no page gives it a
                        // text style.
                        child: Material(
                          type: MaterialType.transparency,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: card,
                          ),
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    ],
  );

  Widget? _card() {
    final top = topPathOf(widget.router);
    if (const {
      '',
      AppRoutes.splash,
      AppRoutes.landing,
      AppRoutes.onboarding,
    }.contains(top)) {
      return null;
    }
    final due = _due.due.value.firstOrNull;
    if (due != null) {
      return _DueCard(key: ValueKey('due-${due.id}-${due.when}'), notice: due);
    }
    // Only on Today, where nobody is in the middle of something.
    final state = _releases.state.value;
    final ready = state.ready;
    if (ready == null ||
        state.refused ||
        _releaseClosed ||
        top != AppRoutes.home) {
      return null;
    }
    return _ReleaseCard(
      key: ValueKey('release-${ready.build}-${state.agreed}'),
      release: ready,
      agreed: state.agreed,
      releases: _releases,
      onClose: () => setState(() => _releaseClosed = true),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.lines,
    required this.icon,
    required this.actions,
  });

  final String title;
  final List<String> lines;
  final IconData icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: GlassSurface(
      tone: GlassTone.chrome,
      borderRadius: BorderRadius.circular(AppRadii.card),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 19, color: context.inkColor),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body(
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: context.inkColor),
                    ),
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xxs),
                        child: Text(
                          line,
                          style: AppTextStyles.body(
                            fontSize: 14,
                            height: 1.35,
                          ).copyWith(color: context.inkColor),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              spacing: AppSpacing.xs,
              alignment: WrapAlignment.end,
              children: actions,
            ),
          ),
        ],
      ),
    ),
  );
}

class _DueCard extends ConsumerWidget {
  const _DueCard({super.key, required this.notice});

  final ScheduleRequest notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = ref.read(inAppNoticesProvider);
    final id = notice.payload?.reminderId;
    // The app is open and unlocked, so the reminder can say what it is.
    final reminder = ref
        .watch(remindersControllerProvider)
        .valueOrNull
        ?.where((r) => r.id == id)
        .firstOrNull;
    final time = TimeOfDay.fromDateTime(notice.when).format(context);
    final done = notice.doneLabel;
    return _Card(
      icon: AppIcons.bellRing,
      title: reminder?.name ?? notice.title,
      lines: [
        if (reminder == null || reminder.hasOwnWords) notice.body,
        'Set for $time',
      ],
      actions: [
        if (done == null)
          GlassButton(
            label: 'Close',
            kind: GlassButtonKind.quiet,
            compact: true,
            onPressed: () => notices.dismiss(notice.id),
          )
        else
          GlassButton(
            label: 'In ${snoozeFor.inMinutes} min',
            kind: GlassButtonKind.quiet,
            compact: true,
            onPressed: () => notices.snooze(notice),
          ),
        if (done != null && id != null)
          GlassButton(
            label: done,
            kind: GlassButtonKind.tonal,
            compact: true,
            onPressed: () async {
              final saved = await _save(context, ref, id);
              if (saved) notices.dismiss(notice.id);
            },
          )
        else if (notice.payload?.launchUri case final uri?)
          GlassButton(
            label: 'Open',
            kind: GlassButtonKind.tonal,
            compact: true,
            onPressed: () {
              notices.dismiss(notice.id);
              LaunchRouteBridge.instance.offerUri(uri);
            },
          ),
      ],
    );
  }

  static Future<bool> _save(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    try {
      await ref
          .read(remindersControllerProvider.notifier)
          .markDone(ReminderDone(id, ref.read(clockProvider)()));
      return true;
    } catch (_) {
      return false;
    }
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({
    super.key,
    required this.release,
    required this.agreed,
    required this.releases,
    required this.onClose,
  });

  final WebRelease release;
  final bool agreed;
  final WebReleases releases;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => agreed
      ? _Card(
          icon: AppIcons.success,
          title: 'Version ${release.version} starts next time',
          lines: const ['When you open CycleCare again.'],
          actions: [
            GlassButton(
              label: 'Fine',
              kind: GlassButtonKind.quiet,
              compact: true,
              onPressed: onClose,
            ),
            GlassButton(
              label: 'Start it now',
              kind: GlassButtonKind.tonal,
              compact: true,
              onPressed: () => unawaited(releases.agree(now: true)),
            ),
          ],
        )
      : _Card(
          icon: AppIcons.sparkle,
          title: 'A new version is ready',
          lines: [for (final line in release.changes.take(4)) line],
          actions: [
            GlassButton(
              label: 'Not now',
              kind: GlassButtonKind.quiet,
              compact: true,
              onPressed: () => unawaited(releases.refuse()),
            ),
            GlassButton(
              label: 'Use it',
              kind: GlassButtonKind.tonal,
              compact: true,
              onPressed: () => unawaited(releases.agree()),
            ),
          ],
        );
}
