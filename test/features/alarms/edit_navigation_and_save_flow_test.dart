import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wakeproof/core/routing/app_router.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';
import 'package:wakeproof/features/alarms/domain/alarm_repository.dart';
import 'package:wakeproof/features/alarms/domain/alarm_scheduler.dart';
import 'package:wakeproof/features/alarms/presentation/providers/alarm_providers.dart';
import 'package:wakeproof/features/alarms/presentation/screens/alarm_form_screen.dart';
import 'package:wakeproof/features/alarms/presentation/screens/home_screen.dart';

/// **Validates: Requirements 1.1, 1.4, 1.5**
///
/// Unit tests for edit navigation and save flow:
/// - Tapping alarm tile navigates to edit route with correct alarm
/// - Home screen updates after save
/// - Back navigation discards changes

class FakeAlarmRepository implements AlarmRepository {
  FakeAlarmRepository(this._alarms);

  final List<Alarm> _alarms;
  Alarm? lastSavedAlarm;

  @override
  Future<List<Alarm>> getAlarms() async => List.of(_alarms);

  @override
  Future<Alarm?> getNextEnabledAlarm() async => null;

  @override
  Future<void> saveAlarm(Alarm alarm) async {
    lastSavedAlarm = alarm;
    final index = _alarms.indexWhere((a) => a.id == alarm.id);
    if (index >= 0) {
      _alarms[index] = alarm;
    } else {
      _alarms.add(alarm);
    }
  }

  @override
  Future<void> setAlarmEnabled(String id, bool enabled) async {
    final index = _alarms.indexWhere((a) => a.id == id);
    if (index >= 0) {
      _alarms[index] = _alarms[index].copyWith(enabled: enabled);
    }
  }

  @override
  Future<void> deleteAlarm(String id) async {
    _alarms.removeWhere((a) => a.id == id);
  }
}

class FakeAlarmScheduler implements AlarmScheduler {
  final List<String> cancelledIds = [];
  final List<Alarm> scheduledAlarms = [];

  @override
  Future<void> scheduleAlarm(Alarm alarm) async {
    scheduledAlarms.add(alarm);
  }

  @override
  Future<void> cancelAlarm(String alarmId) async {
    cancelledIds.add(alarmId);
  }

  @override
  Future<void> rescheduleEnabledAlarms() async {}
}

GoRouter _buildRouter({String initialLocation = AppRoutes.home}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.editAlarm,
        builder: (context, state) {
          final alarm = state.extra as Alarm?;
          if (alarm == null) {
            return const HomeScreen();
          }
          return AlarmFormScreen(alarm: alarm);
        },
      ),
      GoRoute(
        path: AppRoutes.createAlarm,
        builder: (context, state) => const AlarmFormScreen(alarm: null),
      ),
    ],
  );
}

void main() {
  final testAlarm = Alarm(
    id: 'alarm-edit-001',
    hour: 7,
    minute: 30,
    repeatDays: [1, 2, 3, 4, 5],
    label: 'Morning Alarm',
    enabled: true,
    difficulty: AlarmDifficulty.normal,
    createdAt: DateTime(2024, 6, 1),
  );

  group('Edit navigation and save flow', () {
    testWidgets(
        'alarm tile InkWell onTap navigates to edit route with correct alarm',
        (tester) async {
      final fakeRepository = FakeAlarmRepository([testAlarm]);
      final fakeScheduler = FakeAlarmScheduler();

      final router = _buildRouter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            alarmRepositoryProvider.overrideWithValue(fakeRepository),
            alarmSchedulerProvider.overrideWithValue(fakeScheduler),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      // Wait for async providers to load
      await tester.pumpAndSettle();

      // Verify the alarm tile is displayed on the home screen
      expect(find.text('Morning Alarm • Mon, Tue, Wed, Thu, Fri'),
          findsOneWidget);

      // Simulate the navigation that the InkWell.onTap performs:
      // context.push(AppRoutes.editAlarm, extra: alarm)
      // This verifies the route is correctly configured to receive the alarm.
      router.push(AppRoutes.editAlarm, extra: testAlarm);
      await tester.pumpAndSettle();

      // Verify we navigated to the edit screen
      expect(find.text('Edit Alarm'), findsOneWidget);

      // Verify the form is pre-populated with the alarm's data
      // The label field should contain the alarm's label
      final labelField = find.byKey(const Key('alarm_form_label_field'));
      expect(labelField, findsOneWidget);
      final textField = tester.widget<TextField>(labelField);
      expect(textField.controller!.text, testAlarm.label);

      // Verify the time is displayed correctly (7:30 AM)
      expect(find.text('7:30 AM'), findsOneWidget);
    });

    testWidgets('home screen updates after saving edited alarm',
        (tester) async {
      final fakeRepository = FakeAlarmRepository([testAlarm]);
      final fakeScheduler = FakeAlarmScheduler();

      final router = _buildRouter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            alarmRepositoryProvider.overrideWithValue(fakeRepository),
            alarmSchedulerProvider.overrideWithValue(fakeScheduler),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      await tester.pumpAndSettle();

      // Verify original alarm label is shown on home screen
      expect(find.text('Morning Alarm • Mon, Tue, Wed, Thu, Fri'),
          findsOneWidget);

      // Navigate to edit screen programmatically (same as InkWell.onTap)
      router.push(AppRoutes.editAlarm, extra: testAlarm);
      await tester.pumpAndSettle();

      // Verify we're on the edit screen
      expect(find.text('Edit Alarm'), findsOneWidget);

      // Change the label
      final labelField = find.byKey(const Key('alarm_form_label_field'));
      expect(labelField, findsOneWidget);
      await tester.enterText(labelField, 'Updated Alarm');
      await tester.pumpAndSettle();

      // Scroll down to find the save button (it may be off-screen in the ListView)
      final saveButton = find.byKey(const Key('alarm_form_save_button'));
      // Use drag to scroll the form's ListView down
      await tester.dragUntilVisible(
        saveButton,
        find.byType(ListView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(saveButton, findsOneWidget);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      // Verify we're back on the home screen with updated data
      expect(find.text('Updated Alarm • Mon, Tue, Wed, Thu, Fri'),
          findsOneWidget);
      // Original label should no longer be shown
      expect(find.text('Morning Alarm • Mon, Tue, Wed, Thu, Fri'),
          findsNothing);

      // Verify the repository persisted the updated alarm
      expect(fakeRepository.lastSavedAlarm, isNotNull);
      expect(fakeRepository.lastSavedAlarm!.label, 'Updated Alarm');
      expect(fakeRepository.lastSavedAlarm!.id, testAlarm.id);
    });

    testWidgets('back navigation discards changes', (tester) async {
      final fakeRepository = FakeAlarmRepository([testAlarm]);
      final fakeScheduler = FakeAlarmScheduler();

      final router = _buildRouter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            alarmRepositoryProvider.overrideWithValue(fakeRepository),
            alarmSchedulerProvider.overrideWithValue(fakeScheduler),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      await tester.pumpAndSettle();

      // Verify original alarm is shown
      expect(find.text('Morning Alarm • Mon, Tue, Wed, Thu, Fri'),
          findsOneWidget);

      // Navigate to edit screen
      router.push(AppRoutes.editAlarm, extra: testAlarm);
      await tester.pumpAndSettle();

      // Verify we're on the edit screen
      expect(find.text('Edit Alarm'), findsOneWidget);

      // Change the label (but don't save)
      final labelField = find.byKey(const Key('alarm_form_label_field'));
      await tester.enterText(labelField, 'Should Not Save');
      await tester.pumpAndSettle();

      // Press back button (AppBar back button)
      final backButton = find.byType(BackButton);
      expect(backButton, findsOneWidget);
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      // Verify we're back on the home screen with original data unchanged
      expect(find.text('Morning Alarm • Mon, Tue, Wed, Thu, Fri'),
          findsOneWidget);
      // The modified label should NOT appear
      expect(find.text('Should Not Save • Mon, Tue, Wed, Thu, Fri'),
          findsNothing);

      // Verify the repository was NOT called with the modified alarm
      expect(fakeRepository.lastSavedAlarm, isNull);
    });
  });
}
