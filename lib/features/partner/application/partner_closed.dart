import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../stages/application/first_period_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';

/// Why there is no partner page, no code and nothing for two on this phone.
enum PartnerClosed { firstPeriods, under18 }

/// Null when partner features are open.
///
/// More than one in five girls of 15 to 19 who have had a partner have met
/// violence from one (WHO), and a teenager is easier to push into sharing. So
/// the feature is absent for them, not explained away.
PartnerClosed? partnerClosedFor({
  required bool firstPeriods,
  required int? birthYear,
  required DateTime today,
}) => firstPeriods
    ? PartnerClosed.firstPeriods
    : birthYear != null && today.year - birthYear < 18
    ? PartnerClosed.under18
    : null;

/// Null also while records are loading; `partnerPolicyProvider` is null then, so
/// nothing is sent in the meantime.
final partnerClosedProvider = Provider<PartnerClosed?>(
  (ref) => partnerClosedFor(
    firstPeriods: ref.watch(firstPeriodModeOnProvider),
    birthYear: ref.watch(
      cycleTrackerControllerProvider.select(
        (s) => s.valueOrNull?.preferences.profileBirthYear,
      ),
    ),
    today: ref.watch(todayProvider),
  ),
);
