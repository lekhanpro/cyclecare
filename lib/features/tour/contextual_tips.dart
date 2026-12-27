import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';

/// One sentence for the first visit to a screen, in place of a forced tour.
const Map<String, String> contextualTips = {
  '/home': 'Dates ahead are estimates. They get closer as you log.',
  '/calendar': 'Tap any day to see it or add to it.',
  '/log': 'Everything here is optional.',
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

/// Puts the tip for [path] in a strip of its own under the page.
///
/// It takes its few lines from the page instead of lying over it, so it can never
/// cover a button. It shows on one visit only: it is remembered as seen the moment
/// it shows, and leaving the screen or opening a sheet ends it.
class ContextualTipLayer extends ConsumerStatefulWidget {
  const ContextualTipLayer({
    super.key,
    required this.path,
    required this.child,
    this.enabled = true,
  });

  final String path;
  final Widget child;
  final bool enabled;

  @override
  ConsumerState<ContextualTipLayer> createState() => _ContextualTipLayerState();
}

class _ContextualTipLayerState extends ConsumerState<ContextualTipLayer> {
  /// The path whose tip is in sight.
  String? _shown;

  @override
  void initState() {
    super.initState();
    GlassSheetRoute.openSheets.addListener(_sheet);
  }

  @override
  void didUpdateWidget(ContextualTipLayer old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _shown = null;
  }

  @override
  void dispose() {
    GlassSheetRoute.openSheets.removeListener(_sheet);
    super.dispose();
  }

  void _sheet() {
    if (GlassSheetRoute.openSheets.value == 0 || _shown == null) return;
    // A sheet can open in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _close());
  }

  void _close() {
    if (mounted) setState(() => _shown = null);
  }

  void _offer() {
    final path = widget.path;
    if (ref.watch(contextualTipsProvider).valueOrNull?.tipFor(path) == null) {
      return;
    }
    _shown = path;
    final tips = ref.read(contextualTipsProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => tips.dismiss(path).catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final free =
        widget.enabled &&
        GlassSheetRoute.openSheets.value == 0 &&
        MediaQuery.viewInsetsOf(context).bottom == 0;
    if (free) _offer();
    final tip = free && _shown == widget.path
        ? contextualTips[widget.path]
        : null;
    final media = MediaQuery.of(context);
    return Column(
      children: [
        Expanded(
          child: MediaQuery(
            // The strip stands on the edge of the screen now.
            data: tip == null
                ? media
                : media
                      .removePadding(removeBottom: true)
                      .removeViewPadding(removeBottom: true),
            child: widget.child,
          ),
        ),
        if (tip != null)
          Dismissible(
            key: ValueKey('tip-${widget.path}'),
            direction: DismissDirection.down,
            onDismissed: (_) => _close(),
            child: _TipStrip(tip: tip, onClose: _close),
          ),
      ],
    );
  }
}

class _TipStrip extends StatelessWidget {
  const _TipStrip({required this.tip, required this.onClose});

  final String tip;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    // Its own node: above the navigator the close button would otherwise merge
    // into the screen-wide one and be read as the whole page.
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.xl),
            ExcludeSemantics(
              child: Icon(AppIcons.bulb, size: 17, color: context.accent.text),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  tip,
                  style: AppTextStyles.body(
                    fontSize: 13,
                    height: 1.3,
                  ).copyWith(color: context.inkColor),
                ),
              ),
            ),
            // Not an IconButton: this layer sits above the navigator, where a
            // tooltip has no overlay to open in.
            Pressable(
              onTap: onClose,
              semanticLabel: 'Close tip',
              excludeChildSemantics: true,
              child: const SizedBox.square(
                dimension: AppLayout.minTouchTarget,
                child: Icon(AppIcons.close, size: 16),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
      ),
    ),
  );
}
