import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'device_secrets.dart';

/// Holds the store's key. On Android the value is wrapped by a key that lives
/// in the Android Keystore; on iOS it is a Keychain item that stays on this
/// device.
abstract interface class StoreKeyVault {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureStoreKeyVault implements StoreKeyVault {
  const SecureStoreKeyVault([this._storage = deviceSecrets]);

  static const String storageKey = 'cc.store.key.v1';

  final FlutterSecureStorage _storage;

  static const _ios = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  @override
  Future<String?> read() => _storage.read(key: storageKey, iOptions: _ios);

  @override
  Future<void> write(String value) =>
      _storage.write(key: storageKey, value: value, iOptions: _ios);

  @override
  Future<void> delete() => _storage.delete(key: storageKey, iOptions: _ios);
}
