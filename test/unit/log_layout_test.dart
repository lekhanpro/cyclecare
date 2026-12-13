import 'package:cyclecare/features/tracking/application/log_layout_controller.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> _ids(List<LogGroup> groups) => [for (final g in groups) g.id];

final _catalogueIds = _ids(LoggingCatalog.groups);

void main() {
  group('LogLayout', () {
    test('standard layout is the catalogue order with nothing hidden', () {
      expect(_ids(LogLayout.standard.ordered()), _catalogueIds);
      expect(_ids(LogLayout.standard.shownFor((_) => false)), _catalogueIds);
    });

    test('stale ids are ignored and new catalogue groups appear visible', () {
      const stored = LogLayout(
        order: ['tests', 'retired-group', 'flow'],
        hidden: {'retired-group', 'intimacy'},
      );
      final ordered = _ids(stored.ordered());
      expect(ordered.take(2), ['tests', 'flow']);
      expect(ordered, isNot(contains('retired-group')));
      // Every catalogue group is present exactly once.
      expect(ordered.toSet(), _catalogueIds.toSet());
      expect(ordered, hasLength(_catalogueIds.length));
      expect(stored.hiddenKnown(), {'intimacy'});
    });

    test('a hidden group still shows on a day with values in it', () {
      const layout = LogLayout(hidden: {'intimacy', 'tests'});
      final shown = _ids(layout.shownFor((g) => g.id == 'tests'));
      expect(shown, contains('tests'));
      expect(shown, isNot(contains('intimacy')));
    });

    test('the last visible group cannot be hidden', () {
      var layout = LogLayout.standard;
      for (final id in _catalogueIds) {
        layout = layout.withHidden(id, true);
      }
      expect(layout.hiddenKnown(), hasLength(_catalogueIds.length - 1));
      expect(layout.shownFor((_) => false), hasLength(1));
    });

    test('reordering follows ReorderableListView indices', () {
      final moved = LogLayout.standard.reordered(0, 3);
      expect(_ids(moved.ordered()).take(3), [
        _catalogueIds[1],
        _catalogueIds[2],
        _catalogueIds[0],
      ]);
      final back = moved.reordered(2, 0);
      expect(_ids(back.ordered()), _catalogueIds);
      expect(LogLayout.standard.reordered(99, 0), LogLayout.standard);
    });

    test('round-trips through storage and rejects unreadable data', () {
      const layout = LogLayout(order: ['mood', 'flow'], hidden: {'tests'});
      expect(LogLayout.decode(layout.encode()), layout);
      expect(LogLayout.decode('not json'), isNull);
      expect(LogLayout.decode('{"version": 99, "order": []}'), isNull);
      expect(LogLayout.decode('{"version": 1, "order": [3, "flow"]}'),
          const LogLayout(order: ['flow']));
    });
  });

  group('LogLayoutNotifier', () {
    test('loads, saves and resets through local storage', () async {
      SharedPreferences.setMockInitialValues({
        LogLayoutNotifier.storageKey:
            const LogLayout(hidden: {'tests'}).encode(),
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(logLayoutProvider.notifier);
      await notifier.ready();
      expect(container.read(logLayoutProvider).isHidden('tests'), isTrue);

      expect(await notifier.setHidden('intimacy', true), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(
        LogLayout.decode(prefs.getString(LogLayoutNotifier.storageKey))!
            .hidden,
        {'tests', 'intimacy'},
      );

      expect(await notifier.reset(), isTrue);
      expect(container.read(logLayoutProvider), LogLayout.standard);
      expect(prefs.getString(LogLayoutNotifier.storageKey), isNull);
    });

    test('unreadable storage keeps the standard layout and is not overwritten',
        () async {
      SharedPreferences.setMockInitialValues({
        LogLayoutNotifier.storageKey: '{"version": 7}',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(logLayoutProvider.notifier).ready();
      expect(container.read(logLayoutProvider), LogLayout.standard);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LogLayoutNotifier.storageKey), '{"version": 7}');
    });
  });
}
