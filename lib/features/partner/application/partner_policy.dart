import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../pregnancy/pregnancy_screen.dart' show pregnancyProvider;
import '../../stages/application/first_period_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/partner_share_code.dart';
import '../domain/partner_share_settings.dart';
import '../domain/partner_snapshot_builder.dart';
import 'partner_closed.dart';
import 'partner_share_settings_controller.dart';
import 'partner_sharing_controller.dart';

/// The estimate policy, or null until everything it depends on has loaded.
///
/// `estimatePolicyProvider` answers "cycling" while pregnancy data is still
/// being read, and so it does for first period mode and predictions that are
/// off. That is harmless on a screen for a moment, but sending it to another
/// phone would not be.
final partnerPolicyProvider = Provider<EstimatePolicy?>((ref) {
  final ready =
      ref.watch(cycleTrackerControllerProvider).hasValue &&
      ref.watch(postpartumProvider).hasValue &&
      ref.watch(pregnancyProvider).hasValue &&
      ref.watch(birthControlProvider).hasValue &&
      ref.watch(firstPeriodModeProvider).hasValue &&
      ref.watch(appSettingsProvider).hasValue;
  return ready ? ref.watch(estimatePolicyProvider) : null;
});

/// What this phone would send right now.
sealed class PartnerOutgoing {
  const PartnerOutgoing();
}

/// Still loading. Neither send nor withdraw.
class OutgoingUnknown extends PartnerOutgoing {
  const OutgoingUnknown();
}

/// Nothing may be on the server: paused, held, or nothing chosen.
class OutgoingNothing extends PartnerOutgoing {
  const OutgoingNothing();
}

class OutgoingSnapshot extends PartnerOutgoing {
  const OutgoingSnapshot(this.snapshot);
  final PartnerSnapshot snapshot;
}

/// True when life has changed since the owner agreed to share, so sharing is
/// waiting for them, or partner sharing is closed on this phone. False while that
/// is not known yet.
final partnerHeldProvider = Provider<bool>((ref) {
  final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
  final policy = ref.watch(partnerPolicyProvider);
  return settings != null &&
      policy != null &&
      settings.isSetUp &&
      (ref.watch(partnerClosedProvider) != null || settings.heldFor(policy));
});

final partnerOutgoingProvider = Provider<PartnerOutgoing>((ref) {
  final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
  if (settings == null) return const OutgoingUnknown();
  // A pause needs no other data to be obeyed.
  if (!settings.isSharing) return const OutgoingNothing();
  final policy = ref.watch(partnerPolicyProvider);
  if (policy == null) return const OutgoingUnknown();
  if (ref.watch(partnerHeldProvider)) return const OutgoingNothing();
  final snapshot = _snapshot(
    ref,
    settings,
    policy,
    lifetime: liveSnapshotLifetime,
  );
  return snapshot == null
      ? const OutgoingUnknown()
      : OutgoingSnapshot(snapshot);
});

/// The snapshot `settings` would produce, whether or not sharing is on. The
/// choose screen previews unsaved choices with it.
final partnerPreviewProvider = Provider.autoDispose
    .family<PartnerSnapshot?, PartnerShareSettings>((ref, settings) {
      final policy = ref.watch(partnerPolicyProvider);
      if (policy == null || ref.watch(partnerClosedProvider) != null) {
        return null;
      }
      return _snapshot(ref, settings, policy, lifetime: shareCodeLifetime);
    });

/// The snapshot a one-off code would carry, or null when nothing may be sent.
final ownerSnapshotProvider = Provider.autoDispose<PartnerSnapshot?>((ref) {
  final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
  final policy = ref.watch(partnerPolicyProvider);
  if (settings == null || policy == null) return null;
  if (!settings.isSharing || ref.watch(partnerHeldProvider)) return null;
  return _snapshot(ref, settings, policy, lifetime: shareCodeLifetime);
});

/// Whether to ask the owner if what a linked partner sees is still right.
/// Shown inside the app only: a notification could be read by that partner.
final partnerReviewDueProvider = Provider<bool>((ref) {
  final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
  // A new day may be the day to ask.
  ref.watch(todayProvider);
  return settings != null &&
      settings.reviewDueAt(ref.read(clockProvider)()) &&
      !ref.watch(partnerHeldProvider);
});

/// Null while records are loading.
PartnerSnapshot? _snapshot(
  Ref ref,
  PartnerShareSettings settings,
  EstimatePolicy policy, {
  required Duration lifetime,
}) {
  final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (data == null) return null;
  // A new day must be sent as a new day, even if the app was never closed.
  final today = ref.watch(todayProvider);
  return buildPartnerSnapshot(
    prediction: data.prediction,
    todayLog: data.logFor(today),
    options: PartnerSharingOptions.fromSettings(settings),
    ownerName: settings.shares(PartnerCategory.name)
        ? data.preferences.profileName
        : '',
    now: ref.read(clockProvider)(),
    policy: policy,
    periods: data.periods,
    historyWindow: settings.historyWindow,
    lifetime: lifetime,
  );
}
