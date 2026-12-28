import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/platform/web_place.dart';
import '../../../core/storage/web/web_records.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../storage_recovery_screen.dart';
import 'install_steps.dart';
import 'made_up_records.dart';
import 'web_page.dart';
import 'web_unlock_page.dart';

/// The web version's front door. It shows the app once the records are open
/// here and nowhere else, and says what is in the way until then.
class WebStart extends StatefulWidget {
  const WebStart({
    super.key,
    required this.records,
    required this.settle,
    required this.app,
  });

  final WebRecords records;

  /// Runs after the records opened and before the app reads them.
  final Future<void> Function({required bool brandNew}) settle;
  final WidgetBuilder app;

  @override
  State<WebStart> createState() => _WebStartState();
}

class _WebStartState extends State<WebStart> {
  WebOpening? _opening;
  bool _settled = false;
  bool _firstWords = false;
  bool _pastGate = false;
  StreamSubscription<void>? _lost;

  WebRecords get _records => widget.records;

  @override
  void initState() {
    super.initState();
    _lost = _records.lost.listen((_) {
      if (mounted) {
        setState(() {
          _settled = false;
          _opening = const WebElsewhere();
        });
      }
    });
    _start();
  }

  @override
  void dispose() {
    _lost?.cancel();
    super.dispose();
  }

  Future<void> _start({bool takeOver = false}) async {
    setState(() => _opening = null);
    await _show(
      await _records.start(pastGate: _pastGate, takeOver: takeOver),
    );
  }

  Future<void> _show(WebOpening opening) async {
    if (opening is WebReady) {
      await widget.settle(brandNew: opening.brandNew);
      final empty =
          !_records.lookingAround &&
          (await SharedPreferences.getInstance()).getKeys().isEmpty;
      if (!mounted) return;
      _firstWords = empty;
      _settled = true;
    }
    if (mounted) setState(() => _opening = opening);
  }

  void _goOn() {
    _pastGate = true;
    _start();
  }

  Future<void> _lookAround() async {
    await _records.lookAround(madeUpRecords(DateTime.now()));
    await _show(const WebReady());
  }

  Widget get _lookAroundButton => PrimaryButton(
    label: 'Just look around',
    outlined: true,
    onPressed: _lookAround,
  );

  @override
  Widget build(BuildContext context) {
    final opening = _opening;
    if (opening is WebReady && _settled) {
      return _firstWords ? WebPageApp(child: _words()) : widget.app(context);
    }
    if (opening case WebBlocked(:final problem)) {
      return StorageRecoveryApp(
        problem: problem,
        onOpened: (_) => _start(),
        onRetry: _start,
      );
    }
    return WebPageApp(
      child: switch (opening) {
        WebAtGate() => _gate(opening),
        WebLocked() => WebUnlockPage(records: _records, onOpened: _show),
        WebElsewhere() => WebPage(
          symbol: 'privacy_lock',
          title: 'Open in another tab',
          text:
              'CycleCare is already open in another tab or window. Only one '
              'can save at a time, so nothing gets mixed up.',
          children: [
            PrimaryButton(
              label: 'Use it here',
              onPressed: () => _start(takeOver: true),
            ),
          ],
        ),
        WebCannot() => WebPage(
          symbol: 'privacy_lock',
          title: 'Not in this browser',
          text:
              'This browser cannot keep your records encrypted, so CycleCare '
              'does not keep any here. A private window or an old version can '
              'be the reason. Nothing was changed.',
          children: [
            PrimaryButton(label: 'Try again', onPressed: _start),
            _lookAroundButton,
          ],
        ),
        _ => const _Opening(),
      },
    );
  }

  /// Said once, before the first record.
  Widget _words() => WebPage(
    symbol: 'privacy_lock',
    title: 'Before you start',
    text:
        'Your records stay in this browser, encrypted. There is no account '
        'and no copy anywhere else.',
    children: [
      InfoBanner(
        icon: AppIcons.warning,
        title: 'Records in a browser can be lost',
        message: _records.host.place.installed
            ? 'Removing CycleCare from this device, or clearing website data, '
                  'deletes your records. Save a backup now and then.'
            : 'Clearing website data deletes your records. Save a backup now '
                  'and then.',
      ),
      const InfoBanner(
        title: 'A website is not an app from a store',
        message:
            'It is loaded from our website, so you trust that website each '
            'time it updates. Screenshots cannot be blocked.',
      ),
      PrimaryButton(
        label: 'Start',
        onPressed: () => setState(() => _firstWords = false),
      ),
    ],
  );

  Widget _gate(WebAtGate at) {
    final device = _records.host.place.device;
    switch (at.gate) {
      case WebGateKind.homeScreen:
        return WebPage(
          symbol: 'phone_away',
          title: 'Put CycleCare on your home screen',
          text:
              'In a browser tab, your records would be deleted after seven '
              'days without a visit. On the home screen they stay.',
          children: [
            InstallSteps(device: device),
            _lookAroundButton,
            if (at.hasRecords) ...[
              const InfoBanner(
                title: 'There are records in this tab',
                message:
                    'The app on your home screen starts empty. Open the '
                    'records here, save a backup, then restore it there.',
              ),
              PrimaryButton(
                label: 'Open the records in this tab',
                outlined: true,
                onPressed: _goOn,
              ),
            ],
          ],
        );
      case WebGateKind.dock:
        return WebPage(
          symbol: 'phone_away',
          title: 'Put CycleCare in your Dock',
          text:
              'In a tab, Safari deletes your records after seven days without '
              'a visit. In the Dock they stay. Chrome, Edge and Firefox keep '
              'them in a tab too.',
          children: [
            InstallSteps(device: device),
            _lookAroundButton,
            Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  if (await confirmAction(
                    context,
                    title: 'Keep records in this tab?',
                    message:
                        'If you do not open this page for seven days, Safari '
                        'deletes everything you wrote here.',
                    confirmLabel: 'Use this tab',
                  )) {
                    _goOn();
                  }
                },
                child: const Text('Use this tab anyway'),
              ),
            ),
          ],
        );
      case WebGateKind.androidApp:
        return WebPage(
          symbol: 'phone_away',
          title: 'There is an app for Android',
          text:
              'It reminds you, has widgets, and protects your records with '
              'your phone\'s own key storage. A browser cannot do that.',
          children: [
            PrimaryButton(
              label: 'Get the Android app',
              icon: AppIcons.download,
              onPressed: () => launchUrl(
                Uri.parse('https://cyclecare.lekhanhr.online/'),
              ),
            ),
            _lookAroundButton,
            TextButton(
              onPressed: _goOn,
              child: const Text('Use the web version anyway'),
            ),
          ],
        );
    }
  }
}

class _Opening extends StatelessWidget {
  const _Opening();

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Colors.transparent,
    body: Center(
      child: SizedBox.square(
        dimension: AppSpacing.xxl,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          semanticsLabel: 'Opening CycleCare',
        ),
      ),
    ),
  );
}
