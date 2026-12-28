import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/platform/platform_parts.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../app/web/web_version_row.dart';
import '../../tour/contextual_tips.dart';
import '../app_version.dart';
import 'settings_rows.dart';

const String privacyPolicyUrl = 'https://cyclecare.lekhanhr.online/privacy/';
const String termsUrl = 'https://cyclecare.lekhanhr.online/terms/';
const String supportUrl = 'https://cyclecare.lekhanhr.online/support/';

/// Required wording: Google Play Health Content and Services policy, for an
/// app that is not a regulated medical device.
/// https://support.google.com/googleplay/android-developer/answer/16679511
const String medicalDisclaimer =
    'CycleCare is not a medical device and does not diagnose, treat, cure, or '
    'prevent any medical condition.';

/// Opens a page in the browser. Replaced in tests.
final openLinkProvider = Provider<Future<bool> Function(Uri)>(
  (_) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

class AboutSettingsPage extends ConsumerWidget {
  const AboutSettingsPage({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, String url) async {
    var opened = false;
    try {
      opened = await ref.read(openLinkProvider)(Uri.parse(url));
    } catch (_) {
      // No browser: the address is shown instead.
    }
    if (!opened && context.mounted) {
      showAppToast(context, message: 'Open $url', kind: ToastKind.info);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GlassPageScaffold(
      title: 'About and help',
      children: [
        SettingsGroup(
          children: [
            SettingsNavRow(
              icon: AppIcons.help,
              title: 'Get support',
              opens: false,
              subtitle: 'Answers and how to reach us',
              onTap: () => _open(context, ref, supportUrl),
            ),
            SettingsNavRow(
              icon: AppIcons.explore,
              title: 'Look around',
              subtitle: 'An optional walk through the main screens',
              onTap: () => context.push(AppRoutes.tour),
            ),
            SettingsNavRow(
              icon: AppIcons.bulb,
              title: 'Show tips again',
              opens: false,
              subtitle: 'One short tip when you first open a screen',
              onTap: () async {
                final done = await saveSetting(
                  context,
                  ref.read(contextualTipsProvider.notifier).restart,
                );
                if (done && context.mounted) {
                  showAppToast(context, message: 'Tips will show again');
                }
              },
            ),
          ],
        ),
        const SectionGap(),
        SettingsGroup(
          children: [
            const SettingsValueRow(
              icon: AppIcons.info,
              title: 'Version',
              value: appVersion,
            ),
            if (isWebApp) const WebVersionRow(),
            SettingsNavRow(
              icon: AppIcons.shield,
              title: 'Privacy policy',
              opens: false,
              hint: 'Opens in your browser',
              onTap: () => _open(context, ref, privacyPolicyUrl),
            ),
            SettingsNavRow(
              icon: AppIcons.gavel,
              title: 'Terms',
              opens: false,
              hint: 'Opens in your browser',
              onTap: () => _open(context, ref, termsUrl),
            ),
            SettingsNavRow(
              icon: AppIcons.description,
              title: 'Open-source licences',
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'CycleCare',
                applicationVersion: appVersion,
              ),
            ),
          ],
        ),
        const SectionGap(),
        const InfoBanner(
          icon: AppIcons.medicalInfo,
          tone: AppColors.info,
          title: 'Medical disclaimer',
          message:
              '$medicalDisclaimer\n\n'
              'Estimates come from what you log and can be wrong. Do not use '
              'them as contraception. If something worries you, talk to a '
              'health professional.',
        ),
      ],
    );
  }
}
