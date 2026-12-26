import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/services/notification_service.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../../reminders/application/reminders_controller.dart'
    show notificationServiceProvider, reminderSettingsProvider;
import '../domain/period_product.dart';
import '../domain/product_wear.dart';

export '../domain/period_product.dart';
export '../domain/product_wear.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Period products, kept on the phone only
//
// What was worn and when, the product somebody uses, and one reminder for the
// next change. The reminder is a single notice through NotificationService, set
// again on each change, so it is never for something that is already out.
// ─────────────────────────────────────────────────────────────────────────────

@immutable
class PeriodProductsState {
  const PeriodProductsState({
    this.wears = const [],
    this.using,
    this.sizes = const {},
    this.remind = false,
    this.hours = const {},
    this.unreadable = const [],
  });

  /// Newest first.
  final List<ProductWear> wears;

  /// What the next change puts on. Null until somebody chose.
  final PeriodProduct? using;
  final Map<PeriodProduct, String> sizes;
  final bool remind;
  final Map<PeriodProduct, int> hours;

  /// Rows this version cannot read, written back as they were.
  final List<Object?> unreadable;

  ProductChoice? get next =>
      using == null ? null : (product: using!, size: sizes[using]);

  /// Hours until the reminder for [product], never past its limit.
  int hoursFor(PeriodProduct product) {
    final chosen = hours[product];
    return product.hours.contains(chosen) ? chosen! : product.usual;
  }

  DateTime remindAt(ProductWear wear) =>
      wear.on.add(Duration(hours: hoursFor(wear.product)));

  /// The last one that came off.
  ProductWear? get lastEnded => wears.where((w) => !w.isWorn).firstOrNull;

  PeriodProductsState copyWith({
    List<ProductWear>? wears,
    PeriodProduct? using,
    Map<PeriodProduct, String>? sizes,
    bool? remind,
    Map<PeriodProduct, int>? hours,
  }) => PeriodProductsState(
    wears: wears ?? this.wears,
    using: using ?? this.using,
    sizes: sizes ?? this.sizes,
    remind: remind ?? this.remind,
    hours: hours ?? this.hours,
    unreadable: unreadable,
  );
}

final periodProductsProvider =
    AsyncNotifierProvider<PeriodProductsNotifier, PeriodProductsState>(
      PeriodProductsNotifier.new,
    );

class PeriodProductsNotifier extends AsyncNotifier<PeriodProductsState> {
  static const storageKey = 'cc.period_care.products.v1';
  static const _store = JsonRecordStore(storageKey);
  static const _reminderId = 'period_care_change';

  Future<void> _pending = Future.value();

  @override
  Future<PeriodProductsState> build() async {
    final data = (await _store.read()).data;
    final wears = <ProductWear>[];
    final unreadable = <Object?>[];
    for (final row
        in data['wears'] is List ? data['wears']! as List : const []) {
      final wear = row is Map
          ? ProductWear.fromJson(row.map((k, v) => MapEntry('$k', v)))
          : null;
      wear == null ? unreadable.add(row) : wears.add(wear);
    }
    Map<PeriodProduct, T> perProduct<T>(Object? raw) => {
      if (raw is Map)
        for (final entry in raw.entries)
          if (PeriodProduct.named(entry.key) case final product?)
            if (entry.value case final T value) product: value,
    };
    // A changed choice about lock screen words reaches the notice already set.
    ref.listen(reminderSettingsProvider, (before, after) {
      if (before?.valueOrNull?.privacy != after.valueOrNull?.privacy &&
          before?.hasValue == true) {
        unawaited(_remind(state.valueOrNull));
      }
    });
    // A notice may still be waiting from before the app was closed.
    _set = data['remind'] == true;
    return PeriodProductsState(
      wears: _sorted(wears),
      using: PeriodProduct.named(data['using']),
      sizes: perProduct<String>(data['sizes']),
      remind: data['remind'] == true,
      hours: perProduct<int>(data['hours']),
      unreadable: unreadable,
    );
  }

  DateTime get _now => ref.read(clockProvider)();

  static List<ProductWear> _sorted(List<ProductWear> wears) =>
      wears..sort((a, b) => b.on.compareTo(a.on));

  /// One at a time, so two quick taps never overwrite each other.
  Future<void> _edit(PeriodProductsState Function(PeriodProductsState) change) {
    final task = _pending.then((_) async {
      final before = await future;
      final next = change(before);
      await _store.write({
        'wears': [for (final w in next.wears) w.toJson(), ...next.unreadable],
        if (next.using != null) 'using': next.using!.name,
        'sizes': {for (final e in next.sizes.entries) e.key.name: e.value},
        'remind': next.remind,
        'hours': {for (final e in next.hours.entries) e.key.name: e.value},
      });
      state = AsyncData(next);
      await _remind(next);
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  // ── Records ────────────────────────────────────────────────────────────────

  /// What the next change puts on.
  Future<void> choose(PeriodProduct product, [String? size]) => _edit(
    (s) => s.copyWith(
      using: product,
      sizes: size == null ? null : {...s.sizes, product: size},
    ),
  );

  /// Takes off what is worn, if anything, and puts `choice` on. Without one it
  /// is the same again.
  Future<void> change([ProductChoice? choice]) => _edit((s) {
    final now = _now;
    final worn = wornNow(s.wears, now);
    final next = choice ?? s.next ?? worn?.choice;
    if (next == null) throw StateError('Choose what you use first.');
    return s.copyWith(
      using: next.product,
      sizes: next.size == null ? null : {...s.sizes, next.product: next.size!},
      wears: [
        ProductWear(
          id: newRecordId('wear'),
          product: next.product,
          size: next.size,
          on: now,
        ),
        for (final wear in s.wears)
          wear.id == worn?.id ? wear.copyWith(off: now) : wear,
      ],
    );
  });

  /// Nothing goes on after it. Without [timeKnown] the time stays open.
  Future<void> takeOff({bool timeKnown = true}) => _edit((s) {
    final now = _now;
    final worn = wornNow(s.wears, now);
    return s.copyWith(
      wears: [
        for (final wear in s.wears)
          wear.id != worn?.id
              ? wear
              : timeKnown
              ? wear.copyWith(off: now)
              : wear.copyWith(gone: true),
      ],
    );
  });

  Future<void> save(ProductWear wear) => _edit(
    (s) => s.copyWith(
      wears: _sorted([
        for (final other in s.wears) other.id == wear.id ? wear : other,
      ]),
    ),
  );

  Future<void> remove(String id) => _edit(
    (s) => s.copyWith(
      wears: [
        for (final wear in s.wears)
          if (wear.id != id) wear,
      ],
    ),
  );

  /// Undo: the records as they were in [before].
  Future<void> restore(PeriodProductsState before) =>
      _edit((s) => s.copyWith(wears: before.wears));

  // ── The reminder ───────────────────────────────────────────────────────────

  /// False when the phone does not allow notices: then it stays off.
  Future<bool> setRemind(bool on) async {
    if (on) {
      try {
        final service = ref.read(notificationServiceProvider);
        var env = await service.environment();
        if (env.canRequest) env = await service.requestPermission();
        if (env.blocked || env.canRequest) return false;
      } catch (_) {
        return false;
      }
    }
    await _edit((s) => s.copyWith(remind: on));
    return true;
  }

  Future<void> setHours(PeriodProduct product, int hours) =>
      _edit((s) => s.copyWith(hours: {...s.hours, product: hours}));

  /// Sets the one notice for what is worn, or takes it back. A refusal by the
  /// phone never loses a record: the timer in the app goes on.
  Future<void> _remind(PeriodProductsState? now) async {
    if (now == null) return;
    try {
      final service = ref.read(notificationServiceProvider);
      final worn = wornNow(now.wears, _now);
      final at = worn == null ? null : now.remindAt(worn);
      if (!now.remind || at == null || !at.isAfter(_now)) {
        // Nothing to take back unless reminders were used.
        if (_set) await service.cancelReminder(_reminderId);
        _set = false;
        return;
      }
      _set = true;
      final (title, body) = changeNotice(
        worn!,
        now.hoursFor(worn.product),
        (await service.loadSettings()).privacy,
      );
      await service.scheduleOneTimeNotification(
        id: NotificationService.notificationId(_reminderId),
        title: title,
        body: body,
        scheduledDate: at,
        launchKey: 'period-products',
      );
    } catch (_) {
      // No notifications on this platform.
    }
  }

  /// A notice may be waiting.
  bool _set = false;
}

/// The words of the reminder. Only somebody who chose full text on the lock
/// screen gets the product named.
(String, String) changeNotice(
  ProductWear worn,
  int hours,
  ReminderPrivacy privacy,
) => privacy == ReminderPrivacy.full
    ? (
        'Time to change ${worn.product.yours}',
        '$hours hours have passed since the last change.',
      )
    : (discreetTitle, discreetBody);
