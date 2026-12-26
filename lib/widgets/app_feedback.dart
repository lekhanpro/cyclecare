import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import 'glass.dart';
import 'glass_sheet.dart';
import 'motion.dart';

export 'glass_sheet.dart';

/// Opens [child] in the app's standard glass sheet.
///
/// The content scrolls if it has to, stays above the keyboard, and pulls the
/// sheet once it is at its top. Long content has a second stop at half the
/// screen; [startsHalf] opens the sheet there.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required Widget child,
  String? title,
  bool isScrollControlled = true,
  bool showHandle = true,
  bool startsHalf = false,
  Widget? action,
}) => showGlassSheet<T>(
  context: context,
  builder: (context) => SheetScaffold(
    title: title,
    showHandle: showHandle,
    startsHalf: startsHalf,
    maxHeightFactor: isScrollControlled ? 0.88 : 0.56,
    action: action,
    child: child,
  ),
);

enum ToastKind { success, info, warning, error }

void showAppToast(
  BuildContext context, {
  required String message,
  ToastKind kind = ToastKind.success,
  Duration duration = const Duration(seconds: 3),
  SnackBarAction? action,
}) {
  // A floating capsule of chrome glass (real blur, lit rim) carrying primary
  // ink. The kind is carried by the glyph shape (and the screen-reader prefix
  // below), so the icon takes the text colour: a status hue on glass would
  // fail contrast in one appearance or the other.
  final (icon, spoken) = switch (kind) {
    ToastKind.success => (AppIcons.success, null),
    ToastKind.info => (AppIcons.info, null),
    ToastKind.warning => (AppIcons.warning, 'Warning'),
    ToastKind.error => (AppIcons.warning, 'Error'),
  };
  final foreground = context.inkColor;

  switch (kind) {
    case ToastKind.success:
      Haptics.commit();
    case ToastKind.error:
    case ToastKind.warning:
      Haptics.warn();
    case ToastKind.info:
      break;
  }

  _showToast(
    context,
    duration: duration,
    child: Row(
      children: [
        ExcludeSemantics(child: Icon(icon, size: 19, color: foreground)),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Semantics(
            label: spoken == null ? null : '$spoken: $message',
            excludeSemantics: spoken != null,
            child: Text(message, style: _toastText(context)),
          ),
        ),
        if (action != null) action,
      ],
    ),
  );
}

/// How long an undo stays on offer.
const Duration kUndoWindow = Duration(seconds: 6);

/// Says what was just done and offers to undo it for [kUndoWindow].
///
/// Do the thing first, then show this: the alternative, asking first, puts a
/// question in front of everybody to save a few people one tap. Use
/// [confirmAction] only where nothing can be undone.
void showUndoToast(
  BuildContext context, {
  required String message,
  required VoidCallback onUndo,
  Duration duration = kUndoWindow,
}) {
  Haptics.commit();
  // Someone using a screen reader needs longer to reach the button.
  final slow = MediaQuery.maybeAccessibleNavigationOf(context) ?? false;
  final window = slow ? duration * 3 : duration;
  _showToast(
    context,
    duration: window,
    child: Builder(
      builder: (context) => Row(
        children: [
          Expanded(child: Text(message, style: _toastText(context))),
          const SizedBox(width: AppSpacing.md),
          _UndoButton(
            window: window,
            onUndo: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              onUndo();
            },
          ),
        ],
      ),
    ),
  );
}

TextStyle _toastText(BuildContext context) => AppTextStyles.body(
  fontSize: 14,
  height: 1.35,
  fontWeight: FontWeight.w600,
).copyWith(color: context.inkColor);

void _showToast(
  BuildContext context, {
  required Widget child,
  required Duration duration,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(),
        content: SpringBuilder(
          from: 0,
          value: 1,
          spring: AppSprings.release,
          builder: (context, t, child) => Transform.translate(
            offset: Offset(0, 22 * (1 - t)),
            child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
          ),
          child: GlassSurface(
            tone: GlassTone.chrome,
            borderRadius: BorderRadius.circular(22),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm + 2,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 28),
              child: child,
            ),
          ),
        ),
      ),
    );
}

/// "Undo", with a ring that runs down while the offer stands.
class _UndoButton extends StatefulWidget {
  const _UndoButton({required this.window, required this.onUndo});

  final Duration window;
  final VoidCallback onUndo;

  @override
  State<_UndoButton> createState() => _UndoButtonState();
}

class _UndoButtonState extends State<_UndoButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _left = AnimationController(
    vsync: this,
    duration: widget.window,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Under reduced motion the ring stays full; the toast still leaves on time.
    if (!Motion.of(context).reduced && !_left.isAnimating) _left.reverse();
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = GlassTokens.chromeAccentInk(
      context.accent,
      Theme.of(context).brightness,
    );
    return SpringPressable(
      onTap: widget.onUndo,
      semanticLabel: 'Undo',
      excludeChildSemantics: true,
      growth: 4,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(18),
                painter: _CountdownPainter(left: _left, color: ink),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Undo',
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ).copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountdownPainter extends CustomPainter {
  const _CountdownPainter({required this.left, required this.color})
    : super(repaint: left);

  final Animation<double> left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.25);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(rect, paint..color = color.withValues(alpha: 0.22))
      ..drawArc(
        rect,
        -math.pi / 2,
        -math.pi * 2 * left.value,
        false,
        paint..color = color,
      );
  }

  @override
  bool shouldRepaint(_CountdownPainter old) => old.color != color;
}

/// Returns true only after an explicit confirmation.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  String cancelLabel = 'Cancel',
  bool destructive = true,
}) async {
  final brightness = Theme.of(context).brightness;
  final confirmColor = destructive
      ? AccentRoles.dangerText(brightness)
      : context.accent.text;

  final result = await showGlassDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Semantics(header: true, child: Text(title)),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            cancelLabel,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: context.mutedColor,
            ),
          ),
        ),
        TextButton(
          onPressed: () {
            if (destructive) Haptics.warn();
            Navigator.of(context).pop(true);
          },
          child: Text(
            confirmLabel,
            style: TextStyle(fontWeight: FontWeight.w700, color: confirmColor),
          ),
        ),
      ],
    ),
  );

  return result ?? false;
}

/// Shows a dialog over a blurred, dimmed page — the Liquid Glass alert.
///
/// Same contract as [showDialog]. The page behind is blurred as well as dimmed,
/// so the alert reads as a pane floating above it. The painted and solid tiers
/// keep only the scrim; reduced motion drops the scale.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final motion = Motion.of(context);
  final brightness = Theme.of(context).brightness;
  final scrim = GlassTokens.scrim(brightness);
  final route = _SpringDialogRoute<T>(
    reduced: motion.reduced,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: motion(AppDurations.modal),
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
    transitionBuilder: (dialogContext, animation, _, child) {
      return Stack(
        fit: StackFit.expand,
        children: [
          // One blur at a fixed strength, faded in. Animating the strength
          // itself would build a new filter and new textures every frame.
          IgnorePointer(
            child: FadeTransition(
              opacity: animation,
              child:
                  GlassPreferences.tierOf(dialogContext).index <
                      GlassTier.frosted.index
                  ? ColoredBox(color: scrim)
                  : BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: ColoredBox(color: scrim),
                    ),
            ),
          ),
          FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(
                begin: motion.scale(1.08),
                end: 1,
              ).animate(animation),
              child: child,
            ),
          ),
        ],
      );
    },
  );
  return Navigator.of(context, rootNavigator: true).push(route);
}

/// A dialog that arrives and leaves on a spring.
class _SpringDialogRoute<T> extends RawDialogRoute<T> {
  _SpringDialogRoute({
    required this.reduced,
    required super.pageBuilder,
    super.barrierDismissible,
    super.barrierLabel,
    super.barrierColor,
    super.transitionDuration,
    super.transitionBuilder,
  });

  final bool reduced;

  @override
  Simulation? createSimulation({required bool forward}) => reduced
      ? null
      : AppSprings.route(
          forward: forward,
          controller: controller,
          opening: AppSprings.snap,
        );
}
