import 'dart:typed_data';

import 'package:cyclecare/core/storage/store_io.dart';
import 'package:cyclecare/core/storage/store_key_vault.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// Thrown where the app is killed.
class Killed implements Exception {}

/// Counts every operation that leaves the process, and stops the app before
/// or half way through the chosen one. Nothing works after that.
class KillSwitch {
  KillSwitch([this.killAt = -1]);

  int killAt;
  int steps = 0;
  bool dead = false;

  /// True when this step is the one to die in.
  bool step() {
    if (dead) throw Killed();
    if (steps++ == killAt) {
      dead = true;
      return true;
    }
    return false;
  }

  void check() {
    if (step()) throw Killed();
  }
}

class KillableIo extends StoreIo {
  KillableIo(this.kill);

  final KillSwitch kill;

  @override
  Future<Uint8List> read(String path) {
    kill.check();
    return super.read(path);
  }

  @override
  Future<void> write(String path, Uint8List bytes) async {
    if (kill.step()) {
      // The realistic worst case: part of the file reached the disk.
      await super.write(path, bytes.sublist(0, bytes.length ~/ 2));
      throw Killed();
    }
    await super.write(path, bytes);
  }

  @override
  Future<void> rename(String from, String to) {
    kill.check();
    return super.rename(from, to);
  }

  @override
  Future<void> delete(String path) {
    kill.check();
    return super.delete(path);
  }
}

class FakeVault implements StoreKeyVault {
  FakeVault({this.value, KillSwitch? kill}) : kill = kill ?? KillSwitch();

  String? value;
  KillSwitch kill;
  bool broken = false;

  /// A keystore that says it saved and did not.
  bool forgets = false;

  @override
  Future<String?> read() async {
    kill.check();
    if (broken) throw StateError('keystore');
    return value;
  }

  @override
  Future<void> write(String next) async {
    kill.check();
    if (broken) throw StateError('keystore');
    if (!forgets) value = next;
  }

  @override
  Future<void> delete() async => value = null;
}

/// The plain store of earlier versions, deleting one key at a time so an
/// interruption can leave part of it behind.
class PlainStore extends InMemorySharedPreferencesStore {
  PlainStore(this.data, {KillSwitch? kill})
      : kill = kill ?? KillSwitch(),
        super.withData(const {});

  final Map<String, Object> data;
  KillSwitch kill;

  @override
  Future<Map<String, Object>> getAll() async {
    kill.check();
    return {...data};
  }

  @override
  Future<bool> clear() async {
    for (final key in data.keys.toList()) {
      kill.check();
      data.remove(key);
    }
    return true;
  }
}
