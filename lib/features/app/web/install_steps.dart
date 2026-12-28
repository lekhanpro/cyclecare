import 'package:flutter/material.dart';

import '../../../core/platform/web_place.dart';
import '../../../core/theme/cyclecare_theme.dart';

/// How to put CycleCare on the home screen or in the Dock.
class InstallSteps extends StatelessWidget {
  const InstallSteps({super.key, required this.device});

  final WebDevice device;

  static List<String> _steps(WebDevice device) => switch (device) {
    WebDevice.mac => const [
      'In the menu bar, open File.',
      'Choose "Add to Dock", then Add.',
      'Open CycleCare from the Dock.',
    ],
    _ => const [
      'Tap the Share button of your browser.',
      'Scroll down and choose "Add to Home Screen", then Add.',
      'Open CycleCare from your home screen.',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.body(
      fontSize: 16,
      height: 1.4,
    ).copyWith(color: context.inkColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, step) in _steps(device).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 28, child: Text('${index + 1}.', style: style)),
                Expanded(child: Text(step, style: style)),
              ],
            ),
          ),
      ],
    );
  }
}
