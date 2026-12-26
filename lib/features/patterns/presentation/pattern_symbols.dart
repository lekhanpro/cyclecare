import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/log_symbols.g.dart';
import '../../tracking/domain/logging_catalog_groups.dart' show symptomPick;
import '../domain/pattern_items.dart';

/// The `AppSymbol` name of [item], or null for words a person added.
String? patternSymbol(PatternItem item) {
  final key = item.symbol;
  if (key == null) return null;
  if (key.startsWith('=')) return key.substring(1);
  return logSymbols[key];
}

/// The picture of a symptom label, or null for a tag the person wrote.
String? symptomSymbol(String label) {
  final pick = symptomPick(label);
  return pick == null ? null : logSymbols['${pick.field.id}|$label'];
}

String? moodSymbol(String label) => logSymbols['mood|$label'];

String? flowSymbol(FlowIntensity flow) => logSymbols['flow|${flow.label}'];

String? painSymbol(int level) => logSymbols['painLevel|$level'];
