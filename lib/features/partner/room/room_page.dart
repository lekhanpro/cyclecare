import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/system_appearance_sync.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/liquid_backdrop.dart';
import '../../../widgets/widgets.dart';
import 'room_art.dart';
import 'room_life.dart';
import 'room_view.dart' show RoomVeil;
import 'room_light.dart';

/// The light of the room on this page, for whatever stands in it.
class RoomScope extends InheritedWidget {
  const RoomScope({
    super.key,
    required this.light,
    required this.foot,
    required this.appearance,
    required super.child,
  });
  final RoomLight light;

  /// What the phone is set to. The theme in here may be the other one.
  final Brightness appearance;

  /// The colour the wall goes on in below the picture of a room.
  final Color foot;

  static RoomScope scope(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RoomScope>()!;
  static RoomLight of(BuildContext context) => scope(context).light;

  @override
  bool updateShouldNotify(RoomScope old) =>
      old.light != light || old.foot != foot || old.appearance != appearance;
}

/// A page that is a room: its wall behind everything, and the light of the hour on
/// all of it. From dusk on the whole page takes the dark appearance, whatever the
/// phone is set to, because the wall is dark then.
class RoomSurface extends ConsumerStatefulWidget {
  const RoomSurface({
    super.key,
    required this.builder,
    this.light,
    this.room = 'today',
  });

  final Widget Function(BuildContext context, RoomLight light) builder;

  /// Fixed for a place that is always at one time of day. Null follows the hour.
  final RoomLight Function(Brightness appearance)? light;

  /// Whose wall it is, in the manifest.
  final String room;

  @override
  ConsumerState<RoomSurface> createState() => _RoomSurfaceState();
}

class _RoomSurfaceState extends ConsumerState<RoomSurface> {
  @override
  void initState() {
    super.initState();
    RoomArt.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final here = Theme.of(context).brightness;
    final appearance =
        context.dependOnInheritedWidgetOfExactType<RoomScope>()?.appearance ??
        here;
    final light =
        widget.light?.call(appearance) ??
        RoomLight.of(ref.watch(roomHourProvider), appearance);
    final seed = ref.watch(
      appSettingsSyncProvider.select((s) => s.palette.seed),
    );
    final dark = light.dark;
    final palette = RoomPalette.of(light);
    final page = ValueListenableBuilder(
      valueListenable: RoomArt.now,
      builder: (context, art, _) {
        final painted =
            art.rooms[widget.room]?.footOf(light) ??
            art.rooms['today']?.footOf(light) ??
            palette.wall[2];
        final foot = light == RoomLight.dusk
            ? Color.lerp(painted, RoomVeil.colour, RoomVeil.wall)!
            : painted;
        return RoomScope(
          light: light,
          foot: foot,
          appearance: appearance,
          child: LiquidBackdrop(
            force: true,
            wall: [foot, foot],
            child: Builder(
              builder: (context) => widget.builder(context, light),
            ),
          ),
        );
      },
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemAppearanceSync.styleFor(dark: dark),
      child: dark == (here == Brightness.dark)
          ? page
          : Theme(
              data: dark ? AppTheme.dark(seed) : AppTheme.light(seed),
              child: page,
            ),
    );
  }
}

/// The scrolling body of a room page: it tells the room how far it has gone, wakes
/// it and lets it sleep.
class RoomScroll extends ConsumerStatefulWidget {
  const RoomScroll({
    super.key,
    required this.builder,
    this.roomHeight = 600,
    this.controller,
  });

  /// [scroll] is for the depth of the room.
  final List<Widget> Function(
    BuildContext context,
    ValueNotifier<double> scroll,
  )
  builder;

  /// How far down the moving things are; past it they sleep.
  final double roomHeight;
  final ScrollController? controller;

  @override
  ConsumerState<RoomScroll> createState() => _RoomScrollState();
}

class _RoomScrollState extends ConsumerState<RoomScroll> {
  final ValueNotifier<double> _scroll = ValueNotifier(0);
  final ValueNotifier<bool> _inSight = ValueNotifier(true);

  bool _onScroll(ScrollNotification note) {
    if (note.depth != 0 || note.metrics.axis != Axis.vertical) return false;
    _scroll.value = note.metrics.pixels;
    _inSight.value = note.metrics.pixels < widget.roomHeight;
    // The hour may have turned while the page was open. No timer watches for it.
    if (note is ScrollStartNotification) {
      ref.read(roomHourProvider.notifier).refresh();
    }
    return false;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _inSight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RoomLife(
    inSight: _inSight,
    child: NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ListView(
        controller: widget.controller,
        padding: EdgeInsets.only(
          bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: widget.builder(context, _scroll),
      ),
    ),
  );
}

/// Room for words on a page of this kind: large text, or a narrow phone, gets rows
/// to read in place of a scene to look at.
bool roomIsRoomy(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(100) <= 130 &&
    MediaQuery.sizeOf(context).width >= 340;

/// Words that a person says or wrote, in the serif. The app itself speaks sans.
TextStyle roomSay(double size, Color color, {double height = 1.08}) =>
    TextStyle(
      fontFamily: AppFonts.serif,
      fontSize: size,
      height: height,
      letterSpacing: size * -.022,
      fontWeight: FontWeight.w500,
      color: color,
    );

/// A page pushed over a room: it fades in, so that something may travel from the
/// one to the other.
class RoomRoute<T> extends PageRouteBuilder<T> {
  RoomRoute({required WidgetBuilder builder, super.settings})
    : super(
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (context, _, __) =>
            LiquidPage(force: true, child: Builder(builder: builder)),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Interval(0, .7, curve: AppCurves.out),
            reverseCurve: const Interval(.2, 1, curve: Curves.easeIn),
          ),
          child: child,
        ),
      );
}

/// A round button of glass on the wall: a letter or an icon.
class RoomRoundButton extends StatelessWidget {
  const RoomRoundButton({
    super.key,
    this.letter,
    this.icon,
    required this.label,
    required this.onTap,
  });
  final String? letter;
  final IconData? icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    const radius = BorderRadius.all(Radius.circular(23));
    return SpringPressable(
      onTap: onTap,
      growth: 6,
      semanticLabel: label,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: LiquidBox(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: GlassDecoration.of(
              context,
              elevation: GlassElevation.resting,
              borderRadius: radius,
            ),
            child: letter != null
                ? Text(
                    letter!,
                    textScaler: TextScaler.noScaling,
                    style: AppTextStyles.body(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: p.accent),
                  )
                : Icon(icon, size: 21, color: p.accent),
          ),
        ),
      ),
    );
  }
}

/// The top of a room page that was pushed: the way back, and what it is.
class RoomTopBar extends StatelessWidget {
  const RoomTopBar({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        MediaQuery.paddingOf(context).top + 4,
        16,
        0,
      ),
      child: Row(
        children: [
          RoomRoundButton(
            key: const ValueKey('room-back'),
            icon: AppIcons.back,
            label: 'Back',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.4),
                style: AppTextStyles.heading(
                  fontSize: 23,
                  height: 1.15,
                ).copyWith(color: p.ink),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
