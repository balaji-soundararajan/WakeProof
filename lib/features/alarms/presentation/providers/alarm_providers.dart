import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/services/app_database.dart';
import '../../../../shared/services/permission_service.dart';
import '../../../wake_session/data/sqlite_wake_session_repository.dart';
import '../../../wake_session/domain/wake_session_repository.dart';
import '../../data/platform_alarm_client.dart';
import '../../data/sqlite_alarm_repository.dart';
import '../../domain/alarm.dart';
import '../../domain/alarm_repository.dart';
import '../../domain/alarm_scheduler.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final permissionServiceProvider = Provider<PermissionService>(
  (ref) => PermissionService(),
);

final alarmRepositoryProvider = Provider<AlarmRepository>(
  (ref) => SqliteAlarmRepository(ref.watch(appDatabaseProvider)),
);

final wakeSessionRepositoryProvider = Provider<WakeSessionRepository>(
  (ref) => SqliteWakeSessionRepository(ref.watch(appDatabaseProvider)),
);

final platformAlarmClientProvider = Provider<PlatformAlarmClient>(
  (ref) => PlatformAlarmClient(ref.watch(alarmRepositoryProvider)),
);

final alarmSchedulerProvider = Provider<AlarmScheduler>(
  (ref) => ref.watch(platformAlarmClientProvider),
);

final alarmListControllerProvider =
    AsyncNotifierProvider<AlarmListController, List<Alarm>>(
      AlarmListController.new,
    );

final nextAlarmProvider = FutureProvider<Alarm?>((ref) {
  return ref.watch(alarmRepositoryProvider).getNextEnabledAlarm();
});

class AlarmListController extends AsyncNotifier<List<Alarm>> {
  @override
  Future<List<Alarm>> build() async {
    return ref.read(alarmRepositoryProvider).getAlarms();
  }

  Future<void> createAlarm(Alarm alarm) async {
    final repository = ref.read(alarmRepositoryProvider);
    final scheduler = ref.read(alarmSchedulerProvider);
    await repository.saveAlarm(alarm);
    if (alarm.enabled) {
      try {
        await scheduler.scheduleAlarm(alarm);
      } on PlatformException catch (error) {
        if (error.code == 'EXACT_ALARM_DENIED') {
          await ref.read(platformAlarmClientProvider).openExactAlarmSettings();
        }
        rethrow;
      }
    }
    ref.invalidate(nextAlarmProvider);
    state = AsyncData(await repository.getAlarms());
  }

  Future<void> refresh() async {
    final repository = ref.read(alarmRepositoryProvider);
    state = AsyncData(await repository.getAlarms());
    ref.invalidate(nextAlarmProvider);
  }

  Future<void> setEnabled(Alarm alarm, bool enabled) async {
    final repository = ref.read(alarmRepositoryProvider);
    final scheduler = ref.read(alarmSchedulerProvider);
    await repository.setAlarmEnabled(alarm.id, enabled);
    if (enabled) {
      await scheduler.scheduleAlarm(alarm.copyWith(enabled: true));
    } else {
      await scheduler.cancelAlarm(alarm.id);
    }
    ref.invalidate(nextAlarmProvider);
    state = AsyncData(await repository.getAlarms());
  }

  Future<void> updateAlarm(Alarm original, Alarm updated) async {
    final repository = ref.read(alarmRepositoryProvider);
    final scheduler = ref.read(alarmSchedulerProvider);

    await repository.saveAlarm(updated);

    final timeChanged =
        original.hour != updated.hour || original.minute != updated.minute;
    final daysChanged = !listEquals(original.repeatDays, updated.repeatDays);
    final becameEnabled = !original.enabled && updated.enabled;

    if (updated.enabled && (timeChanged || daysChanged || becameEnabled)) {
      try {
        await scheduler.cancelAlarm(original.id);
        await scheduler.scheduleAlarm(updated);
      } on PlatformException catch (error) {
        if (error.code == 'EXACT_ALARM_DENIED') {
          await ref.read(platformAlarmClientProvider).openExactAlarmSettings();
        }
        rethrow;
      }
    }

    ref.invalidate(nextAlarmProvider);
    state = AsyncData(await repository.getAlarms());
  }

  Future<void> deleteAlarm(Alarm alarm) async {
    final repository = ref.read(alarmRepositoryProvider);
    final scheduler = ref.read(alarmSchedulerProvider);

    await repository.deleteAlarm(alarm.id);

    try {
      await scheduler.cancelAlarm(alarm.id);
    } catch (e) {
      // Log but don't surface scheduler cancellation failures
      debugPrint('Failed to cancel scheduled alarm ${alarm.id}: $e');
    }

    ref.invalidate(nextAlarmProvider);
    state = AsyncData(await repository.getAlarms());
  }
}
