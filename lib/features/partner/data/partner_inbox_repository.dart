import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../domain/partner_share_code.dart';
import 'partner_storage.dart';

class LocalPartnerUpdate {
  const LocalPartnerUpdate({
    required this.id,
    required this.snapshots,
    required this.receivedAt,
  });
  final String id;

  /// Newest first. Versions before 3.0 kept older ones too.
  final List<PartnerSnapshot> snapshots;
  final DateTime receivedAt;
  PartnerSnapshot get latest => snapshots.first;
  Map<String, dynamic> toJson() => {
    'id': id,
    'snapshots': snapshots.map((s) => s.toJson()).toList(),
    'received_at': receivedAt.toIso8601String(),
  };
  factory LocalPartnerUpdate.fromJson(Map<String, dynamic> j) =>
      LocalPartnerUpdate(
        id: j['id'] as String,
        snapshots: (j['snapshots'] as List)
            .map(
              (s) =>
                  PartnerSnapshot.fromJson((s as Map).cast<String, dynamic>()),
            )
            .toList(),
        receivedAt: DateTime.parse(j['received_at'] as String),
      );
}

class PartnerInboxRepository {
  static const key = PartnerKeys.inbox;
  Future<List<LocalPartnerUpdate>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return [];
    final items = <LocalPartnerUpdate>[];
    for (final j in jsonDecode(raw) as List) {
      try {
        items.add(
          LocalPartnerUpdate.fromJson((j as Map).cast<String, dynamic>()),
        );
      } catch (_) {
        // One unreadable update must not hide the others.
      }
    }
    return items;
  }

  Future<void> _save(List<LocalPartnerUpdate> items) async {
    if (!await (await SharedPreferences.getInstance()).setString(
      key,
      jsonEncode(items.map((i) => i.toJson()).toList()),
    )) {
      throw StateError('Could not save received updates');
    }
  }

  /// Keeps the snapshot in [code] on this phone and returns its dashboard. A
  /// newer one from the same name takes the place of the older one.
  Future<String> receive(String code, {DateTime? now}) async {
    final snapshot = decodeShareCode(code, now: now);
    final items = await load();
    final name = snapshot.ownerName;
    final index = name == null
        ? -1
        : items.indexWhere((i) => i.latest.ownerName == name);
    final update = LocalPartnerUpdate(
      id: index < 0 ? const Uuid().v4() : items[index].id,
      snapshots: [snapshot],
      receivedAt: now ?? DateTime.now(),
    );
    if (index >= 0) {
      final kept = items.removeAt(index);
      if (kept.latest.createdAt.isAfter(snapshot.createdAt)) {
        items.insert(0, kept);
        await _save(items);
        return kept.id;
      }
    }
    await _save([update, ...items]);
    return update.id;
  }

  Future<void> remove(String id) async =>
      _save((await load()).where((i) => i.id != id).toList());
}
