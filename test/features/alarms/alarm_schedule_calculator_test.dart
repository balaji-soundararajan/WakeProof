import 'package:flutter_test/flutter_test.dart';
import 'package:wakeproof/features/alarms/data/alarm_schedule_calculator.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';

void main() {
  group('nextOccurrenceForAlarm', () {
    test('returns later today for one-time future alarms', () {
      final alarm = Alarm(
        id: 'a1',
        hour: 7,
        minute: 30,
        repeatDays: const [],
        label: 'Morning',
        enabled: true,
        difficulty: AlarmDifficulty.normal,
        createdAt: DateTime(2026, 5, 13),
      );

      final result = nextOccurrenceForAlarm(alarm, DateTime(2026, 5, 13, 6, 0));

      expect(result, DateTime(2026, 5, 13, 7, 30));
    });

    test('returns next matching repeat day when todays time has passed', () {
      final alarm = Alarm(
        id: 'a2',
        hour: 6,
        minute: 30,
        repeatDays: const [1, 3, 5],
        label: 'Weekday',
        enabled: true,
        difficulty: AlarmDifficulty.normal,
        createdAt: DateTime(2026, 5, 13),
      );

      final result = nextOccurrenceForAlarm(alarm, DateTime(2026, 5, 13, 8, 0));

      expect(result, DateTime(2026, 5, 15, 6, 30));
    });
  });

  group('describeNextOccurrence', () {
    test('explains when today is excluded from repeat days', () {
      final alarm = Alarm(
        id: 'a3',
        hour: 13,
        minute: 22,
        repeatDays: const [1, 2, 3, 4, 5],
        label: 'Wake up',
        enabled: true,
        difficulty: AlarmDifficulty.normal,
        createdAt: DateTime(2026, 5, 23),
      );

      final description = describeNextOccurrence(
        alarm,
        DateTime(2026, 5, 23, 13, 23),
      );

      expect(
        description,
        'Rings Mon, May 25 at 1:22 PM (not today — Saturday is off)',
      );
    });
  });
}
