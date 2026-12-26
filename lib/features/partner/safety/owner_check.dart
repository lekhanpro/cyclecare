import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/services/security_service.dart';
import '../../../widgets/widgets.dart';
import '../../app/pin_entry.dart';
import '../../settings/application/app_lock_controller.dart';
import '../domain/partner_share_settings.dart';

/// When the lock was last answered here. In memory only.
final _confirmedAtProvider = StateProvider<DateTime?>((_) => null);

/// How long one answer covers several switches changed in a row.
const ownerCheckGrace = Duration(minutes: 2);

/// Asks for the app lock before somebody new can see something, or anybody can
/// see more: whoever holds an unlocked phone could otherwise link their own.
///
/// True at once when the app lock is off. With [recent], an answer from the last
/// [ownerCheckGrace] counts, so that three switches do not ask three times.
Future<bool> confirmOwner(
  BuildContext context,
  WidgetRef ref, {
  bool recent = false,
}) async {
  final security = ref.read(securityServiceProvider);
  bool locked;
  try {
    locked = await security.isLockEnabled;
  } catch (_) {
    locked = true;
  }
  if (!locked) return true;
  if (!context.mounted) return false;
  final now = ref.read(clockProvider);
  final last = ref.read(_confirmedAtProvider);
  if (recent && last != null) {
    final since = now().difference(last);
    if (!since.isNegative && since < ownerCheckGrace) return true;
  }
  var confirmed = false;
  try {
    confirmed =
        await security.lockType == LockType.biometric &&
        await security.canUseBiometric &&
        await security.authenticateWithBiometric();
  } catch (_) {
    // The PIN is asked instead.
  }
  if (!context.mounted) return false;
  if (!confirmed) {
    confirmed =
        await showAppSheet<bool>(
          context: context,
          child: Builder(
            builder: (sheet) => CurrentPinEntry(
              title: 'Enter your PIN',
              message: 'Before more is shared',
              security: security,
              check: security.checkPin,
              onAccepted: () => Navigator.of(sheet).pop(true),
            ),
          ),
        ) ??
        false;
  }
  if (confirmed && context.mounted) {
    ref.read(_confirmedAtProvider.notifier).state = now();
  }
  return confirmed;
}

/// Whether [next] lets a partner see anything that [now] does not.
bool sharesMore(PartnerShareSettings now, PartnerShareSettings next) =>
    next.categories.difference(now.categories).isNotEmpty ||
    (next.categories.contains(PartnerCategory.history) &&
        next.historyWindow.index > now.historyWindow.index);
