import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pregnancy/data/json_record_store.dart';
import '../domain/antenatal_schedules.dart';

/// The schedule someone chose and the lines they ticked.
class AntenatalChoices {
  const AntenatalChoices({this.region, this.done = const {}});

  /// Null until chosen. Nothing is guessed from the phone's locale.
  final AntenatalRegion? region;
  final Set<String> done;

  bool isDone(String id) => done.contains(id);

  Map<String, Object?> toJson() => {
    if (region != null) 'region': region!.name,
    'done': [...done]..sort(),
  };

  factory AntenatalChoices.fromJson(Map<String, Object?> json) {
    final raw = json['done'];
    return AntenatalChoices(
      region: AntenatalRegion.fromName(json['region']),
      done: {
        if (raw is List)
          for (final id in raw)
            if (id is String) id,
      },
    );
  }
}

final antenatalChoicesProvider =
    AsyncNotifierProvider<AntenatalChoicesNotifier, AntenatalChoices>(
      AntenatalChoicesNotifier.new,
    );

class AntenatalChoicesNotifier extends AsyncNotifier<AntenatalChoices> {
  static const storageKey = 'cc.stages.antenatal.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  Future<AntenatalChoices> build() async =>
      AntenatalChoices.fromJson((await _store.read()).data);

  Future<void> setRegion(AntenatalRegion region) async {
    final now = await future;
    await _save(AntenatalChoices(region: region, done: now.done));
  }

  Future<void> toggle(String id) async {
    final now = await future;
    final done = {...now.done};
    if (!done.remove(id)) done.add(id);
    await _save(AntenatalChoices(region: now.region, done: done));
  }

  /// A new pregnancy starts with nothing ticked; the schedule stays chosen.
  Future<void> clearTicks() async {
    final now = await future;
    await _save(AntenatalChoices(region: now.region));
  }

  Future<void> _save(AntenatalChoices next) async {
    await _store.write(next.toJson());
    state = AsyncData(next);
  }
}
