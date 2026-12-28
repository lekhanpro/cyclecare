import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/platform/hand_out.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_transitions.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../domain/cycle_quiet.dart';
import '../domain/year_story.dart';
import 'year_art.dart';

/// The last twelve months as a story. Null while the records load.
final yourYearProvider = Provider<YearStory?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  final postpartum = ref.watch(postpartumProvider).valueOrNull;
  return buildYearStory(
    periods: tracker.periods,
    logs: tracker.logs,
    preferences: tracker.preferences,
    today: ref.watch(todayProvider),
    hidePrivate: ref.watch(logPrivacyProvider),
    quiet: cyclesAreQuiet(ref.watch(estimatePolicyProvider)),
    afterLoss: postpartum != null && !postpartum.birth,
  );
});

/// Hands the finished picture to the share sheet. Replaceable in tests.
final yearSharerProvider = Provider<Future<void> Function(Uint8List png)>(
  (_) => (png) async {
    if (kIsWeb) {
      await HandOut.file(png, name: 'my-year.png', mime: 'image/png');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(png, mimeType: 'image/png', name: 'my-year.png'),
        ],
        fileNameOverrides: const ['my-year.png'],
      ),
    );
  },
);

/// The route for `/your-year`: it rises over the page like a story.
Page<void> yourYearPage() => modalPage(child: const YourYearScreen());

/// Short drawn pages, one at a time. A tap on the right goes on, on the left
/// goes back. Nothing moves on by itself.
class YourYearScreen extends ConsumerStatefulWidget {
  const YourYearScreen({super.key});

  @override
  ConsumerState<YourYearScreen> createState() => _YourYearScreenState();
}

class _YourYearScreenState extends ConsumerState<YourYearScreen> {
  int _page = 0;

  void _close() => Navigator.of(context).maybePop();

  void _go(int by, int count) {
    final next = _page + by;
    if (next < 0) return;
    if (next >= count) {
      _close();
      return;
    }
    Haptics.selection();
    setState(() => _page = next);
  }

  @override
  Widget build(BuildContext context) {
    final year = ref.watch(yourYearProvider);
    if (year == null) {
      return const Scaffold(
        body: Center(
          child: SkeletonListRows(semanticLabel: 'Loading your year'),
        ),
      );
    }
    if (!year.hasData) {
      return GlassPageScaffold(
        title: 'Your year',
        children: [
          EmptyStateView(
            icon: AppIcons.story,
            title: 'Your year starts with a log',
            message:
                'Log a day or record a period, and a short story of your '
                'year is drawn from it.',
            actionLabel: 'Close',
            onAction: _close,
          ),
        ],
      );
    }
    final pages = year.pages;
    final index = _page.clamp(0, pages.length - 1);
    final page = pages[index];
    final tone = yearTone(page.kind);
    final roles = tone.of(context);
    final paper = Theme.of(
      context,
    ).scaffoldBackgroundColor.withValues(alpha: 1);
    final top = Color.alphaBlend(roles.wash.first, paper);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _go(1, pages.length),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _go(-1, pages.length),
        const SingleActivator(LogicalKeyboardKey.escape): _close,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          color: top,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: _Bars(
                    count: pages.length,
                    page: index,
                    color: roles.ink,
                  ),
                ),
                _Head(
                  ink: roles.ink,
                  onShare: () => _share(year, page),
                  onClose: _close,
                ),
                Expanded(
                  child: _Page(
                    key: ValueKey(index),
                    year: year,
                    page: page,
                    onTap: (start) => _go(start ? -1 : 1, pages.length),
                  ),
                ),
                if (MediaQuery.accessibleNavigationOf(context))
                  _Steps(
                    first: index == 0,
                    last: index == pages.length - 1,
                    onBack: () => _go(-1, pages.length),
                    onNext: () => _go(1, pages.length),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _share(YearStory year, YearPage page) => showAppSheet<void>(
    context: context,
    title: 'Share a picture',
    child: YearShareSheet(year: year, page: page),
  );
}

class _Head extends StatelessWidget {
  const _Head({
    required this.ink,
    required this.onShare,
    required this.onClose,
  });

  final Color ink;
  final VoidCallback onShare;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xl,
      AppSpacing.xs,
      AppSpacing.md,
      0,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Your year',
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: ink),
          ),
        ),
        Pressable(
          key: const ValueKey('year-share'),
          onTap: onShare,
          semanticLabel: 'Share a picture of this page',
          excludeChildSemantics: true,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: SizedBox.square(
            dimension: AppLayout.minTouchTarget,
            child: Icon(AppIcons.share, size: 22, color: context.inkColor),
          ),
        ),
        Pressable(
          key: const ValueKey('year-close'),
          onTap: onClose,
          semanticLabel: 'Close',
          excludeChildSemantics: true,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: SizedBox.square(
            dimension: AppLayout.minTouchTarget,
            child: Icon(AppIcons.close, size: 22, color: context.inkColor),
          ),
        ),
      ],
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page({
    super.key,
    required this.year,
    required this.page,
    required this.onTap,
  });

  final YearStory year;
  final YearPage page;

  /// True for a tap on the starting side.
  final ValueChanged<bool> onTap;

  static const double _overlap = 30;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = constraints.maxHeight;
      final picture = (height * 0.46).clamp(150.0, 380.0);
      return GestureDetector(
        key: const ValueKey('year-page'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (details) {
          final ltr = Directionality.of(context) == TextDirection.ltr;
          final left = details.localPosition.dx < constraints.maxWidth * 0.32;
          onTap(left == ltr);
        },
        child: SingleChildScrollView(
          child: Stack(
            children: [
              SizedBox(
                height: picture,
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: _overlap * 0.6),
                  child: YearPicture(year: year, page: page),
                ),
              ),
              Container(
                margin: EdgeInsets.only(top: picture - _overlap),
                constraints: BoxConstraints(
                  minHeight: height - picture + _overlap,
                ),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.sheet),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  AppSpacing.xxl + AppSpacing.xs,
                  AppSpacing.xxl,
                  AppSpacing.xxl + MediaQuery.viewPaddingOf(context).bottom,
                ),
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: YearWords(page: page),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The heading and lines of a page, and the moods or symptoms with their
/// counts. Read out as one block when the page changes.
class YearWords extends StatelessWidget {
  const YearWords({super.key, required this.page, this.compact = false});

  final YearPage page;

  /// Smaller, for the shared picture.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final roles = yearTone(page.kind).of(context);
    final body = AppTextStyles.body(
      fontSize: compact ? 15 : 18,
      height: 1.45,
    ).copyWith(color: context.inkColor);
    return Semantics(
      container: true,
      liveRegion: !compact,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              page.title,
              style: AppTextStyles.heading(
                fontSize: compact ? 22 : 28,
                height: 1.18,
                letterSpacing: -0.6,
              ).copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(page.body, style: body),
          for (final item in page.labels)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: roles.solid,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 8),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      '${item.label}, ${item.count} '
                      '${item.count == 1 ? 'day' : 'days'}',
                      style: body,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.count, required this.page, required this.color});

  final int count;
  final int page;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Page ${page + 1} of $count',
    child: Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: i == count - 1 ? 0 : 5),
              child: AnimatedContainer(
                duration: Motion.of(context)(AppDurations.normal),
                curve: AppCurves.out,
                height: 4,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: i <= page ? 0.85 : 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Plain buttons for anyone who cannot use the sides of the screen.
class _Steps extends StatelessWidget {
  const _Steps({
    required this.first,
    required this.last,
    required this.onBack,
    required this.onNext,
  });

  final bool first;
  final bool last;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.cardColor,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: first ? null : onBack,
            child: const Text('Back'),
          ),
          TextButton(onPressed: onNext, child: Text(last ? 'Done' : 'Next')),
        ],
      ),
    ),
  );
}

/// What goes into the shared picture. Everything starts off, leaving a
/// plain sky and "My year"; the person adds what they want.
class YearShareSheet extends ConsumerStatefulWidget {
  const YearShareSheet({super.key, required this.year, required this.page});

  final YearStory year;
  final YearPage page;

  @override
  ConsumerState<YearShareSheet> createState() => _YearShareSheetState();
}

class _YearShareSheetState extends ConsumerState<YearShareSheet> {
  final _picture = GlobalKey();
  // Off to start: even a drawing says something (how many cycles, which
  // months were logged). The person adds what they want.
  bool _drawing = false;
  bool _words = false;
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      await ref.read(yearSharerProvider)(data.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'The picture could not be shared.',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final drawingLabel = page.pictureShowsRecords
        ? 'The pictures of what you logged'
        : 'The drawing';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Only what you turn on goes into the picture. Nothing private is '
          'in it unless you add it.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Semantics(
              label: 'Preview of the picture',
              child: RepaintBoundary(
                key: _picture,
                child: YearShareCard(
                  year: widget.year,
                  page: page,
                  drawing: _drawing,
                  words: _words,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchRow(
          title: drawingLabel,
          description: page.pictureShowsRecords
              ? 'Shows which ones you logged most'
              : 'Drawn from your year, without words',
          value: _drawing,
          onChanged: (v) => setState(() => _drawing = v),
        ),
        SwitchRow(
          title: 'The words and numbers',
          description: 'The heading and lines of this page',
          value: _words,
          onChanged: (v) => setState(() => _words = v),
          showDivider: false,
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassButton(
          key: const ValueKey('year-share-send'),
          label: 'Share picture',
          icon: AppIcons.share,
          expand: true,
          state: _busy ? GlassButtonState.loading : GlassButtonState.idle,
          onPressed: _busy ? null : _send,
        ),
      ],
    );
  }
}

/// The picture that is shared: a card with only what was chosen.
class YearShareCard extends StatelessWidget {
  const YearShareCard({
    super.key,
    required this.year,
    required this.page,
    required this.drawing,
    required this.words,
  });

  final YearStory year;
  final YearPage page;
  final bool drawing;
  final bool words;

  @override
  Widget build(BuildContext context) {
    // Always the same width, so the picture does not depend on text size.
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 320,
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 220,
              child: YearPicture(
                year: year,
                // Without the drawing, a plain sky with nothing from the
                // records in it: the moon and hills, no stars.
                page: drawing
                    ? page
                    : const YearPage(
                        kind: YearPageKind.mood,
                        title: '',
                        body: '',
                      ),
                showRecords: drawing,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: words
                  ? YearWords(page: page, compact: true)
                  : Text(
                      'My year',
                      style: AppTextStyles.heading(
                        fontSize: 22,
                        letterSpacing: -0.4,
                      ).copyWith(color: context.inkColor),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
