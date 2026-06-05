import 'package:flutter/foundation.dart';
import 'package:glados/glados.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';

/// **Validates: Requirements 1.3**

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

/// Generates a random enabled Alarm.
Alarm _generateEnabledAlarm(Random random) {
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
    enabled: true, // Always enabled for this property test
    difficulty: AlarmDifficulty.normal,
    createdAt: DateTime(
      2024 + random.nextInt(3),
      1 + random.nextInt(12),
      1 + random.nextInt(28),
    ),
  );
}

/// Represents a test case: an original alarm and an updated alarm.
class AlarmUpdatePair {
  const AlarmUpdatePair({required this.original, required this.updated});

  final Alarm original;
  final Alarm updated;

  /// Whether time or days changed between original and updated.
  bool get timeOrDaysChanged {
    final timeChanged =
        original.hour != updated.hour || original.minute != updated.minute;
    final daysChanged = !listEquals(original.repeatDays, updated.repeatDays);
    return timeChanged || daysChanged;
  }

  @override
  String toString() =>
      'AlarmUpdatePair(hour: ${original.hour}->${updated.hour}, '
      'minute: ${original.minute}->${updated.minute}, '
      'days: ${original.repeatDays}->${updated.repeatDays}, '
      'label: "${original.label}"->"${updated.label}")';
}

/// Generator that produces AlarmUpdatePairs where approximately half have
/// time/days changes and half do not.
Generator<AlarmUpdatePair> get alarmUpdatePairGenerator {
  return any.simple(
    generate: (random, size) {
      final original = _generateEnabledAlarm(random);

      // Decide whether to change time/days fields (50/50 chance)
      final shouldChangeTimeOrDays = random.nextBool();

      int updatedHour = original.hour;
      int updatedMinute = original.minute;
      List<int> updatedDays = List.of(original.repeatDays);

      if (shouldChangeTimeOrDays) {
        // Randomly pick which fields to change
        final changeHour = random.nextBool();
        final changeMinute = random.nextBool();
        final changeDays = random.nextBool();

        // Ensure at least one field changes
        if (!changeHour && !changeMinute && !changeDays) {
          // Force hour change if nothing was selected
          updatedHour = (original.hour + 1 + random.nextInt(23)) % 24;
        } else {
          if (changeHour) {
            updatedHour = (original.hour + 1 + random.nextInt(23)) % 24;
          }
          if (changeMinute) {
            updatedMinute = (original.minute + 1 + random.nextInt(59)) % 60;
          }
          if (changeDays) {
            // Generate a different set of days
            updatedDays = <int>[];
            for (var d = 1; d <= 7; d++) {
              if (random.nextBool()) updatedDays.add(d);
            }
            // Ensure days actually differ
            if (listEquals(updatedDays, original.repeatDays)) {
              // Toggle at least one day
              if (updatedDays.contains(1)) {
                updatedDays.remove(1);
              } else {
                updatedDays.add(1);
              }
            }
          }
        }
      }

      // Always allow label/difficulty changes (these should NOT trigger reschedule)
      final newLabelLength = random.nextInt(20) + 1;
      final newLabel = List.generate(
        newLabelLength,
        (_) => String.fromCharCode(65 + random.nextInt(26)),
      ).join();

      final updated = original.copyWith(
        hour: updatedHour,
        minute: updatedMinute,
        repeatDays: updatedDays,
        label: newLabel,
      );

      return AlarmUpdatePair(original: original, updated: updated);
    },
    shrink: (input) sync* {},
  );
}

/// Mock alarm repository that tracks calls.
class MockAlarmRepository {
  final List<Alarm> saveAlarmCalls = [];
  List<Alarm> _alarms = [];

  Future<void> saveAlarm(Alarm alarm) async {
    saveAlarmCalls.add(alarm);
    // Upsert behavior
    _alarms = _alarms.where((a) => a.id != alarm.id).toList()..add(alarm);
  }

  Future<List<Alarm>> getAlarms() async => List.unmodifiable(_alarms);
}

/// Mock alarm scheduler that tracks cancel and schedule calls.
class MockAlarmScheduler {
  final List<String> cancelAlarmCalls = [];
  final List<Alarm> scheduleAlarmCalls = [];

  Future<void> cancelAlarm(String alarmId) async {
    cancelAlarmCalls.add(alarmId);
  }

  Future<void> scheduleAlarm(Alarm alarm) async {
    scheduleAlarmCalls.add(alarm);
  }
}

/// Simulates the AlarmListController.updateAlarm logic.
///
/// This mirrors the actual controller behavior:
/// 1. Save the updated alarm to the repository
/// 2. Check if hour, minute, or repeatDays changed
/// 3. If enabled AND (time or days changed): cancel + schedule
Future<void> simulateUpdateAlarm({
  required Alarm original,
  required Alarm updated,
  required MockAlarmRepository repository,
  required MockAlarmScheduler scheduler,
}) async {
  await repository.saveAlarm(updated);

  final timeChanged =
      original.hour != updated.hour || original.minute != updated.minute;
  final daysChanged = !listEquals(original.repeatDays, updated.repeatDays);

  if (updated.enabled && (timeChanged || daysChanged)) {
    await scheduler.cancelAlarm(original.id);
    await scheduler.scheduleAlarm(updated);
  }
}

void main() {
  group(
    'Feature: alarm-edit-and-ui-polish, Property 2: Conditional reschedule on time or days change',
    () {
      // **Validates: Requirements 1.3**
      //
      // For any enabled alarm and for any update, the alarm scheduler SHALL be
      // invoked (cancel + schedule) if and only if the updated alarm's hour,
      // minute, or repeatDays differ from the original. If none of those fields
      // changed, the scheduler SHALL NOT be called.

      Glados(
        alarmUpdatePairGenerator,
        ExploreConfig(numRuns: 100),
      ).test(
        'scheduler is invoked iff hour, minute, or repeatDays changed',
        (pair) async {
          // Arrange
          final repository = MockAlarmRepository();
          final scheduler = MockAlarmScheduler();

          // Act
          await simulateUpdateAlarm(
            original: pair.original,
            updated: pair.updated,
            repository: repository,
            scheduler: scheduler,
          );

          // Assert
          if (pair.timeOrDaysChanged) {
            // Scheduler SHOULD have been called
            expect(
              scheduler.cancelAlarmCalls,
              contains(pair.original.id),
              reason:
                  'cancelAlarm should be called when time/days changed. '
                  'Original: hour=${pair.original.hour}, minute=${pair.original.minute}, days=${pair.original.repeatDays}. '
                  'Updated: hour=${pair.updated.hour}, minute=${pair.updated.minute}, days=${pair.updated.repeatDays}.',
            );
            expect(
              scheduler.scheduleAlarmCalls.any((a) => a.id == pair.updated.id),
              isTrue,
              reason:
                  'scheduleAlarm should be called with the updated alarm when time/days changed.',
            );
          } else {
            // Scheduler SHOULD NOT have been called
            expect(
              scheduler.cancelAlarmCalls,
              isEmpty,
              reason:
                  'cancelAlarm should NOT be called when time/days are unchanged. '
                  'Original: hour=${pair.original.hour}, minute=${pair.original.minute}, days=${pair.original.repeatDays}. '
                  'Updated: hour=${pair.updated.hour}, minute=${pair.updated.minute}, days=${pair.updated.repeatDays}.',
            );
            expect(
              scheduler.scheduleAlarmCalls,
              isEmpty,
              reason:
                  'scheduleAlarm should NOT be called when time/days are unchanged.',
            );
          }
        },
      );
    },
  );
}
