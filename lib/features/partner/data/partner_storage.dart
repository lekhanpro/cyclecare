import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/device_secrets.dart';
import '../domain/partner_share_settings.dart' show LegacyPartnerKeys;

/// Every key partner sharing keeps on this phone, for backup and erase.
///
/// None of these belongs in a backup: a restored link would share one identity
/// between two phones. Settings ([backedUp]) are the exception.
abstract final class PartnerKeys {
  static const shareSettings = 'cc.partner.share_settings.v2';
  static const startAsPartner = 'cc.partner.start_as_partner';
  static const links = 'cc.partner.links.v1';
  static const pending = 'cc.partner.pending.v1';
  static const reminder = 'cc.partner.reminder.v1';
  static const inbox = 'cc.partner.inbox.v1';

  /// What a partner wrote down about the other by asking.
  static const aboutNotes = 'cc.partner.about_notes.v1';

  /// Whoever chose "Just look around": the dashboard opens without a code.
  static const lookAround = 'cc.partner.look_around.v1';

  /// Connections for which it is settled what Together may show.
  static const togetherSettled = 'cc.partner.together_settled.v1';

  /// What two people wrote to each other in the shared space, per link. Half of
  /// it belongs to somebody else, so it is never in a backup.
  static const space = 'cc.partner.space.v1';

  /// Secure storage.
  static const session = 'cc.partner.session.v2';
  static const secrets = 'cc.partner.secrets.v1';

  /// Only the anonymous identity whose server data still has to be deleted
  /// after an erase that happened offline. No health data.
  static const eraseLater = 'cc.partner.erase_later.v1';

  static const backedUp = [shareSettings, startAsPartner];

  /// Left by 2.x. Removed on sight: the server they point to is not used.
  static const legacyPreferences = [
    'cc.partner.server.v1',
    'cc.partner.remote_cache.v1',
    'cc.partner.uploads_paused.v1',
    'cyclecare.partner.saved_codes',
  ];
  static const legacySecrets = ['cc.partner.session.v1'];

  static const preferences = [
    shareSettings,
    startAsPartner,
    links,
    pending,
    reminder,
    inbox,
    aboutNotes,
    lookAround,
    togetherSettled,
    space,
    ...legacyPreferences,
    // Left in place by the move to v2. If they stayed behind after an erase,
    // they would be read as consent again.
    ...LegacyPartnerKeys.all,
  ];
  static const secure = [session, secrets, ...legacySecrets];
}

/// Where the partner feature keeps things. Two of these in one process are two
/// phones, which is how the end-to-end test works.
abstract interface class PartnerStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  Future<String?> readSecret(String key);
  Future<void> writeSecret(String key, String value);
  Future<void> deleteSecret(String key);
}

class DevicePartnerStorage implements PartnerStorage {
  const DevicePartnerStorage([this._secure = deviceSecrets]);
  final FlutterSecureStorage _secure;

  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String value) async {
    if (!await (await SharedPreferences.getInstance()).setString(key, value)) {
      throw StateError('Could not save $key');
    }
  }

  @override
  Future<void> delete(String key) async =>
      (await SharedPreferences.getInstance()).remove(key);

  @override
  Future<String?> readSecret(String key) => _secure.read(key: key);

  @override
  Future<void> writeSecret(String key, String value) =>
      _secure.write(key: key, value: value);

  @override
  Future<void> deleteSecret(String key) => _secure.delete(key: key);
}
