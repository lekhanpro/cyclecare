// The deprecated names are the point of this file, see below.
// ignore_for_file: deprecated_member_use
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The one way this app reaches the phone's secure storage: the key to the
/// encrypted records, the PIN, partner links and the assistant's key.
///
/// All of them share one file and one wrapping key on Android, so all of them
/// must use the same options.
///
/// Every install up to 3.3 holds its secrets in the formats named here. Newer
/// versions of the package want to convert them on the first start. Tested on
/// 27 December 2026 with 10.3.4 and `migrateWithBackup`: when the phone stops
/// the app in the middle of that, the next start reports success, but the key
/// to the records is lost. So nothing is converted: the old formats stay, and
/// are still wrapped by the Android Keystore.
///
/// * `resetOnError` stays off. The package turns it on by default, and then a
///   passing keystore error deletes every secret and every record with it.
/// * `migrateWithBackup` only keeps the package from looking for a store that
///   this app never used.
///
/// Version 11 cannot read these formats. Moving there needs our own copy step
/// that leaves the old values in place until the new ones were read back.
const FlutterSecureStorage deviceSecrets = FlutterSecureStorage(
  aOptions: AndroidOptions(
    keyCipherAlgorithm: KeyCipherAlgorithm.RSA_ECB_PKCS1Padding,
    storageCipherAlgorithm: StorageCipherAlgorithm.AES_CBC_PKCS7Padding,
    migrateOnAlgorithmChange: false,
    migrateWithBackup: true,
    resetOnError: false,
  ),
);
