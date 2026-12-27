import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/log_symbols.g.dart';

// The pictures of things already recorded, by the word they were stored under.
// A word somebody added themselves has none.

String? moodSymbol(String mood) => logSymbols['mood|$mood'];

String? energySymbol(String energy) => logSymbols['energy|$energy'];

String? flowSymbol(FlowIntensity flow) => logSymbols['flow|${flow.label}'];

String? symptomSymbol(String symptom) =>
    logSymbols['symptomsBody|$symptom'] ??
    logSymbols['symptomsDigestion|$symptom'] ??
    logSymbols['symptomsRest|$symptom'] ??
    logSymbols['symptomsSkin|$symptom'];
