import 'package:flutter/material.dart';

import '../../../core/storage/web/web_records.dart';
import '../../../core/theme/cyclecare_theme.dart';

/// Says on every page that these are not real records, and leads back.
/// Passes [child] through everywhere else.
class LookAroundFrame extends StatelessWidget {
  const LookAroundFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final records = WebRecords.instance;
    if (records == null || !records.lookingAround) return child;
    final accent = context.accent;
    return Column(
      // Drawn after the app, though it stands above it: pages hide everything
      // drawn before them from screen readers.
      verticalDirection: VerticalDirection.up,
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
        Material(
          color: accent.surface,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Example records. Nothing you add is kept.',
                      style: AppTextStyles.body(
                        fontSize: 14,
                        height: 1.3,
                      ).copyWith(color: accent.onSurface),
                    ),
                  ),
                  TextButton(
                    onPressed: records.host.reload,
                    child: Text(
                      'Leave',
                      style: TextStyle(color: accent.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
