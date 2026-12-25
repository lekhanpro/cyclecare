import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../pet_models.dart';

/// The four companions as they are, to pick one from. Null selects none.
class CompanionPortraits extends StatelessWidget {
  const CompanionPortraits({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final PetType? selected;
  final ValueChanged<PetType> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.5;
      final columns = box.maxWidth >= 560 ? 4 : 2;
      const gap = AppSpacing.md;
      final width = ((box.maxWidth - gap * (columns - 1)) / columns)
          .floorToDouble();
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final type in PetType.values)
            SizedBox(
              width: width,
              child: _Portrait(
                key: ValueKey('companion-${type.id}'),
                type: type,
                selected: type == selected,
                compact: large,
                onTap: () => onChanged(type),
              ),
            ),
        ],
      );
    },
  );
}

class _Portrait extends StatelessWidget {
  const _Portrait({
    super.key,
    required this.type,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final PetType type;
  final bool selected;
  final bool compact;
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
      growth: 4,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: '${type.defaultName}, ${type.name.toLowerCase()}',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: GlassDecoration.of(
          context,
          material: GlassMaterial.regular,
          borderRadius: radius,
          tint: selected ? accent.surface : null,
          borderColor: selected ? accent.border : null,
        ),
        child: Column(
          children: [
            Image.asset(
              type.stillAsset,
              height: compact ? 76 : 104,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(AppIcons.check, size: 16, color: accent.onSurface),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Flexible(
                  child: Text(
                    type.defaultName,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headline.copyWith(
                      color: selected ? accent.onSurface : context.inkColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a name. Null when it was left as it is.
Future<String?> askCompanionName(BuildContext context, String current) =>
    showGlassDialog<String>(
      context: context,
      builder: (_) => _NameDialog(current: current),
    );

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.current});
  final String current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Name'),
    content: TextField(
      key: const ValueKey('companion-name'),
      controller: _name,
      autofocus: true,
      maxLength: 24,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(labelText: 'Name'),
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('Save'),
      ),
    ],
  );
}
