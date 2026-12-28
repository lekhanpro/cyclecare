import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/web_releases.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../settings/presentation/settings_rows.dart';
import '../web_notices.dart' show webReleasesProvider;

/// Which version waits, and a way to look for one. Web version only.
class WebVersionRow extends ConsumerStatefulWidget {
  const WebVersionRow({super.key});

  @override
  ConsumerState<WebVersionRow> createState() => _WebVersionRowState();
}

class _WebVersionRowState extends ConsumerState<WebVersionRow> {
  bool _busy = false;

  Future<void> _tap(WebReleases releases) async {
    final ready = releases.state.value.ready;
    if (ready != null) {
      final now = await confirmAction(
        context,
        title: 'Use version ${ready.version}?',
        message: [
          ...ready.changes,
          'CycleCare starts again. Your records stay as they are.',
        ].join('\n\n'),
        confirmLabel: 'Start it now',
        cancelLabel: 'Not now',
        destructive: false,
      );
      if (now) await releases.agree(now: true);
      return;
    }
    setState(() => _busy = true);
    final reached = await releases.look();
    if (!mounted) return;
    setState(() => _busy = false);
    if (releases.state.value.ready == null) {
      showAppToast(
        context,
        message: reached
            ? 'You have the newest version.'
            : 'Could not look. Check your connection.',
        kind: reached ? ToastKind.success : ToastKind.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final releases = ref.watch(webReleasesProvider);
    return ValueListenableBuilder(
      valueListenable: releases.state,
      builder: (context, state, _) => SettingsNavRow(
        icon: AppIcons.download,
        opens: false,
        title: switch (state.ready) {
          final ready? => 'Version ${ready.version} is ready',
          null => 'Look for a new version',
        },
        subtitle: state.ready != null
            ? 'Used only when you say so'
            : state.kept
            ? 'This one is on your device and works without a connection'
            : 'Not kept on this device yet, so it needs a connection',
        onTap: _busy ? null : () => _tap(releases),
      ),
    );
  }
}
