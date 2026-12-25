import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';

/// One sentence for the first visit to a screen, in place of a forced tour.
const Map<String, String> contextualTips = {
  '/home':
      'Dates ahead are estimates. They get closer each time you add a '
      'period start.',
  '/calendar': 'Tap any day to see it or add to it.',
  '/log': 'Everything here is optional. Leave out what you do not track.',
  '/insights': 'Patterns appear after about two full cycles.',
};

@immutable
class ContextualTipsState {
  const ContextualTipsState({this.on = false, this.seen = const {}});

  /// Only people who went through first run see tips, or asked for them.
  /// Someone updating from an older version is never interrupted.
  final bool on;
  final Set<String> seen;

  String? tipFor(String path) =>
      on && !seen.contains(path) ? contextualTips[path] : null;
}

class ContextualTipsController extends AsyncNotifier<ContextualTipsState> {
  static const storageKey = 'cc.tips.v1';

  @override
  Future<ContextualTipsState> build() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final json =
          jsonDecode(prefs.getString(storageKey) ?? '{}')
              as Map<String, dynamic>;
      return ContextualTipsState(
        on: json['on'] == true,
        seen: {...(json['seen'] as List<dynamic>? ?? const []).cast<String>()},
      );
    } catch (_) {
      return const ContextualTipsState();
    }
  }

  Future<void> _save(ContextualTipsState next) async {
    await future; // A load still running would overwrite this.
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      storageKey,
      jsonEncode({'on': next.on, 'seen': next.seen.toList()}),
    )) {
      throw StateError('Could not save which tips were shown.');
    }
  }

  /// Every tip shows once from now on.
  Future<void> restart() => _save(const ContextualTipsState(on: true));

  Future<void> dismiss(String path) async {
    final current = await future;
    await _save(
      ContextualTipsState(on: current.on, seen: {...current.seen, path}),
    );
  }
}

final contextualTipsProvider =
    AsyncNotifierProvider<ContextualTipsController, ContextualTipsState>(
      ContextualTipsController.new,
    );

/// Lays the tip for [path] over [child], above the tab bar, clear of titles
/// and buttons. Everything outside the small card stays usable.
class ContextualTipLayer extends ConsumerWidget {
  const ContextualTipLayer({
    super.key,
    required this.path,
    required this.child,
    this.enabled = true,
  });

  final String path;
  final Widget child;
  final bool enabled;

  /// Room for the floating tab bar and a gap above it.
  static const double _tabBarSpace = 96;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tip = enabled
        ? ref.watch(contextualTipsProvider).valueOrNull?.tipFor(path)
        : null;
    final motion = Motion.of(context);
    void dismiss() => ref
        .read(contextualTipsProvider.notifier)
        .dismiss(path)
        .catchError((Object _) {});

    return Stack(
      children: [
        Positioned.fill(child: child),
        if (tip != null)
          Positioned(
            key: ValueKey(path),
            bottom: MediaQuery.viewPaddingOf(context).bottom + _tabBarSpace,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            // The tip floats above every route, so it steps aside for a sheet
            // instead of covering part of it.
            child: ValueListenableBuilder<int>(
              valueListenable: GlassSheetRoute.openSheets,
              builder: (context, sheets, tip) => Visibility(
                visible: sheets == 0,
                maintainState: true,
                child: tip!,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: motion.reduced ? 1 : 0, end: 1),
                    duration: motion(AppDurations.modal),
                    curve: AppCurves.out,
                    builder: (context, t, card) => Opacity(
                      opacity: t.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, (1 - t) * 16),
                        child: card,
                      ),
                    ),
                    child: Dismissible(
                      key: ValueKey('tip-$path'),
                      direction: DismissDirection.down,
                      onDismissed: (_) => dismiss(),
                      // Its own node, or the close button would claim the
                      // whole screen for a screen reader.
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        child: _TipCard(tip: tip, onDismiss: dismiss),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.tip, required this.onDismiss});

  final String tip;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    // Its own semantics boundary: above the navigator the close button would
    // otherwise merge into the screen-wide node and be read as the whole page.
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: GlassSurface(
        tone: GlassTone.chrome,
        elevation: GlassElevation.raised,
        // The tab bar right under it already reads the page.
        readsBackdrop: false,
        borderRadius: BorderRadius.circular(AppRadii.card),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                AppIcons.bulb,
                size: AppSpacing.xl,
                color: context.accentColor,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  tip,
                  style: AppTextStyles.body(
                    fontSize: 14,
                    height: 1.4,
                  ).copyWith(color: context.inkColor),
                ),
              ),
            ),
            // Not an IconButton: this layer sits above the navigator, where a
            // tooltip has no overlay to open in.
            Pressable(
              onTap: onDismiss,
              semanticLabel: 'Close tip',
              excludeChildSemantics: true,
              child: const SizedBox.square(
                dimension: AppLayout.minTouchTarget,
                child: Icon(AppIcons.close, size: 18),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
