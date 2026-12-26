import '../../tracking/domain/life_stage.dart';

/// True while nothing about cycles may be shown: in pregnancy, and after a
/// pregnancy ends (a birth or a loss) until a period is recorded again.
/// Predictions the person turned off are not a reason: past records are
/// still theirs to look at.
bool cyclesAreQuiet(EstimatePolicy policy) =>
    policy.pause == EstimatePause.pregnancy ||
    policy.pause == EstimatePause.postpartum;
