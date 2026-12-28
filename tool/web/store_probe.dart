// The web store on its own, for tool/web/store_check.mjs to press from
// outside: the real classes, no app. Never shipped.
//   flutter build web --release -t tool/web/store_probe.dart -o build/web-probe
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:cyclecare/core/services/secret_hasher.dart';
import 'package:cyclecare/core/storage/device_secrets.dart';
import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/web/open_web_host.dart';
import 'package:cyclecare/core/storage/web/web_records.dart';
import 'package:cyclecare/core/storage/web/web_vault.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

late WebRecords records;

String _name(WebOpening opening) => switch (opening) {
  WebReady(:final brandNew) => brandNew ? 'new' : 'ready',
  WebCannot() => 'cannot',
  WebElsewhere() => 'elsewhere',
  WebAtGate(:final gate, :final hasRecords) =>
    'gate ${gate.name}${hasRecords ? ' with records' : ''}',
  WebLocked() => 'locked',
  WebBlocked(:final problem) =>
    'blocked ${problem.problem.name} ${problem.damaged}/${problem.readable}',
};

Future<Object?> _run(String what, Map<String, Object?> args) async {
  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();
  final key = args['key'] as String? ?? '';
  final value = args['value'] as String? ?? '';
  switch (what) {
    case 'place':
      final place = records.host.place;
      return {
        'device': place.device.name,
        'installed': place.installed,
        'safari': place.safari,
        'canKeep': place.canKeep,
      };
    case 'start':
      return _name(
        await records.start(
          pastGate: args['pastGate'] != false,
          takeOver: args['takeOver'] == true,
        ),
      );
    case 'phrase':
      final opening = await records.openWithPhrase(value);
      return opening == null ? 'wrong' : _name(opening);
    case 'passkey':
      return _name(await records.openWithPasskey());
    case 'set':
      return (await prefs()).setString(key, value);
    case 'get':
      return (await prefs()).getString(key);
    case 'all':
      final p = await prefs();
      return {for (final key in p.getKeys()) key: p.get(key)};
    case 'secret':
      await deviceSecrets.write(key: key, value: value);
      return true;
    case 'readSecret':
      return deviceSecrets.read(key: key);
    case 'protect':
      await records.protect(
        value,
        passkey: args['passkey'] == true
            ? await records.vault.newPasskey()
            : null,
      );
      return true;
    case 'addPasskey':
      await records.vault.addPasskey(await records.vault.newPasskey());
      return true;
    case 'passkeyAvailable':
      return records.vault.passkeys.available;
    case 'unprotect':
      await records.vault.unprotect();
      return true;
    case 'openWithoutDamaged':
      return await records.store.openWithoutDamaged() is StoreOpened;
    case 'startFresh':
      return await records.startFresh() is StoreOpened;
    case 'healed':
      return records.store.healed;
    case 'erase':
      return records.erase();
    case 'askPromise':
      return [await records.host.promised(), await records.host.askPromise()];
    case 'hashPin':
      final watch = Stopwatch()..start();
      final hash = await const PinHasher().hash('482915');
      final hashed = watch.elapsedMilliseconds;
      final right = await const PinHasher().verify('482915', hash);
      watch
        ..reset()
        ..start();
      await deriveArgon2id(
        'three words here',
        List.filled(16, 7),
        cost: WebVault.standardPhraseCost,
      );
      return {
        'pin ms': hashed,
        'verified': right,
        'passphrase ms': watch.elapsedMilliseconds,
      };
  }
  throw ArgumentError(what);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  records = WebRecords(openWebHost()!)..install();
  records.lost.listen((_) => globalContext['ccLost'] = true.toJS);
  globalContext['cc'] = ((String what, String args) => () async {
    try {
      final result = await _run(
        what,
        jsonDecode(args) as Map<String, Object?>,
      );
      return jsonEncode({'ok': result}).toJS;
    } catch (error) {
      return jsonEncode({'error': '$error'}).toJS;
    }
  }().toJS).toJS;
}
