import 'logging_catalog.dart';
import 'tracking_options.dart';

// What of a day's moods and symptoms may leave the phone at all. Partner sharing
// and the assistant both ask here, so what one keeps back the other does too.

/// Moods that never leave the phone. They are about sex.
const Set<String> neverSharedMoods = {'Sexy', 'Horny'};

/// Symptoms that never leave the phone. They are about sex or intimate parts,
/// give ovulation away, tell of bleeding outside a period (which can mean new
/// contraception or a pregnancy), or name weight, which we say is never shared.
const Set<String> neverSharedSymptoms = {
  'Vaginal dryness',
  'Vaginal irritation',
  'Ovulation pain',
  'Breast texture changes',
  'Bleeding',
  'Spotting',
  'Weight gain',
};

/// Only moods the app offers. A word from an import could say anything.
bool mayLeavePhoneMood(String mood) {
  final known = canonicalOption('mood', mood);
  return catalogueMoodOptions.contains(known) &&
      !neverSharedMoods.contains(known);
}

/// Nor the person's own tags, which are private like notes.
bool mayLeavePhoneSymptom(String symptom) =>
    !isCustomTag(symptom) &&
    !neverSharedSymptoms.contains(canonicalOption('symptoms', symptom));
