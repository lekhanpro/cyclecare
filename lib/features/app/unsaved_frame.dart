import 'package:flutter/material.dart';

import '../../core/storage/unsaved_changes.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../settings/data_backup_screen.dart';

/// Says above every page that something was not saved, until it is.
class UnsavedFrame extends StatelessWidget {
  const UnsavedFrame({super.key, required this.navigator, required this.child});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: UnsavedChanges.now,
    builder: (context, unsaved, _) => Column(
      // Drawn after the app, though it stands above it: pages hide everything
      // drawn before them from screen readers.
      verticalDirection: VerticalDirection.up,
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: unsaved != null,
            child: child,
          ),
        ),
        if (unsaved != null)
          _UnsavedNote(unsaved: unsaved, navigator: navigator),
      ],
    ),
  );
}

class _UnsavedNote extends StatefulWidget {
  const _UnsavedNote({required this.unsaved, required this.navigator});

  final UnsavedChanges unsaved;
  final GlobalKey<NavigatorState> navigator;

  @override
  State<_UnsavedNote> createState() => _UnsavedNoteState();
}

class _UnsavedNoteState extends State<_UnsavedNote> {
  bool _busy = false;
  bool _failedAgain = false;

  Future<void> _tryAgain() async {
    setState(() => _busy = true);
    final kept = await widget.unsaved.tryAgain();
    if (mounted) {
      setState(() {
        _busy = false;
        _failedAgain = !kept;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: MediaQuery.withClampedTextScaling(
          // Large enough to read, and still a page left under it.
          maxScaleFactor: 1.5,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(AppIcons.warning, color: AppColors.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'This was not saved. ${_failedAgain ? 'It still does '
                                  'not work.' : 'There may be no room left.'} '
                        'Do not close CycleCare yet: free some space and try '
                        'again, or save a backup file, which has it too.',
                        style: AppTextStyles.body(
                          fontSize: 14,
                          height: 1.35,
                        ).copyWith(color: context.inkColor),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('unsaved-backup'),
                      onPressed: () => widget.navigator.currentState?.push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DataBackupScreen(),
                        ),
                      ),
                      child: const Text('Save a backup'),
                    ),
                    TextButton(
                      key: const ValueKey('unsaved-again'),
                      onPressed: _busy ? null : _tryAgain,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
