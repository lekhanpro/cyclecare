import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';

enum FlushSeverity {
  mild('Mild'),
  moderate('Moderate'),
  strong('Strong');

  const FlushSeverity(this.label);
  final String label;
}

class HotFlush {
  const HotFlush({required this.id, required this.at, required this.severity});

  final String id;
  final DateTime at;
  final FlushSeverity severity;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'severity': severity.name,
  };

  static HotFlush? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final at = readDate(json['at']);
    final severity = FlushSeverity.values
        .where((s) => s.name == json['severity'])
        .firstOrNull;
    if (id is! String || at == null || severity == null) return null;
    return HotFlush(id: id, at: at, severity: severity);
  }
}

final hotFlushesProvider =
    AsyncNotifierProvider<HotFlushNotifier, List<HotFlush>>(
      HotFlushNotifier.new,
    );

/// Hot flushes, one tap each. Newest first.
class HotFlushNotifier extends AsyncNotifier<List<HotFlush>> {
  static const storageKey = 'cc.peri.flushes.v1';
  static const _store = JsonRecordStore(storageKey);

  /// About two years at several a day.
  static const _maxEntries = 5000;

  @override
  Future<List<HotFlush>> build() async =>
      [...readRows((await _store.read()).data['flushes'], HotFlush.fromJson)]
        ..sort((a, b) => b.at.compareTo(a.at));

  Future<HotFlush> add(FlushSeverity severity) async {
    final flush = HotFlush(
      id: newRecordId('hf'),
      at: ref.read(clockProvider)(),
      severity: severity,
    );
    await _save([flush, ...await future].take(_maxEntries).toList());
    return flush;
  }

  Future<void> remove(String id) async => _save([
    for (final f in await future)
      if (f.id != id) f,
  ]);

  Future<void> _save(List<HotFlush> next) async {
    await _store.write({
      'flushes': [for (final f in next) f.toJson()],
    });
    state = AsyncData(next);
  }
}

/// Count per day for the [days] days ending on [today], oldest first.
List<int> flushesPerDay(List<HotFlush> flushes, DateTime today, int days) {
  final counts = List.filled(days, 0);
  for (final f in flushes) {
    final ago = calendarDaysBetween(f.at, today);
    if (ago >= 0 && ago < days) counts[days - 1 - ago]++;
  }
  return counts;
}
