import 'package:flutter/material.dart';
import 'lit_glass_border.dart';
import 'package:flutter/services.dart';

import '../../widgets/glass.dart';
import '../../widgets/liquid_backdrop.dart';
import '../../widgets/spring_press.dart';
import 'app_accents.dart';
import 'app_colors.dart';
import 'app_icons.dart';
import 'app_text_styles.dart';
import 'app_tokens.dart';

/// The app's Material theme, in the Liquid Glass direction.
///
/// Every route paints an ambient `LiquidBackdrop`, so the theme makes page
/// chrome clear (transparent scaffold and app bar) and turns Material's own
/// surfaces into glass: translucent fills with a lit hairline rim and capsule
/// or squircle shapes. Material widgets cannot take a backdrop blur from a
/// theme, so theme-level floating surfaces (dialogs, sheets, menus, snack
/// bars) use the heavy, nearly opaque glass fill; the app's own helpers
/// (`showAppSheet`, `confirmAction`, `showAppToast`) add the real blur.
///
/// Every filled or tinted colour still comes from [AccentRoles], which carries
/// a contrast-checked pair for each of the eight palettes in both appearances.
class AppTheme {
  AppTheme._();

  static ThemeData light(Color seed) => _build(
        seed: seed,
        brightness: Brightness.light,
      );

  static ThemeData dark(Color seed) => _build(
        seed: seed,
        brightness: Brightness.dark,
      );

  static const BorderRadius _capsuleRadius = BorderRadius.all(
    Radius.circular(AppRadii.pill),
  );

  static GlassDecoration _litFill(Color fill, bool isDark) => GlassDecoration(
        fill: fill,
        borderRadius: _capsuleRadius,
        rimTop: Colors.white.withValues(alpha: isDark ? 0.55 : 0.42),
        rimBottom: Colors.white.withValues(alpha: 0.05),
        sheen: isDark ? 0.08 : 0.07,
      );

  /// Draws a Material button's body inside the press, so the whole button moves
  /// on a spring and not only its label.
  ///
  /// Material itself is left clear. Where a call site sets its own background,
  /// Material paints that and this layer adds only the light. Material clips
  /// this layer to the button's shape, so these buttons sink a little where the
  /// app's own glass buttons swell.
  static ButtonLayerBuilder _springLayer(
    GlassDecoration Function(BuildContext context)? body, {
    Color? disabledFill,
    Color? glow,
  }) =>
      (context, states, child) {
        final off = states.contains(WidgetState.disabled);
        final ownFill = (Material.maybeOf(context)?.color?.a ?? 0) > 0;
        final glass = body == null || ownFill ? null : body(context);
        Widget layer = child ?? const SizedBox.shrink();
        if (glass != null) {
          layer = DecoratedBox(
            decoration: off
                ? GlassDecoration(
                    fill: disabledFill ?? Colors.transparent,
                    borderRadius: glass.borderRadius,
                    shape: glass.shape,
                    rimWidth: 0,
                  )
                : glass,
            child: layer,
          );
        }
        if (states.contains(WidgetState.focused)) {
          final ring = AccentRoles.of(context).border;
          layer = DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
              shape: StadiumBorder(
                side: BorderSide(color: ring, width: AppStrokes.focus),
              ),
            ),
            child: layer,
          );
        }
        return PressEffect(enabled: !off, glowColor: glow, child: layer);
      };

  /// Text button height: shorter than a filled control, still a comfortable
  /// target.
  static const double _textButtonHeight = 44;

  /// Icon buttons are 44pt glass circles; the padded tap target keeps 48.
  static const double _iconButtonSize = 44;

  static const double _inputMinHeight = 50;
  static const double _inputPadding = 15;

  static ThemeData _build({
    required Color seed,
    required Brightness brightness,
  }) {
    final isDark = brightness == Brightness.dark;
    final accent = AccentRoles.resolve(seed, brightness);
    final danger = AccentRoles.destructive(brightness);
    final dangerText = AccentRoles.dangerText(brightness);

    final canvas = isDark ? AppColors.darkCanvas : AppColors.canvas;
    final paper = isDark ? AppColors.darkPaper : AppColors.paper;
    final ink = isDark ? AppColors.darkText : AppColors.ink;
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;
    final subtle = isDark
        ? AppColors.darkMuted.withValues(alpha: 0.62)
        : AppColors.subtle;
    final sage = isDark ? AppColors.darkSage : AppColors.sage;

    // ── Glass roles ────────────────────────────────────────────────────────
    final regular = GlassTokens.spec(GlassMaterial.regular, brightness);
    final thin = GlassTokens.spec(GlassMaterial.thin, brightness);
    final chrome = GlassTokens.spec(GlassMaterial.chrome, brightness);
    final separator = GlassTokens.separator(brightness);
    final well = GlassTokens.well(brightness);
    final scrim = GlassTokens.scrim(brightness);
    // A floating surface the theme cannot blur: nearly opaque, so whatever is
    // beneath it never competes with its text.
    // Alerts and menus are the thickest glass (as on iOS): what shows through
    // a thinner pane above a blurred page reads as a grey band, not as glass.
    final floating = GlassTokens.body(brightness)
        .withValues(alpha: isDark ? 0.96 : 0.97);
    final rim = BorderSide(color: regular.rimTop, width: 0.8);
    final faintRim = BorderSide(
      color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.70),
      width: 0.8,
    );

    final generated = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final scheme = generated.copyWith(
      primary: accent.fill,
      onPrimary: accent.onFill,
      primaryContainer: accent.surface,
      onPrimaryContainer: accent.onSurface,
      secondaryContainer: accent.surface,
      onSecondaryContainer: accent.onSurface,
      error: danger.$1,
      onError: danger.$2,
      surface: paper,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: paper,
      surfaceContainer: paper,
      surfaceContainerHigh: isDark ? AppColors.darkCardElevated : canvas,
      surfaceContainerHighest: isDark ? AppColors.darkCardElevated : canvas,
      outline: isDark ? AppColors.darkLine : AppColors.line,
      outlineVariant: separator,
      inverseSurface: ink,
      onInverseSurface: canvas,
      inversePrimary: AccentRoles.resolve(
        seed,
        isDark ? Brightness.light : Brightness.dark,
      ).text,
      surfaceTint: Colors.transparent,
      shadow: AppColors.ink,
      scrim: scrim,
    );

    final textTheme = AppTextStyles.textTheme.apply(
      bodyColor: ink,
      displayColor: ink,
    );
    const capsule = StadiumBorder();
    final buttonLabel = AppTextStyles.body(
      fontSize: 16,
      height: 1.25,
      letterSpacing: -0.2,
      fontWeight: FontWeight.w600,
    );
    const buttonPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.xl,
      vertical: 14,
    );
    final disabledFill = ink.withValues(alpha: 0.08);
    final disabledInk = ink.withValues(alpha: 0.38);

    // Material's own highlight is off: the button's layer draws the light under
    // the finger (see [_springLayer]).
    const noOverlay = WidgetStatePropertyAll(Colors.transparent);

    // Inputs are inset glass wells: a translucent fill with a faint lit rim,
    // an accent stroke and soft ring on focus.
    final fieldFill = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.white.withValues(alpha: 0.62);
    OutlineInputBorder field(Color color, {double width = 0.8}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide(color: color, width: width),
        );
    final fieldEdge = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.ink.withValues(alpha: 0.10);

    // Floating glass the theme draws (alerts, pickers, menus): the same
    // top-left-lit rim as the app's own glass, not a uniform hairline.
    final litRimTop = Colors.white.withValues(alpha: isDark ? 0.30 : 0.95);
    final litRimBottom = Colors.white.withValues(alpha: isDark ? 0.06 : 0.35);
    final dialogShape = LitGlassBorder(
      borderRadius: BorderRadius.circular(AppRadii.sheet),
      rimTop: litRimTop,
      rimBottom: litRimBottom,
    );
    final menuShape = LitGlassBorder(
      borderRadius: BorderRadius.circular(20),
      rimTop: litRimTop,
      rimBottom: litRimBottom,
    );

    WidgetStateProperty<Color?> selectedFill(Color on, Color? off) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? on : off,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // The design's exact accent pairs, measured for contrast. Without this
      // the AccentRoles.of fallback derives them from colorScheme.primary.
      extensions: <ThemeExtension<dynamic>>[accent],
      textTheme: textTheme,
      // Clear: every route paints the ambient backdrop beneath its scaffold.
      scaffoldBackgroundColor: Colors.transparent,
      // Material "canvas" surfaces (dropdown menus, drawers) stay opaque.
      canvasColor: canvas,
      cardColor: regular.fill,
      dividerColor: separator,
      disabledColor: disabledInk,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // Apple controls answer a press with a highlight and a slight scale,
      // not an ink ripple.
      splashFactory: NoSplash.splashFactory,
      focusColor: accent.text.withValues(alpha: isDark ? 0.16 : 0.09),
      hoverColor: accent.text.withValues(alpha: isDark ? 0.11 : 0.06),
      splashColor: Colors.transparent,
      highlightColor: accent.text.withValues(alpha: isDark ? 0.12 : 0.07),
      iconTheme: IconThemeData(color: ink, size: 22),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: LiquidPageTransitionsBuilder(),
          TargetPlatform.iOS: LiquidPageTransitionsBuilder(),
          TargetPlatform.fuchsia: LiquidPageTransitionsBuilder(),
          TargetPlatform.linux: LiquidPageTransitionsBuilder(),
          TargetPlatform.macOS: LiquidPageTransitionsBuilder(),
          TargetPlatform.windows: LiquidPageTransitionsBuilder(),
        },
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(AppIcons.back, size: 20),
        closeButtonIconBuilder: (_) => const Icon(AppIcons.close, size: 20),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent.border,
        selectionColor: accent.fill.withValues(alpha: 0.24),
        selectionHandleColor: accent.border,
      ),
      // iOS navigation bar: clear at rest, chrome glass once content scrolls
      // under it, a centred headline title.
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        toolbarHeight: 56,
        titleSpacing: AppSpacing.lg,
        backgroundColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.scrolledUnder)
              ? chrome.fill
              : Colors.transparent,
        ),
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
                .copyWith(statusBarColor: Colors.transparent)
            : SystemUiOverlayStyle.dark
                .copyWith(statusBarColor: Colors.transparent),
        titleTextStyle: AppTextStyles.headline.copyWith(color: ink),
        iconTheme: IconThemeData(color: ink, size: 22),
        actionsIconTheme: IconThemeData(color: ink, size: 22),
      ),
      // Card: a regular glass panel with a lit rim. Card cannot paint the
      // outside-only shadow, so it stays flat; AppCard is the richer option.
      cardTheme: CardThemeData(
        elevation: 0,
        color: regular.fill,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: rim,
        ),
      ),
      // Chips: glass capsules; selected is accent-tinted.
      chipTheme: ChipThemeData(
        elevation: 0,
        pressElevation: 0,
        backgroundColor: thin.fill,
        disabledColor: ink.withValues(alpha: 0.06),
        selectedColor: GlassTokens.tintedFill(accent.surface, brightness),
        secondarySelectedColor:
            GlassTokens.tintedFill(accent.surface, brightness),
        surfaceTintColor: Colors.transparent,
        checkmarkColor: accent.onSurface,
        showCheckmark: false,
        labelStyle: textTheme.labelMedium?.copyWith(color: ink),
        secondaryLabelStyle:
            textTheme.labelMedium?.copyWith(color: accent.onSurface),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? BorderSide(color: accent.border, width: AppStrokes.hairline)
              : faintRim,
        ),
        shape: capsule,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        isDense: false,
        constraints: const BoxConstraints(minHeight: _inputMinHeight),
        contentPadding: const EdgeInsets.all(_inputPadding),
        border: field(fieldEdge),
        enabledBorder: field(fieldEdge),
        disabledBorder: field(fieldEdge.withValues(alpha: 0.05)),
        focusedBorder: _RingedInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide(color: accent.border, width: 1.2),
          ringColor: accent.border.withValues(alpha: isDark ? 0.28 : 0.16),
        ),
        errorBorder: field(dangerText),
        focusedErrorBorder: _RingedInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide(color: dangerText, width: 1.2),
          ringColor: dangerText.withValues(alpha: isDark ? 0.28 : 0.16),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: muted),
        floatingLabelStyle: textTheme.bodyMedium?.copyWith(color: accent.text),
        hintStyle: textTheme.bodyMedium?.copyWith(color: muted),
        helperStyle: textTheme.bodySmall?.copyWith(color: muted),
        errorStyle: textTheme.bodySmall?.copyWith(color: dangerText),
        prefixIconColor: muted,
        suffixIconColor: muted,
      ),
      // Prominent: the accent capsule. AccentRoles keeps every palette's
      // label above 4.5:1.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(
            AppLayout.minTouchTarget,
            AppLayout.minTouchTarget,
          ),
          backgroundColor: Colors.transparent,
          foregroundColor: accent.onFill,
          disabledBackgroundColor: Colors.transparent,
          disabledForegroundColor: disabledInk,
          elevation: 0,
          shape: capsule,
          textStyle: buttonLabel,
          padding: buttonPadding,
        ).copyWith(
          overlayColor: noOverlay,
          backgroundBuilder: _springLayer(
            (context) => _litFill(accent.fill, isDark),
            disabledFill: disabledFill,
            glow: Colors.white.withValues(alpha: 0.30),
          ),
        ),
      ),
      // Tinted: the accent's soft wash as glass, with accent ink.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(
            AppLayout.minTouchTarget,
            AppLayout.minTouchTarget,
          ),
          backgroundColor: Colors.transparent,
          foregroundColor: accent.onSurface,
          disabledBackgroundColor: Colors.transparent,
          disabledForegroundColor: disabledInk,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          shape: capsule,
          textStyle: buttonLabel,
          padding: buttonPadding,
        ).copyWith(
          overlayColor: noOverlay,
          backgroundBuilder: _springLayer(
            (context) => GlassDecoration.of(
              context,
              borderRadius: _capsuleRadius,
              tint: accent.surface,
            ),
            disabledFill: disabledFill,
          ),
        ),
      ),
      // Glass: a clear capsule with a lit rim and accent ink.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(
            AppLayout.minTouchTarget,
            AppLayout.minTouchTarget,
          ),
          backgroundColor: Colors.transparent,
          foregroundColor: accent.text,
          disabledForegroundColor: disabledInk,
          side: BorderSide.none,
          shape: capsule,
          textStyle: buttonLabel,
          padding: buttonPadding,
        ).copyWith(
          overlayColor: noOverlay,
          backgroundBuilder: _springLayer(
            (context) =>
                GlassDecoration.of(context, borderRadius: _capsuleRadius),
            disabledFill: disabledFill,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(_textButtonHeight, _textButtonHeight),
          foregroundColor: accent.text,
          disabledForegroundColor: disabledInk,
          textStyle: AppTextStyles.body(
            fontSize: 15,
            height: 1.25,
            letterSpacing: -0.1,
            fontWeight: FontWeight.w600,
          ),
          shape: capsule,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
        ).copyWith(
          overlayColor: noOverlay,
          backgroundBuilder: _springLayer(null),
        ),
      ),
      // A 44pt circular glass button with a lit rim.
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(_iconButtonSize),
          fixedSize: const Size.square(_iconButtonSize),
          padding: EdgeInsets.zero,
          iconSize: 20,
          backgroundColor: Colors.transparent,
          foregroundColor: ink,
          disabledForegroundColor: disabledInk,
          shape: const CircleBorder(),
        ).copyWith(
          overlayColor: noOverlay,
          backgroundBuilder: _springLayer(
            (context) => GlassDecoration.of(context, shape: BoxShape.circle),
            disabledFill: disabledFill,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: selectedFill(GlassTokens.thumb(brightness), well),
          foregroundColor: selectedFill(accent.text, muted),
          side: WidgetStatePropertyAll(BorderSide(color: separator)),
          shape: const WidgetStatePropertyAll(capsule),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: AppLayout.navigationBarHeight,
        elevation: 0,
        backgroundColor: chrome.fill,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        indicatorColor: accent.fill.withValues(alpha: isDark ? 0.26 : 0.12),
        indicatorShape: capsule,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppTextStyles.body(
            fontSize: 12,
            height: 1.2,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ).copyWith(color: selected ? accent.text : muted);
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? accent.text : muted,
            size: 23,
          );
        }),
      ),
      // Sheets: heavy glass, 34 corners, a grabber.
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        backgroundColor: floating,
        modalBackgroundColor: floating,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: scrim,
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: ink.withValues(alpha: isDark ? 0.30 : 0.20),
        dragHandleSize: const Size(36, 5),
      ),
      // Alerts: a heavy glass card with continuous corners and a lit rim.
      dialogTheme: DialogThemeData(
        elevation: 18,
        backgroundColor: floating,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.ink.withValues(alpha: isDark ? 0.50 : 0.18),
        barrierColor: scrim,
        shape: dialogShape,
        titleTextStyle: AppTextStyles.title3.copyWith(color: ink),
        contentTextStyle: AppTextStyles.subheadline.copyWith(color: muted),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: floating,
        surfaceTintColor: Colors.transparent,
        elevation: 18,
        shadowColor: AppColors.ink.withValues(alpha: isDark ? 0.50 : 0.18),
        shape: dialogShape,
        headerBackgroundColor: Colors.transparent,
        headerForegroundColor: ink,
        headerHeadlineStyle: AppTextStyles.title2.copyWith(color: ink),
        headerHelpStyle: AppTextStyles.footnote.copyWith(color: muted),
        weekdayStyle: AppTextStyles.footnote.copyWith(color: muted),
        dayStyle: AppTextStyles.subheadline,
        dayForegroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return disabledInk;
          return s.contains(WidgetState.selected) ? accent.onFill : ink;
        }),
        dayBackgroundColor: selectedFill(accent.fill, null),
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.onFill : accent.text,
        ),
        todayBackgroundColor: selectedFill(accent.fill, null),
        todayBorder: BorderSide(color: accent.border, width: 1.2),
        yearForegroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.onFill : ink,
        ),
        yearBackgroundColor: selectedFill(accent.fill, null),
        rangePickerBackgroundColor: floating,
        rangePickerHeaderBackgroundColor: Colors.transparent,
        rangePickerHeaderForegroundColor: ink,
        rangeSelectionBackgroundColor:
            accent.fill.withValues(alpha: isDark ? 0.22 : 0.14),
        dividerColor: separator,
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: muted),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: accent.text),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: floating,
        elevation: 18,
        shape: dialogShape,
        dialBackgroundColor: well,
        dialHandColor: accent.fill,
        dialTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.onFill : ink,
        ),
        hourMinuteColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? GlassTokens.tintedFill(accent.surface, brightness)
              : well,
        ),
        hourMinuteTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.onSurface : ink,
        ),
        hourMinuteShape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        dayPeriodColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? GlassTokens.tintedFill(accent.surface, brightness)
              : Colors.transparent,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.onSurface : muted,
        ),
        dayPeriodBorderSide: BorderSide(color: separator),
        entryModeIconColor: muted,
        helpTextStyle: AppTextStyles.footnote.copyWith(color: muted),
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: muted),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: accent.text),
      ),
      // A floating glass capsule. `showAppToast` adds the real blur.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: floating,
        contentTextStyle: AppTextStyles.body(
          fontSize: 15,
          height: 1.4,
          fontWeight: FontWeight.w500,
        ).copyWith(color: ink),
        actionTextColor: accent.text,
        disabledActionTextColor: disabledInk,
        closeIconColor: ink,
        insetPadding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
          side: faintRim,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: separator,
        dividerHeight: 0.5,
        indicator: ShapeDecoration(
          shape: capsule,
          color: GlassTokens.tintedFill(accent.surface, brightness),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: accent.onSurface,
        unselectedLabelColor: muted,
        labelStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        overlayColor: noOverlay,
        splashFactory: NoSplash.splashFactory,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent.fill,
        linearTrackColor: well,
        circularTrackColor: Colors.transparent,
        refreshBackgroundColor: floating,
        linearMinHeight: AppSpacing.xs,
      ),
      // Material sliders get the thumb `GlassSlider` draws; new code should use
      // `GlassSlider`, which also springs and stretches.
      sliderTheme: SliderThemeData(
        activeTrackColor: accent.fill,
        inactiveTrackColor: well,
        disabledActiveTrackColor: accent.fill.withValues(alpha: 0.4),
        disabledInactiveTrackColor: well,
        thumbColor: isDark ? AppColors.darkText : Colors.white,
        overlayColor: Colors.transparent,
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        trackHeight: 6,
        thumbShape: _LitThumbShape(edge: accent.fill),
        valueIndicatorColor: floating,
        valueIndicatorTextStyle: AppTextStyles.footnote.copyWith(color: ink),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: selectedFill(accent.fill, null),
        checkColor: WidgetStatePropertyAll(accent.onFill),
        side: BorderSide(color: subtle, width: AppStrokes.selected),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent.fill : subtle,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: separator,
        thickness: 0.5,
        space: AppStrokes.hairline,
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: AppSpacing.md,
        iconColor: muted,
        textColor: ink,
        tileColor: Colors.transparent,
        selectedColor: accent.text,
        selectedTileColor: accent.fill.withValues(alpha: isDark ? 0.18 : 0.08),
        titleTextStyle: AppTextStyles.body(
          fontSize: 16,
          height: 1.35,
          letterSpacing: -0.2,
          fontWeight: FontWeight.w500,
        ).copyWith(color: ink),
        subtitleTextStyle: AppTextStyles.footnote.copyWith(color: muted),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
      ),
      // Disclosure rows: no Material dividers or fill; the chevron and the
      // open title take the accent, the way a grouped iOS disclosure does.
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: accent.text,
        collapsedIconColor: muted,
        textColor: ink,
        collapsedTextColor: ink,
        tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
        expandedAlignment: Alignment.topLeft,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: floating,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: AppColors.ink.withValues(alpha: isDark ? 0.50 : 0.16),
        shape: menuShape,
        textStyle: AppTextStyles.body(fontSize: 16, letterSpacing: -0.2)
            .copyWith(color: ink),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(floating),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(12),
          shadowColor: WidgetStatePropertyAll(
            AppColors.ink.withValues(alpha: isDark ? 0.50 : 0.16),
          ),
          shape: WidgetStatePropertyAll(menuShape),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: AppSpacing.sm),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: AppTextStyles.body(fontSize: 16).copyWith(color: ink),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(floating),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(12),
          shape: WidgetStatePropertyAll(menuShape),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: fieldFill,
          border: field(fieldEdge),
          enabledBorder: field(fieldEdge),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: ShapeDecoration(
          color: isDark
              ? const Color(0xFF3B3441).withValues(alpha: 0.96)
              : AppColors.ink.withValues(alpha: 0.92),
          shape: capsule,
        ),
        textStyle: AppTextStyles.footnote.copyWith(
          color: isDark ? AppColors.darkText : Colors.white,
        ),
      ),
      // Matches AppToggle: sage when on, a recessed well when off, a white
      // knob (dark mode's knob is the dark ink, because white on pale sage
      // fails 3:1).
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return paper.withValues(alpha: 0.7);
          }
          return states.contains(WidgetState.selected) && isDark
              ? AppColors.darkOnAccent
              : AppColors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return ink.withValues(alpha: 0.10);
          }
          return states.contains(WidgetState.selected)
              ? sage
              : ink.withValues(alpha: isDark ? 0.24 : 0.16);
        }),
        trackOutlineColor:
            const WidgetStatePropertyAll<Color>(Colors.transparent),
        thumbIcon: const WidgetStatePropertyAll<Icon?>(null),
      ),
    );
  }
}

/// An outline border that adds a 3 px soft focus ring outside the accent
/// stroke.
///
/// OutlineInputBorder paints one stroke; the ring is drawn first, just outside
/// it, so the field's own geometry and label gap are unchanged.
class _RingedInputBorder extends OutlineInputBorder {
  const _RingedInputBorder({
    super.borderSide,
    super.borderRadius,
    required this.ringColor,
  });

  final Color ringColor;

  @override
  _RingedInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) =>
      _RingedInputBorder(
        borderSide: borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
        ringColor: ringColor,
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is OutlineInputBorder) {
      final from = a is _RingedInputBorder
          ? a.ringColor
          : ringColor.withValues(alpha: 0);
      return _RingedInputBorder(
        borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        ringColor: Color.lerp(from, ringColor, t)!,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final outer = borderRadius
        .resolve(textDirection)
        .toRRect(rect)
        .inflate(AppStrokes.focus / 2);
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppStrokes.focus
        ..color = ringColor,
    );
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _RingedInputBorder &&
      other.ringColor == ringColor &&
      super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, ringColor);
}

/// A flat glass thumb with one soft shadow, growing a little while held.
class _LitThumbShape extends SliderComponentShape {
  const _LitThumbShape({required this.edge});

  final Color edge;
  static const double _radius = 13;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final held = activationAnimation.value;
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: _radius * 2 + 6 * held,
        height: _radius * 2 + 3 * held,
      ),
      const Radius.circular(_radius * 2),
    );
    context.canvas
      ..drawRRect(
        body.shift(const Offset(0, 2)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.20)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawRRect(body, Paint()..color = sliderTheme.thumbColor!)
      ..drawRRect(
        body.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = edge.withValues(alpha: 0.22 + 0.3 * held),
      );
  }
}
