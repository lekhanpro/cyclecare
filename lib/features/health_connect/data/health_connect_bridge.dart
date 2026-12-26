import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/phone_export.dart';
import '../domain/phone_record.dart';

enum PhoneAccess {
  /// Android 8 or older, a work profile, or not Android. The feature hides.
  unsupported,

  /// Android 9 to 13 without the Health Connect app, or with an old one.
  needsApp,
  ready,
}

enum PhoneProblem {
  /// A permission was taken back.
  permission,

  /// Health Connect did not answer.
  unavailable,
}

class PhoneException implements Exception {
  const PhoneException(this.problem);
  final PhoneProblem problem;

  @override
  String toString() => 'PhoneException: ${problem.name}';
}

/// What changed since a token was made.
class PhoneChanges {
  const PhoneChanges({
    this.upserted = const [],
    this.deleted = const [],
    required this.token,
    this.expired = false,
  });

  final List<PhoneRecord> upserted;
  final List<String> deleted;
  final String token;

  /// The token is older than Health Connect remembers (30 days). Everything has
  /// to be read again.
  final bool expired;
}

/// Health Connect on this phone. [ChannelPhoneBridge] is the real one.
abstract class PhoneBridge {
  Future<PhoneAccess> access();

  /// This app, as records name it.
  Future<String> package();
  Future<Set<String>> granted();

  /// Asks for [permissions] and answers with everything that is granted.
  Future<Set<String>> request(Set<String> permissions);

  /// Everything of [type] from [since] on, with a token for what comes after.
  Future<PhoneChanges> read(PhoneType type, DateTime since);
  Future<PhoneChanges> changes(PhoneType type, String token);

  /// Totals by day. A day without steps is not in it.
  Future<Map<String, PhoneSteps>> steps(DateTime from, DateTime to);

  Future<void> write(List<PhoneEntry> entries, int version);

  /// Takes out records CycleCare wrote, by the ids it gave them.
  Future<void> remove(PhoneKind kind, List<String> ids);

  /// Takes out every record of [type] CycleCare ever wrote.
  Future<void> removeAll(PhoneWrite type);

  /// Opens Health Connect, or its page in the store when it is missing.
  Future<void> open();
}

class ChannelPhoneBridge implements PhoneBridge {
  const ChannelPhoneBridge({
    MethodChannel channel = const MethodChannel(channelName),
  }) : _channel = channel;

  static const String channelName = 'com.lekhanpro.cyclecare/health_connect';

  final MethodChannel _channel;

  @override
  Future<PhoneAccess> access() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return PhoneAccess.unsupported;
    }
    try {
      final name = await _channel.invokeMethod<String>('access');
      return PhoneAccess.values.asNameMap()[name] ?? PhoneAccess.unsupported;
    } on Exception {
      return PhoneAccess.unsupported;
    }
  }

  /// A service that never answers must not hold up every reading after it.
  static const _patience = Duration(seconds: 30);

  Future<T> _call<T extends Object>(String method, [Object? arguments]) async {
    try {
      final call = _channel.invokeMethod<T>(method, arguments);
      // A question waits for the person.
      return (await (method == 'request' ? call : call.timeout(_patience)))!;
    } on TimeoutException {
      throw const PhoneException(PhoneProblem.unavailable);
    } on PlatformException catch (error) {
      throw PhoneException(
        error.code == 'permission'
            ? PhoneProblem.permission
            : PhoneProblem.unavailable,
      );
    } on MissingPluginException {
      throw const PhoneException(PhoneProblem.unavailable);
    }
  }

  @override
  Future<String> package() => _call('package');

  @override
  Future<Set<String>> granted() async => {
    ...(await _call<List<Object?>>('granted')).cast<String>(),
  };

  @override
  Future<Set<String>> request(Set<String> permissions) async => {
    ...(await _call<List<Object?>>(
      'request',
      permissions.toList(),
    )).cast<String>(),
  };

  static List<String> _kinds(PhoneType type) => [
    for (final kind in PhoneKind.values)
      if (kind.type == type) kind.name,
  ];

  static PhoneChanges _changes(Map<Object?, Object?> map) => PhoneChanges(
    upserted: [
      for (final item in map['records'] as List? ?? const [])
        ?PhoneRecord.fromBridge(item as Map),
    ],
    deleted: [...(map['deleted'] as List? ?? const []).cast<String>()],
    token: map['token'] as String? ?? '',
    expired: map['expired'] as bool? ?? false,
  );

  @override
  Future<PhoneChanges> read(PhoneType type, DateTime since) async => _changes(
    await _call('read', {
      'kinds': _kinds(type),
      'since': since.millisecondsSinceEpoch,
    }),
  );

  @override
  Future<PhoneChanges> changes(PhoneType type, String token) async =>
      _changes(await _call('changes', {'token': token}));

  @override
  Future<Map<String, PhoneSteps>> steps(DateTime from, DateTime to) async => {
    for (final item in await _call<List<Object?>>('steps', {
      'from': dayKey(from),
      'to': dayKey(to),
    }))
      if (item case {'day': final String day, 'count': final int count})
        day: PhoneSteps(count, item['app'] as String? ?? 'Health Connect'),
  };

  @override
  Future<void> write(List<PhoneEntry> entries, int version) =>
      _call<bool>('write', [for (final e in entries) e.toBridge(version)]);

  @override
  Future<void> remove(PhoneKind kind, List<String> ids) =>
      _call<bool>('remove', {'kind': kind.name, 'ids': ids});

  @override
  Future<void> removeAll(PhoneWrite type) => _call<bool>('removeAll', [
    for (final kind in PhoneKind.values)
      if (writeOfKind(kind) == type) kind.name,
  ]);

  @override
  Future<void> open() => _call<bool>('open');
}

final phoneBridgeProvider = Provider<PhoneBridge>(
  (_) => const ChannelPhoneBridge(),
);
