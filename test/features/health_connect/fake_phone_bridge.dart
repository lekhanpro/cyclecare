import 'package:cyclecare/features/health_connect/data/health_connect_bridge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_export.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';

const ownPackage = 'com.lekhanpro.cyclecare.debug';

/// A Health Connect in memory, with a log of changes like the real one.
class FakePhoneBridge implements PhoneBridge {
  PhoneAccess accessState = PhoneAccess.ready;
  Set<String> allowed = {};

  /// What the person answers when asked.
  bool grants = true;
  final asked = <Set<String>>[];
  int calls = 0;
  PhoneProblem? broken;
  bool tokensExpire = false;

  /// Reset, so it refuses tokens from before.
  bool tokensUnknown = false;

  final Map<String, PhoneRecord> records = {};
  final Map<String, PhoneSteps> stepsByDay = {};
  final Map<String, PhoneEntry> written = {};
  final removedAll = <PhoneWrite>[];
  final List<(PhoneType, String, PhoneRecord?)> _log = [];

  void put(PhoneRecord record) {
    records[record.id] = record;
    _log.add((record.kind.type, record.id, record));
  }

  void delete(String id) {
    final record = records.remove(id)!;
    _log.add((record.kind.type, id, null));
  }

  /// Everything the person can take back at any time.
  void revoke(PhoneType type) => allowed.remove(type.permission);

  void _check(String permission) {
    calls++;
    if (broken case final problem?) throw PhoneException(problem);
    if (!allowed.contains(permission)) {
      throw const PhoneException(PhoneProblem.permission);
    }
  }

  @override
  Future<PhoneAccess> access() async {
    calls++;
    return accessState;
  }

  @override
  Future<String> package() async => ownPackage;

  @override
  Future<Set<String>> granted() async {
    calls++;
    if (broken case final problem?) throw PhoneException(problem);
    return {...allowed};
  }

  @override
  Future<Set<String>> request(Set<String> permissions) async {
    asked.add(permissions);
    if (grants) allowed.addAll(permissions);
    return {...allowed};
  }

  @override
  Future<PhoneChanges> read(PhoneType type, DateTime since) async {
    _check(type.permission);
    return PhoneChanges(
      token: '${_log.length}',
      upserted: [
        for (final record in records.values)
          if (record.kind.type == type &&
              record.start >= since.millisecondsSinceEpoch)
            record,
      ],
    );
  }

  @override
  Future<PhoneChanges> changes(PhoneType type, String token) async {
    _check(type.permission);
    if (tokensUnknown) {
      throw const PhoneException(PhoneProblem.unavailable);
    }
    if (tokensExpire) {
      return const PhoneChanges(token: '', expired: true);
    }
    final since = [
      for (final change in _log.skip(int.parse(token)))
        if (change.$1 == type) change,
    ];
    return PhoneChanges(
      token: '${_log.length}',
      upserted: [for (final (_, _, record) in since) ?record],
      deleted: [
        for (final (_, id, record) in since)
          if (record == null) id,
      ],
    );
  }

  @override
  Future<Map<String, PhoneSteps>> steps(DateTime from, DateTime to) async {
    _check(PhoneType.steps.permission);
    return {
      for (final MapEntry(:key, :value) in stepsByDay.entries)
        if (key.compareTo(dayKey(from)) >= 0 && key.compareTo(dayKey(to)) <= 0)
          key: value,
    };
  }

  @override
  Future<void> write(List<PhoneEntry> entries, int version) async {
    for (final entry in entries) {
      _check(writeOfKind(entry.kind)!.permission);
      written[entry.id] = entry;
      // As the real one does, our own record comes back as a change.
      put(
        PhoneRecord(
          id: 'uid-${entry.id}',
          kind: entry.kind,
          start: entry.start.millisecondsSinceEpoch,
          end: entry.end?.millisecondsSinceEpoch,
          value: entry.value,
          package: ownPackage,
          clientId: entry.id,
        ),
      );
    }
  }

  @override
  Future<void> remove(PhoneKind kind, List<String> ids) async {
    _check(writeOfKind(kind)!.permission);
    for (final id in ids) {
      written.remove(id);
      delete('uid-$id');
    }
  }

  @override
  Future<void> removeAll(PhoneWrite type) async {
    _check(type.permission);
    removedAll.add(type);
    for (final id in [...written.keys]) {
      if (writeOfKind(kindOfEntry(id)!) != type) continue;
      written.remove(id);
      delete('uid-$id');
    }
  }

  @override
  Future<void> open() async {}
}
