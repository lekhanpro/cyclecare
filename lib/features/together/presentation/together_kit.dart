import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/evening_idea.dart';
import '../domain/together_card.dart';
import 'together_paths.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The pieces every part of Together is made of.
//
//   PlayScaffold   a page for playing: a quiet bar with "Finish" always in
//                  sight, a thin line for how far along, one big thing, and the
//                  buttons under it.
//   BigCard        a card that fills the page: a word on what it asks for, large
//                  words, and cut paper along the bottom.
//   CardStack      cards that can be pushed aside, with the next one under them.
// ─────────────────────────────────────────────────────────────────────────────

extension CardDeckLook on CardDeck {
  AppTone get tone => switch (this) {
    CardDeck.easy => AppTone.honey,
    CardDeck.remember => AppTone.peach,
    CardDeck.whatIf => AppTone.blue,
    CardDeck.closer => AppTone.magenta,
    CardDeck.thanks => AppTone.teal,
  };

  ArtScene get scene => switch (this) {
    CardDeck.easy => ArtScene.teaCup,
    CardDeck.remember => ArtScene.keepsakes,
    CardDeck.whatIf => ArtScene.moonHills,
    CardDeck.closer => ArtScene.twoChairs,
    CardDeck.thanks => ArtScene.flower,
  };
}

extension EveningKindLook on EveningKind {
  AppTone get tone => switch (this) {
    EveningKind.talk => AppTone.peach,
    EveningKind.act => AppTone.blue,
    EveningKind.guess => AppTone.honey,
    EveningKind.hands => AppTone.teal,
  };

  List<ArtScene> get _scenes => switch (this) {
    EveningKind.talk => const [
      ArtScene.twoChairs,
      ArtScene.teaCup,
      ArtScene.moonHills,
    ],
    EveningKind.act => const [
      ArtScene.lightsOut,
      ArtScene.path,
      ArtScene.notebook,
      ArtScene.leaves,
    ],
    EveningKind.guess => const [ArtScene.hiddenCard, ArtScene.sunWindow],
    EveningKind.hands => const [ArtScene.twoCircles],
  };
}

extension EveningCardLook on EveningCard {
  /// The thing itself where there is a picture of it, or one of its kind.
  ArtScene get scene =>
      const {
        'do/two-drinks': ArtScene.twoMugs,
        'do/one-blanket': ArtScene.blanket,
        'do/one-page': ArtScene.book,
        'do/lamps': ArtScene.moonHills,
        'do/breakfast': ArtScene.bowl,
        'do/three-things': ArtScene.bowl,
        'do/table': ArtScene.bowl,
        'do/window': ArtScene.sunWindow,
        'do/one-photo': ArtScene.keepsakes,
        'do/write-to-us': ArtScene.keepsakes,
        'do/one-bite': ArtScene.teaCup,
        'do/ceiling': ArtScene.moonHills,
        'do/tower': ArtScene.lightsOut,
        'do/opposite-ways': ArtScene.path,
        'hands/shoulders': ArtScene.warmTowels,
        'talk/low-battery': ArtScene.blanket,
      }[id] ??
      _oneOf(kind._scenes, id);
}

extension DeckCardLook on DeckCard {
  ArtScene sceneIn(CardDeck deck) => _oneOf(switch (deck) {
    CardDeck.easy => const [
      ArtScene.teaCup,
      ArtScene.sunWindow,
      ArtScene.bowl,
      ArtScene.umbrella,
    ],
    CardDeck.remember => const [
      ArtScene.keepsakes,
      ArtScene.path,
      ArtScene.leaves,
      ArtScene.sunWindow,
    ],
    CardDeck.whatIf => const [
      ArtScene.moonHills,
      ArtScene.lightsOut,
      ArtScene.path,
      ArtScene.umbrella,
    ],
    CardDeck.closer => const [
      ArtScene.twoChairs,
      ArtScene.twoMugs,
      ArtScene.blanket,
      ArtScene.moonHills,
    ],
    CardDeck.thanks => const [
      ArtScene.flower,
      ArtScene.leaves,
      ArtScene.twoMugs,
      ArtScene.notebook,
    ],
  }, id);
}

/// Always the same one for the same card.
ArtScene _oneOf(List<ArtScene> scenes, String id) =>
    scenes[id.codeUnits.fold(0, (sum, unit) => sum + unit) % scenes.length];

extension EveningFeelLook on EveningFeel {
  String get symbol => switch (this) {
    EveningFeel.easy => 'armchair',
    EveningFeel.talk => 'two_voices',
    EveningFeel.laugh => 'party_popper',
    EveningFeel.quiet => 'candle',
    EveningFeel.fresh => 'compass',
    EveningFeel.cosy => 'blanket',
  };
}

extension EveningIdeaLook on EveningIdea {
  AppTone get tone => switch (energy) {
    IdeaEnergy.sofa => AppTone.peach,
    IdeaEnergy.easy => AppTone.teal,
    IdeaEnergy.lively => AppTone.blue,
  };
}

/// How much larger than usual the words are.
double textGrowth(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) / 16;

/// Ends an activity: back to where it was opened from, or to Together when it
/// was opened by an address.
void leaveTogether(BuildContext context) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop();
  } else {
    context.go(TogetherPaths.home);
  }
}

class PlayScaffold extends StatelessWidget {
  const PlayScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.done,
    this.doneLabel,
    this.onFinish,
    this.finishLabel = 'Finish',
  });

  final String title;

  /// Fills what the bar and the buttons leave.
  final Widget child;

  /// Under [child], one below the other.
  final List<Widget> actions;

  /// 0 to 1, drawn as a thin line. Null draws none.
  final double? done;

  /// The line in words, for a screen reader.
  final String? doneLabel;

  /// Defaults to leaving at once. Nothing is ever asked first.
  final VoidCallback? onFinish;
  final String finishLabel;

  @override
  Widget build(BuildContext context) {
    final gutter = AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width);
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      appBar: GlassAppBar(
        title: Text(title),
        actions: [
          // The bar does not grow, so neither does the word past what fits it.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: GlassButton(
              key: const ValueKey('together-finish'),
              label: finishLabel,
              kind: GlassButtonKind.quiet,
              compact: true,
              onPressed: onFinish ?? () => leaveTogether(context),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (done != null)
                    _ThinLine(value: done!, label: doneLabel ?? ''),
                  const SizedBox(height: AppSpacing.md),
                  // What scrolls here never goes under the bar, so the bar is
                  // not told and stays clear.
                  Expanded(
                    child: NotificationListener<Notification>(
                      onNotification: (n) =>
                          n is ScrollNotification ||
                          n is ScrollMetricsNotification,
                      child: child,
                    ),
                  ),
                  for (final (i, action) in actions.indexed) ...[
                    SizedBox(height: i == 0 ? AppSpacing.lg : AppSpacing.sm),
                    action,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How far along, without a number and without a clock.
class _ThinLine extends StatelessWidget {
  const _ThinLine({required this.value, required this.label});
  final double value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: SpringBuilder(
      value: value.clamp(0, 1),
      spring: AppSprings.value,
      builder: (context, value, _) => CustomPaint(
        size: const Size(double.infinity, 4),
        painter: _LinePainter(
          value: value,
          track: context.accent.fill.withValues(alpha: .16),
          fill: context.accent.fill,
        ),
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.value,
    required this.track,
    required this.fill,
  });
  final double value;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    canvas.drawLine(
      Offset(2, y),
      Offset(size.width - 2, y),
      paint..color = track,
    );
    if (value <= 0) return;
    canvas.drawLine(
      Offset(2, y),
      Offset(2 + (size.width - 4) * value, y),
      paint..color = fill,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.value != value || old.fill != fill || old.track != track;
}

/// Two buttons that weigh the same, side by side.
class EvenButtons extends StatelessWidget {
  const EvenButtons({super.key, required this.left, required this.right});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: left),
      const SizedBox(width: AppSpacing.md),
      Expanded(child: right),
    ],
  );
}

class BigCard extends StatelessWidget {
  const BigCard({
    super.key,
    required this.text,
    required this.tone,
    this.eyebrow,
    this.line,
    this.scene,
    this.symbol,
    this.below,
    this.turned = false,
  });

  /// What it says, in the largest words that suit its length.
  final String text;
  final AppTone tone;
  final String? eyebrow;
  final String? line;

  /// Cut paper along the bottom edge, where there is room for it.
  final ArtScene? scene;

  /// A picture of the thing itself in place of [scene].
  final String? symbol;

  /// A button that belongs to this card.
  final Widget? below;

  /// Upside down, for somebody sitting opposite.
  final bool turned;

  static double sizeFor(String text) => switch (text.length) {
    < 50 => 34,
    < 90 => 30,
    < 130 => 27,
    _ => 23,
  };

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final radius = BorderRadius.circular(AppRadii.sheet);
    final style = AppTextStyles.body(
      fontSize: sizeFor(text),
      height: 1.22,
      letterSpacing: -0.6,
      fontWeight: FontWeight.w700,
    ).copyWith(color: context.inkColor);
    return AnimatedRotation(
      turns: turned ? .5 : 0,
      duration: Motion.of(context)(const Duration(milliseconds: 420)),
      curve: AppCurves.drawer,
      child: LiquidBox(
        decoration: tonedGlass(context, tone, radius),
        child: ClipRRect(
          borderRadius: radius,
          child: LayoutBuilder(
            builder: (context, box) {
              // Larger words get more of the card and the picture less, until
              // it stands aside altogether.
              final growth = textGrowth(context);
              final room = box.maxHeight;
              final artHeight = room < 300 || growth > 1.4 && room < 560
                  ? 0.0
                  : math.min(room * (growth > 1.4 ? .28 : .42), 300.0);
              return Stack(
                children: [
                  if (scene != null && artHeight > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: artHeight,
                      child: PaperArt(scene!, tone: tone),
                    ),
                  if (symbol != null && artHeight > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: AppSpacing.xxl,
                      child: Center(
                        child: AppSymbol(
                          symbol!,
                          size: math.min(artHeight, box.maxWidth * .66),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    bottom: scene != null || symbol != null ? artHeight : 0,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xxl,
                        AppSpacing.xxl,
                        AppSpacing.xxl,
                        AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (eyebrow != null) ...[
                            Text(
                              eyebrow!,
                              style: AppTextStyles.headline.copyWith(
                                color: roles.ink,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          if (symbol != null && artHeight == 0) ...[
                            AppSymbol(symbol!, size: 72),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          // Twice the size of body text already, so it grows
                          // less than the rest.
                          MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.3,
                            child: WholeWords(text, style: style),
                          ),
                          if (line != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              line!,
                              style: AppTextStyles.bodyText.copyWith(
                                color: context.inkColor.withValues(alpha: .78),
                              ),
                            ),
                          ],
                          if (below != null) ...[
                            const SizedBox(height: AppSpacing.xl),
                            below!,
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A card on top of the next one. Push it to either side, or call
/// [CardStackState.pass].
class CardStack extends StatefulWidget {
  const CardStack({
    super.key,
    required this.top,
    required this.onPassed,
    this.under,
    this.leftHint,
    this.rightHint,
  });

  final Widget top;
  final Widget? under;

  /// The card left the page: -1 to the left, 1 to the right.
  final ValueChanged<int> onPassed;

  /// A word that comes up on the card while it is held to that side.
  final Widget? leftHint;
  final Widget? rightHint;

  @override
  State<CardStack> createState() => CardStackState();
}

class CardStackState extends State<CardStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  double _width = 360;
  bool _leaving = false;

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  /// Sends the card on top away, as a push would.
  void pass(int side, {double speed = 0}) {
    if (_leaving) return;
    if (Motion.of(context).reduced) {
      widget.onPassed(side);
      return;
    }
    _leaving = true;
    _x
        .animateWith(
          SpringSimulation(
            AppSprings.sheetOut,
            _x.value,
            side * _width * 1.35,
            speed,
            tolerance: const Tolerance(distance: 1, velocity: 20),
            snapToEnd: true,
          ),
        )
        .whenComplete(() {
          if (!mounted) return;
          _leaving = false;
          _x.value = 0;
          widget.onPassed(side);
        });
  }

  void _release(DragEndDetails details) {
    if (_leaving) return;
    final speed = details.velocity.pixelsPerSecond.dx;
    final far = _x.value.abs() > _width * .28;
    final flung = speed.abs() > 700 && speed.sign == _x.value.sign;
    if (far || flung) {
      pass(_x.value < 0 ? -1 : 1, speed: speed);
      return;
    }
    if (Motion.of(context).reduced) {
      _x.value = 0;
      return;
    }
    _x.animateWith(
      SpringSimulation(AppSprings.snap, _x.value, 0, speed, snapToEnd: true),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _width = box.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragUpdate: (details) {
          if (!_leaving) _x.value += details.primaryDelta ?? 0;
        },
        onHorizontalDragEnd: _release,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            if (widget.under != null)
              ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _x,
                  child: RepaintBoundary(child: widget.under),
                  builder: (context, child) {
                    final gone = (_x.value.abs() / _width).clamp(0.0, 1.0);
                    // Out of sight at rest, so nobody reads ahead.
                    return Visibility(
                      visible: gone > 0,
                      maintainState: true,
                      maintainAnimation: true,
                      maintainSize: true,
                      child: Transform.scale(
                        scale: .94 + .06 * gone,
                        child: child,
                      ),
                    );
                  },
                ),
              ),
            AnimatedBuilder(
              animation: _x,
              child: RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.top,
                    if (widget.leftHint != null)
                      _hint(widget.leftHint!, -1, Alignment.topRight),
                    if (widget.rightHint != null)
                      _hint(widget.rightHint!, 1, Alignment.topLeft),
                  ],
                ),
              ),
              builder: (context, child) => Transform.translate(
                offset: Offset(_x.value, _x.value.abs() * .04),
                child: Transform.rotate(
                  angle: _x.value / _width * .12,
                  child: child,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _hint(Widget child, int side, Alignment at) => IgnorePointer(
    child: ExcludeSemantics(
      child: Align(
        alignment: at,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: AnimatedBuilder(
            animation: _x,
            child: child,
            builder: (context, child) => Opacity(
              opacity: (_x.value * side / (_width * .28)).clamp(0.0, 1.0),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The cover between two private answers.
class PassCover extends StatelessWidget {
  const PassCover({super.key, required this.line, required this.onReady});

  final String line;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: BigCard(
            text: 'Pass the phone',
            line: line,
            tone: AppTone.honey,
            scene: ArtScene.hiddenCard,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      GlassButton(
        key: const ValueKey('together-have-phone'),
        label: 'I have the phone',
        expand: true,
        onPressed: () {
          Haptics.selection();
          onReady();
        },
      ),
    ],
  );
}

/// One line of words, up to [limit] letters, with how much room is left once
/// that matters.
class LineField extends StatelessWidget {
  const LineField({
    super.key,
    required this.controller,
    required this.label,
    required this.limit,
    this.autofocus = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final int limit;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    minLines: 1,
    maxLines: 4,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.done,
    keyboardType: TextInputType.text,
    inputFormatters: [LengthLimitingTextInputFormatter(limit)],
    onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    decoration: InputDecoration(labelText: label),
  );
}

/// Small print that belongs to a page.
class SmallPrint extends StatelessWidget {
  const SmallPrint(this.text, {super.key, this.align});
  final String text;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: AppTextStyles.body(
      fontSize: 14,
      height: 1.45,
    ).copyWith(color: context.mutedColor),
  );
}

/// A picture, a name and a line, with whatever goes at the end.
class ThingRow extends StatelessWidget {
  const ThingRow({
    super.key,
    required this.title,
    required this.symbol,
    this.line,
    this.onTap,
    this.onRemove,
    this.removeLabel,
  });

  final String title;
  final String symbol;
  final String? line;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String? removeLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ListRow(
          symbol: AppSymbol.has(symbol) ? symbol : 'party_popper',
          title: title,
          subtitle: line,
          showDivider: false,
          onTap: onTap,
        ),
      ),
      // Beside the row and not in it, where a screen reader would lose it.
      if (onRemove != null)
        RemoveButton(label: removeLabel ?? 'Remove $title', onTap: onRemove!),
    ],
  );
}

/// Lets go of one thing, at once. A node of its own for a screen reader, or the
/// words beside it would be read as part of the button.
class RemoveButton extends StatelessWidget {
  const RemoveButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: GlassIconButton(
      icon: AppIcons.close,
      size: 36,
      iconSize: 17,
      semanticLabel: label,
      onTap: onTap,
    ),
  );
}

/// Runs a change to what is kept. Says so when the phone could not save it.
Future<bool> saveTogether(
  BuildContext context,
  Future<void> Function() change,
) async {
  try {
    await change();
    return true;
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'That could not be saved on this phone.',
        kind: ToastKind.error,
      );
    }
    return false;
  }
}
