import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';
import 'package:wakeproof/features/alarms/domain/alarm_repository.dart';
import 'package:wakeproof/features/alarms/domain/alarm_scheduler.dart';
import 'package:wakeproof/features/alarms/presentation/providers/alarm_providers.dart';
import 'package:wakeproof/features/alarms/presentation/screens/home_screen.dart';

/// **Validates: Requirements 2.4, 2.5**
///
/// Property 6: Confirmation dialog displays alarm identity
/// For any alarm with a non-empty label and valid hour/minute, when the delete
/// action is triggered, the confirmation dialog content SHALL contain the
/// alarm's label and its formatted time string.

class FakeAlarmRepository implements AlarmRepository {
  FakeAlarmRepository(this._alarms);

  final List<Alarm> _alarms;
  final List<String> deletedIds = [];

  @override
  Future<List<Alarm>> getAlarms() async => List.of(_alarms);

  @override
  Future<Alarm?> getNextEnabledAlarm() async => null;

  @override
  Future<void> saveAlarm(Alarm alarm) async {}

  @override
  Future<void> setAlarmEnabled(String id, bool enabled) async {}

  @override
  Future<void> deleteAlarm(String id) async {
    deletedIds.add(id);
    _alarms.removeWhere((a) => a.id == id);
  }
}

class FakeAlarmScheduler implements AlarmScheduler {
  final List<String> cancelledIds = [];

  @override
  Future<void> scheduleAlarm(Alarm alarm) async {}

  @override
  Future<void> cancelAlarm(String alarmId) async {
    cancelledIds.add(alarmId);
  }

  @override
  Future<void> rescheduleEnabledAlarms() async {}
}

void main() {
  final testAlarm = Alarm(
    id: 'test-alarm-001',
    hour: 7,
    minute: 30,
    repeatDays: [1, 2, 3, 4, 5],
    label: 'Morning Workout',
    enabled: true,
    difficulty: AlarmDifficulty.normal,
    createdAt: DateTime(2024, 6, 1),
  );

  String formatTime(Alarm alarm) {
    return DateFormat(
      'h:mm a',
    ).format(DateTime(2024, 1, 1, alarm.hour, alarm.minute));
  }

  group('Confirmation dialog displays alarm identity', () {
    testWidgets('dialog shows alarm label and formatted time', (tester) async {
      final fakeRepository = FakeAlarmRepository([testAlarm]);
      final fakeScheduler = FakeAlarmScheduler();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            alarmRepositoryProvider.overrideWithValue(fakeRepository),
            alarmSchedulerProvider.overrideWithValue(fakeScheduler),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );

      // Wait for async providers to load
      await tester.pumpAndSettle();

      // Tap the delete button for the alarm
      final deleteButton = find.byKey(
        const ValueKey('alarm_delete_test-alarm-001'),
      );
      expect(deleteButton, findsOneWidget);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      // Verify dialog title
      expect(find.text('Delete Alarm'), findsOneWidget);

      // Verify dialog content contains alarm label and formatted time
      final expectedTime = formatTime(testAlarm);
      final expectedContent =
          'Delete "${testAlarm.label}" at $expectedTime?';
      expect(find.text(expectedContent), findsOneWidget);

      // Verify both Cancel and Delete buttons are present
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    testWidgets('cancel button dismisses dialog without deletion',
        (tester) async {
      final fakeRepository = FakeAlarmRepository([testAlarm]);
      final fakeScheduler = FakeAlarmScheduler();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            alarmRepositoryProvider.overrideWithValue(fakeRepository),
            alarmSchedulerProvider.overrideWithValue(fakeScheduler),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Tap the delete button to open dialog
      final deleteButton = find.byKey(
        const ValueKey('alarm_delete_test-alarm-001'),
      );
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      // Tap Cancel
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Dialog should be dismissed
      expect(find.text('Delete Alarm'), findsNothing);

      // Alarm should NOT have been deleted
      expect(fakeRepository.deletedIds, isEmpty);
      expect(fakeScheduler.cancelledIds, isEmpty);

      // Alarm tile should still be visible
      expect(
        find.byKey(const ValueKey('alarm_delete_test-alarm-001')),
        findsOneWidget,
      );
    });

    testWidgets('dialog shows correct content for different alarm times',
        (tester) async {
      final eveningAlarm = Alarm(
        id: 'test-alarm-002',
        hour: 22,
        minute: 45,
        repeatDays: [],
        label: 'Bedtime Reminder',
        enabled: true,
        difficulty: AlarmDifficulty.normal,
        createdAt: DateTime(2024, 6, 1),
      );

      final fakeRepository = FakeAlarmRepository([eveningAlarm]);
      final fakeScheduler = FakeAlarmScheduler();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            alarmRepositoryProvider.overrideWithValue(fakeRepository),
            alarmSchedulerProvider.overrideWithValue(fakeScheduler),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Tap the delete button
      final deleteButton = find.byKey(
        const ValueKey('alarm_delete_test-alarm-002'),
      );
      expect(deleteButton, findsOneWidget);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      // Verify dialog content for the evening alarm
      final expectedTime = formatTime(eveningAlarm);
      final expectedContent =
          'Delete "${eveningAlarm.label}" at $expectedTime?';
      expect(find.text(expectedContent), findsOneWidget);
    });
  });
}
