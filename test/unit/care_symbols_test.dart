import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/education/domain/article.dart';
import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/health/domain/breast_check.dart';
import 'package:cyclecare/features/health/domain/condition_packs.dart';
import 'package:cyclecare/features/health/domain/pain_entry.dart';
import 'package:cyclecare/features/health/domain/premenstrual_checkin.dart';
import 'package:cyclecare/features/health/domain/relief_evidence.dart';
import 'package:cyclecare/features/health/domain/self_checks.dart';
import 'package:cyclecare/features/journal/domain/record_symbols.dart';
import 'package:cyclecare/features/modes/tracking_mode.dart';
import 'package:cyclecare/features/pet/domain/check_in.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/reminders/domain/reminder.dart';
import 'package:cyclecare/features/reminders/reminder_editor.dart';
import 'package:cyclecare/features/self_care/presentation/comfort_cards.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/tracking_options.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('everything Care and Health name by a symbol has one', () {
    final named = <String, Iterable<String?>>{
      'conditions': conditionPacks.map((p) => p.symbol),
      'self checks': selfChecks.map((c) => c.symbol),
      'check-in ratings': CheckInItem.values.map((i) => i.symbol),
      'methods': BirthControlMethod.values.map((m) => m.symbol),
      'reminders': ReminderType.values.map(reminderSymbol),
      'modes': TrackingGoal.values.map((g) => describeTrackingMode(g).symbol),
      'subjects': ArticleCategory.values.map((c) => c.symbol),
      'articles': kArticles.map((a) => a.symbol),
      'comfort': ComfortIdea.values.map((i) => i.symbol),
      'relief evidence': reliefEvidence.map((r) => r.$1),
      'moods': checkInMoods.map(moodSymbol),
      'energy': energyOptions.map(energySymbol),
      'symptoms': checkInSymptoms.map(symptomSymbol),
      'flow': FlowIntensity.values.map(flowSymbol),
      'pain levels': [for (var i = 0; i <= 10; i++) painLevelSymbol(i)],
      'bleeding after birth': [
        for (final amount in BleedingAmount.values)
          if (amount != BleedingAmount.clots) amount.symbol,
      ],
      'pain places': diaryLocationOptions
          .where((p) => p != 'Thighs')
          .map(painPlaceSymbol),
      'relief': reliefOptions
          .where((r) => r != 'TENS machine')
          .map(reliefSymbol),
    };
    for (final MapEntry(key: what, value: symbols) in named.entries) {
      for (final symbol in symbols) {
        expect(appSymbols, contains(symbol), reason: '$what: $symbol');
      }
    }
  });

  test('conditions, reminders and comfort ideas can be told apart', () {
    for (final symbols in [
      conditionPacks.map((p) => p.symbol),
      ReminderType.values.map(reminderSymbol),
      ComfortIdea.values.map((i) => i.symbol),
      CheckInItem.values.map((i) => i.symbol),
    ]) {
      expect(symbols.toSet(), hasLength(symbols.length));
    }
  });

  // https://www.nhs.uk/tests-and-treatments/how-to-check-your-breasts-or-chest/
  test('the breast and chest check covers what the NHS page does', () {
    final how = BreastCheckStep.values.map((s) => s.how).join(' ');
    for (final word in ['collarbone', 'armpit', 'nipple', 'mirror']) {
      expect(how, contains(word));
    }
    final signs = breastCheckSigns.join(' ');
    for (final word in ['lump', 'armpit', 'skin', 'nipple', 'Fluid', 'Pain']) {
      expect(signs, contains(word));
    }
    expect(breastCheckSeeDoctor, contains('GP'));
    expect(breastCheckSeeDoctor, contains('new or unusual'));
  });
}
