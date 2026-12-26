import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/evening.dart';
import '../domain/together_card.dart';
import 'evening_screen.dart';
import 'together_kit.dart';

/// How long, and what sort of evening. Then the cards.
class TimeForTwoScreen extends ConsumerStatefulWidget {
  const TimeForTwoScreen({super.key});

  @override
  ConsumerState<TimeForTwoScreen> createState() => _TimeForTwoScreenState();
}

class _TimeForTwoScreenState extends ConsumerState<TimeForTwoScreen> {
  EveningLength _length = EveningLength.twenty;
  EveningFeel? _feel;

  void _deal() {
    final feel = _feel!;
    final hand = ref.read(eveningDealerProvider).deal(_length, feel);
    Haptics.commit();
    // In place of this page, so finishing goes back to where they came from.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => EveningScreen(hand: hand, feel: feel),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Time for two',
    bottomBar: GlassButton(
      key: const ValueKey('together-deal'),
      label: _feel == null ? 'Pick a feel first' : 'Deal the cards',
      expand: true,
      onPressed: _feel == null ? null : _deal,
    ),
    children: [
      const SectionHeader(title: 'How long have you got?'),
      Row(
        children: [
          for (final length in EveningLength.values) ...[
            if (length.index > 0) const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _LengthTile(
                key: ValueKey('together-length-${length.minutes}'),
                length: length,
                selected: length == _length,
                onTap: () => setState(() => _length = length),
              ),
            ),
          ],
        ],
      ),
      const SectionGap(large: true),
      const SectionHeader(title: 'What sort of evening?'),
      ChoiceGrid(
        children: [
          for (final feel in EveningFeel.values)
            PictureChoice(
              key: ValueKey('together-feel-${feel.name}'),
              title: feel.label,
              subtitle: feel.line,
              symbol: feel.symbol,
              selected: feel == _feel,
              onTap: () => setState(() => _feel = feel),
            ),
        ],
      ),
    ],
  );
}

/// The part of an hour, drawn, with its minutes in the middle.
class _LengthTile extends StatelessWidget {
  const _LengthTile({
    super.key,
    required this.length,
    required this.selected,
    required this.onTap,
  });

  final EveningLength length;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.card);
    return SpringPressable(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: 'About ${length.minutes} minutes, ${length.cards} cards',
      excludeChildSemantics: true,
      growth: -4,
      borderRadius: radius,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: selected ? accent.border : Colors.transparent,
            width: 2,
          ),
        ),
        child: GlassPanel(
          borderRadius: radius,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Column(
            children: [
              CustomPaint(
                painter: _HourPainter(
                  part: length.minutes / 60,
                  track: accent.surface,
                  fill: selected
                      ? accent.fill
                      : accent.fill.withValues(alpha: .45),
                ),
                child: SizedBox.square(
                  dimension: 72,
                  child: Center(
                    // Inside a ring, so it stays the size of the ring.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Text(
                        '${length.minutes}',
                        style: AppTextStyles.title2.copyWith(
                          color: context.inkColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${length.cards} cards',
                textAlign: TextAlign.center,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.5),
                style: AppTextStyles.footnote.copyWith(
                  color: context.mutedColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HourPainter extends CustomPainter {
  const _HourPainter({
    required this.part,
    required this.track,
    required this.fill,
  });
  final double part;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(rect, paint..color = track)
      ..drawArc(rect, -1.5708, 6.2832 * part, false, paint..color = fill);
  }

  @override
  bool shouldRepaint(_HourPainter old) =>
      old.part != part || old.track != track || old.fill != fill;
}
