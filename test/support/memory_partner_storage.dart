import 'package:cyclecare/features/partner/data/partner_storage.dart';

/// One simulated phone's storage. Two of these are two phones.
class MemoryPartnerStorage implements PartnerStorage {
  final values = <String, String>{};
  final secrets = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
  @override
  Future<String?> readSecret(String key) async => secrets[key];
  @override
  Future<void> writeSecret(String key, String value) async =>
      secrets[key] = value;
  @override
  Future<void> deleteSecret(String key) async => secrets.remove(key);
}
