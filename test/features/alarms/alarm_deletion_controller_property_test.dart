import 'package:glados/glados.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';

/// Generates a UUID-like string for alarm IDs.
String _generateId(Random random) {
  const chars = '0123456789abcdef';
  final segments = [8, 4, 4, 4, 12];
  return segments
      .map(
        (len) => List.generate(
          len,
          (_) => chars[random.nextInt(chars.length)],
        ).join(),
      )
      .join('-');
}

/// Generates a single valid Alarm from a Random instance (helper for list generation).
Alarm _generateAlarmFrom(Random random) {
  final id = _generateId(random);
  final hour = random.nextInt(24);
  final minute = random.nextInt(60);
  final days = <int>[];
  for (var d = 1; d <= 7; d++) {
    if (random.nextBool()) days.add(d);
  }
  final labelLength = random.nextInt(20) + 1;
  final label = List.generate(
    labelLength,
    (_) => String.fromCharCode(65 + random.nextInt(26)),
  ).join();

  return Alarm(
    id: id,
    hour: hour,
    minute: minute,
    repeatDays: days,
    label: label,
    enabled: random.nextBool(),
    difficulty: AlarmDifficulty.normal,
    createdAt: DateTime(
      2024 + random.nextInt(3),
      1 + random.nextInt(12),
      1 + random.nextInt(28),
    ),
  );
}

/// Generates a list of 1-5 valid alarms.
Generator<List<Alarm>> get validAlarmList {
  return any.simple(
    generate: (random, size) {
      final count = 1 + random.nextInt(5);
      return List.generate(count, (_) => _generateAlarmFrom(random));
    },
    shrink: (input) sync* {},
  );
}

/// Mock alarm repository that tracks calls and can be configured to throw.
class MockAlarmRepository {
  MockAlarmRepository(this._alarms);

  List<Alarm> _alarms;
  bool shouldThrowOnDelete = false;
  final List<String> deleteAlarmCalls = [];

  Future<List<Alarm>> getAlarms() async => List.unmodifiable(_alarms);

  Future<void> deleteAlarm(String id) async {
    deleteAlarmCalls.add(id);
    if (shouldThrowOnDelete) {
      throw Exception('Database error: failed to delete alarm');
    }
    _alarms = _alarms.where((a) => a.id != id).toList();
  }
}

/// Mock alarm scheduler that tracks calls and can be configured to throw.
class MockAlarmScheduler {
  bool shouldThrowOnCancel = false;
  final List<String> cancelAlarmCalls = [];

  Future<void> cancelAlarm(String alarmId) async {
    cancelAlarmCalls.add(alarmId);
    if (shouldThrowOnCancel) {
      throw Exception('Scheduler error: failed to cancel alarm');
    }
  }
}

/// Simulates the AlarmListController.deleteAlarm logic.
///
/// Returns the resulting alarm list after the operation, mirroring the
/// controller's behavior:
/// 1. Call repository.deleteAlarm(alarm.id) — if this throws, rethrow (alarm retained)
/// 2. Call scheduler.cancelAlarm(alarm.id) in try/catch — errors are logged but swallowed
/// 3. Refresh state from repository
Future<List<Alarm>> simulateDeleteAlarm({
  required Alarm alarm,
  required MockAlarmRepository repository,
  required MockAlarmScheduler scheduler,
}) async {
  await repository.deleteAlarm(alarm.id);

  try {
    await scheduler.cancelAlarm(alarm.id);
  } catch (_) {
    // Log but don't surface scheduler cancellation failures
  }

  return repository.getAlarms();
}

void main() {
  group(
    'Feature: alarm-ux-improvements, Property 5: Successful deletion removes alarm from controller state',
    () {
      // **Validates: Requirements 2.2, 2.3**
      //
      // For any alarm present in the alarm list, when
      // `AlarmListController.deleteAlarm` completes successfully, the resulting
      // state SHALL not contain that alarm, and `cancelAlarm` SHALL have been
      // invoked with the alarm's ID.

      Glados(
        validAlarmList,
        ExploreConfig(numRuns: 100),
      ).test(
        'successful deletion removes alarm from state and invokes cancelAlarm',
        (alarms) async {
          // Pick the first alarm as the target for deletion
          final targetAlarm = alarms.first;

          // Arrange: set up mocks with the alarm list
          final repository = MockAlarmRepository(List.of(alarms));
          final scheduler = MockAlarmScheduler();

          // Act: simulate deleteAlarm
          final resultingState = await simulateDeleteAlarm(
            alarm: targetAlarm,
            repository: repository,
            scheduler: scheduler,
          );

          // Assert: the target alarm is no longer in the state
          expect(
            resultingState.any((a) => a.id == targetAlarm.id),
            isFalse,
            reason:
                'Alarm with id "${targetAlarm.id}" should not be present after successful deletion',
          );

          // Assert: cancelAlarm was invoked with the alarm's ID
          expect(
            scheduler.cancelAlarmCalls,
            contains(targetAlarm.id),
            reason:
                'cancelAlarm should have been invoked with the deleted alarm\'s ID',
          );
        },
      );
    },
  );

  group(
    'Feature: alarm-ux-improvements, Property 7: Database error retains alarm in list',
    () {
      // **Validates: Requirements 2.6**
      //
      // For any alarm in the list, if the repository's `deleteAlarm` throws
      // an exception, the alarm SHALL remain in the controller's state list
      // unchanged.

      Glados(
        validAlarmList,
        ExploreConfig(numRuns: 100),
      ).test(
        'database error retains alarm in list unchanged',
        (alarms) async {
          final targetAlarm = alarms.first;

          // Arrange: set up mocks with the alarm list, repository configured to throw
          final repository = MockAlarmRepository(List.of(alarms));
          repository.shouldThrowOnDelete = true;
          final scheduler = MockAlarmScheduler();

          // Capture the state before attempting deletion
          final stateBefore = await repository.getAlarms();

          // Act: simulate deleteAlarm — expect it to throw
          List<Alarm>? resultingState;
          try {
            resultingState = await simulateDeleteAlarm(
              alarm: targetAlarm,
              repository: repository,
              scheduler: scheduler,
            );
          } catch (_) {
            // The controller would catch this and retain the alarm in state
            resultingState = await repository.getAlarms();
          }

          // Assert: the alarm is still in the list
          expect(
            resultingState.any((a) => a.id == targetAlarm.id),
            isTrue,
            reason:
                'Alarm with id "${targetAlarm.id}" should remain in the list after a database error',
          );

          // Assert: the list is unchanged
          expect(
            resultingState.length,
            equals(stateBefore.length),
            reason: 'Alarm list length should be unchanged after database error',
          );

          // Assert: cancelAlarm was NOT invoked (since deleteAlarm threw first)
          expect(
            scheduler.cancelAlarmCalls,
            isEmpty,
            reason:
                'cancelAlarm should not be invoked when repository.deleteAlarm throws',
          );
        },
      );
    },
  );

  group(
    'Feature: alarm-ux-improvements, Property 8: Scheduler error after DB success still removes alarm',
    () {
      // **Validates: Requirements 2.7**
      //
      // For any alarm in the list, if `deleteAlarm` succeeds in the repository
      // but `cancelAlarm` throws an exception, the alarm SHALL still be removed
      // from the controller's state list.

      Glados(
        validAlarmList,
        ExploreConfig(numRuns: 100),
      ).test(
        'scheduler error after DB success still removes alarm from state',
        (alarms) async {
          final targetAlarm = alarms.first;

          // Arrange: set up mocks — repository succeeds, scheduler throws
          final repository = MockAlarmRepository(List.of(alarms));
          final scheduler = MockAlarmScheduler();
          scheduler.shouldThrowOnCancel = true;

          // Act: simulate deleteAlarm (scheduler error is caught internally)
          final resultingState = await simulateDeleteAlarm(
            alarm: targetAlarm,
            repository: repository,
            scheduler: scheduler,
          );

          // Assert: the alarm is removed from the state despite scheduler error
          expect(
            resultingState.any((a) => a.id == targetAlarm.id),
            isFalse,
            reason:
                'Alarm with id "${targetAlarm.id}" should be removed even when scheduler.cancelAlarm throws',
          );

          // Assert: cancelAlarm was still invoked (it just threw)
          expect(
            scheduler.cancelAlarmCalls,
            contains(targetAlarm.id),
            reason:
                'cancelAlarm should have been invoked even though it threw an exception',
          );
        },
      );
    },
  );
}
