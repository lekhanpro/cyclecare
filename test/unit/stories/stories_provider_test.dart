import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/modes/application/conceive_controller.dart';
import 'package:cyclecare/features/modes/domain/conceive_guidance.dart';
import 'package:cyclecare/features/stories/application/stories_provider.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 6, 20);

class _Tracker extends CycleTrackerController {
  _Tracker(this.value);
  final CycleTrackerState value;
  @override
  Future<CycleTrackerState> build() async => value;
}

class _Choices extends ConceiveChoicesNotifier {
  _Choices(this.value);
  final ConceiveChoices value;
  @override
  Future<ConceiveChoices> build() async => value;
}

Future<ProviderContainer> _container({
  required List<DailyLog> logs,
  required List<CycleEvent> periods,
  ConceiveChoices choices = const ConceiveChoices(),
}) async {
  final container = ProviderContainer(
    overrides: [
      cycleTrackerControllerProvider.overrideWith(
        () => _Tracker(
          CycleTrackerState(
            periods: periods,
            logs: logs,
            preferences: const CyclePreferences(
              goal: TrackingGoal.tryingToConceive,
              onboardingCompleted: true,
            ),
            prediction: null,
            selectedDate: _today,
            today: _today,
          ),
        ),
      ),
      conceiveChoicesProvider.overrideWith(() => _Choices(choices)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(cycleTrackerControllerProvider.future);
  await container.read(conceiveChoicesProvider.future);
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Review 3.1, finding 3.
  group('a new positive test after an older one was put away', () {
    final march = DateTime(2026, 3, 10);
    final june = DateTime(2026, 6, 18);
    final periods = [
      CycleEvent(id: 'a', startDate: DateTime(2026, 3, 24)),
      CycleEvent(id: 'b', startDate: DateTime(2026, 5, 25)),
    ];
    final logs = [
      DailyLog(date: march, pregnancyTest: 'Positive'),
      DailyLog(date: june, pregnancyTest: 'Positive'),
    ];

    test('is open everywhere: one helper decides', () {
      expect(
        openPositiveTest(
          periods: periods,
          logs: logs,
          today: _today,
          dismissed: march,
        ),
        june,
      );
      expect(
        openPositiveTest(
          periods: periods,
          logs: logs,
          today: _today,
          dismissed: june,
        ),
        isNull,
      );
    });

    test('turns the stories to the positive-test set', () async {
      final container = await _container(
        logs: logs,
        periods: periods,
        choices: ConceiveChoices(dismissedTest: march),
      );
      final ids = [for (final s in container.read(storiesProvider)) s.id];
      expect(ids, contains('test-result'));
      expect(ids.where((id) => id.contains('fertile')), isEmpty);
    });

    test('the same test put away leaves the usual stories', () async {
      final container = await _container(
        logs: logs,
        periods: periods,
        choices: ConceiveChoices(dismissedTest: calendarDay(june)),
      );
      final ids = [for (final s in container.read(storiesProvider)) s.id];
      expect(ids, isNot(contains('test-result')));
    });
  });
}
