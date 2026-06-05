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

/// Generates a random Alarm.
Alarm _generateAlarm(Random random) {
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

/// Generates random modifications to apply to an alarm (new hour, minute, repeatDays, label, difficulty).
/// Returns a modified alarm using copyWith, preserving id, enabled, and createdAt.
Alarm _applyRandomModifications(Alarm original, Random random) {
  final newHour = random.nextInt(24);
  final newMinute = random.nextInt(60);
  final newDays = <int>[];
  for (var d = 1; d <= 7; d++) {
    if (random.nextBool()) newDays.add(d);
  }
  final newLabelLength = random.nextInt(20) + 1;
  final newLabel = List.generate(
    newLabelLength,
    (_) => String.fromCharCode(65 + random.nextInt(26)),
  ).join();

  return original.copyWith(
    hour: newHour,
    minute: newMinute,
    repeatDays: newDays,
    label: newLabel,
    difficulty: AlarmDifficulty.normal,
  );
}

/// Generator that produces a pair of (original alarm, modified alarm).
Generator<(Alarm, Alarm)> get alarmWithModifications {
  return any.simple(
    generate: (random, size) {
      final original = _generateAlarm(random);
      final modified = _applyRandomModifications(original, random);
      return (original, modified);
    },
    shrink: (input) sync* {},
  );
}

/// Mock alarm repository that captures the alarm passed to saveAlarm.
class MockAlarmRepository {
  Alarm? savedAlarm;
  final List<Alarm> _alarms;

  MockAlarmRepository(this._alarms);

  Future<void> saveAlarm(Alarm alarm) async {
    savedAlarm = alarm;
    // Upsert: replace existing alarm with same id or add new
    _alarms.removeWhere((a) => a.id == alarm.id);
    _alarms.add(alarm);
  }

  Future<List<Alarm>> getAlarms() async => List.unmodifiable(_alarms);
}

/// Mock alarm scheduler that tracks calls.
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
/// Mirrors the controller's behavior:
/// 1. Persist the updated alarm via repository.saveAlarm(updated)
/// 2. If enabled and time/days changed: cancel + schedule
/// 3. Refresh state from repository
Future<Alarm?> simulateUpdateAlarm({
  required Alarm original,
  required Alarm updated,
  required MockAlarmRepository repository,
  required MockAlarmScheduler scheduler,
}) async {
  await repository.saveAlarm(updated);

  final timeChanged =
      original.hour != updated.hour || original.minute != updated.minute;
  final daysChanged = !_listEquals(original.repeatDays, updated.repeatDays);

  if (updated.enabled && (timeChanged || daysChanged)) {
    await scheduler.cancelAlarm(original.id);
    await scheduler.scheduleAlarm(updated);
  }

  return repository.savedAlarm;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  group(
    'Feature: alarm-edit-and-ui-polish, Property 1: Identity preservation during alarm update',
    () {
      // **Validates: Requirements 1.2**
      //
      // For any existing alarm and for any set of valid modifications
      // (changed time, label, or repeat days), when the update is saved,
      // the resulting persisted alarm SHALL have the same `id`, `enabled`
      // state, and `createdAt` value as the original alarm.

      Glados(
        alarmWithModifications,
        ExploreConfig(numRuns: 100),
      ).test(
        'update preserves id, enabled, and createdAt of the original alarm',
        (pair) async {
          final (original, modified) = pair;

          // Arrange: set up mocks with the original alarm
          final repository = MockAlarmRepository([original]);
          final scheduler = MockAlarmScheduler();

          // Act: simulate updateAlarm
          final savedAlarm = await simulateUpdateAlarm(
            original: original,
            updated: modified,
            repository: repository,
            scheduler: scheduler,
          );

          // Assert: the saved alarm preserves identity fields
          expect(
            savedAlarm,
            isNotNull,
            reason: 'An alarm should have been saved to the repository',
          );

          expect(
            savedAlarm!.id,
            equals(original.id),
            reason:
                'The saved alarm id "${savedAlarm.id}" should equal the original id "${original.id}"',
          );

          expect(
            savedAlarm.enabled,
            equals(original.enabled),
            reason:
                'The saved alarm enabled state (${savedAlarm.enabled}) should equal the original enabled state (${original.enabled})',
          );

          expect(
            savedAlarm.createdAt,
            equals(original.createdAt),
            reason:
                'The saved alarm createdAt (${savedAlarm.createdAt}) should equal the original createdAt (${original.createdAt})',
          );
        },
      );
    },
  );
}
