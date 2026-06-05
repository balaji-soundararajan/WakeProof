import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:wakeproof/app.dart';
import 'package:wakeproof/features/alarms/data/platform_alarm_client.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_repository.dart';
import 'package:wakeproof/features/alarms/domain/alarm_trigger_context.dart';
import 'package:wakeproof/features/alarms/presentation/providers/alarm_providers.dart';
import 'package:wakeproof/shared/services/app_database.dart';
import 'package:wakeproof/shared/services/permission_service.dart';

class GrantedPermissionService extends PermissionService {
  @override
  Future<PermissionSnapshot> getSnapshot() async {
    return const PermissionSnapshot(
      cameraGranted: true,
      notificationGranted: true,
      exactAlarmGranted: true,
    );
  }

  @override
  Future<PermissionSnapshot> requestCorePermissions() async {
    return const PermissionSnapshot(
      cameraGranted: true,
      notificationGranted: true,
      exactAlarmGranted: true,
    );
  }
}

class FakePermissionService extends PermissionService {
  FakePermissionService({
    required this.initialSnapshot,
    required this.requestSnapshot,
  });

  final PermissionSnapshot initialSnapshot;
  final PermissionSnapshot requestSnapshot;
  int getSnapshotCount = 0;
  int requestPermissionsCount = 0;

  @override
  Future<PermissionSnapshot> getSnapshot() async {
    getSnapshotCount += 1;
    return initialSnapshot;
  }

  @override
  Future<PermissionSnapshot> requestCorePermissions() async {
    requestPermissionsCount += 1;
    return requestSnapshot;
  }
}

class FakePlatformAlarmClient extends PlatformAlarmClient {
  FakePlatformAlarmClient(
    super.alarmRepository, {
    this.pendingTrigger,
  });

  final AlarmTriggerContext? pendingTrigger;
  final List<Alarm> scheduledAlarms = <Alarm>[];
  final List<String> canceledAlarmIds = <String>[];
  int startRingingCount = 0;
  int stopRingingCount = 0;
  int exactAlarmSettingsOpenCount = 0;
  int rescheduleCount = 0;
  int consumePendingTriggerCount = 0;
  var _pendingTriggerConsumed = false;

  @override
  Future<void> cancelAlarm(String alarmId) async {
    canceledAlarmIds.add(alarmId);
  }

  @override
  Future<AlarmTriggerContext?> consumePendingTrigger() async {
    consumePendingTriggerCount += 1;
    if (pendingTrigger == null || _pendingTriggerConsumed) {
      return null;
    }
    _pendingTriggerConsumed = true;
    return pendingTrigger;
  }

  @override
  Future<void> openExactAlarmSettings() async {
    exactAlarmSettingsOpenCount += 1;
  }

  @override
  Future<void> rescheduleEnabledAlarms() async {
    rescheduleCount += 1;
  }

  @override
  Future<void> scheduleAlarm(Alarm alarm) async {
    scheduledAlarms.add(alarm);
  }

  @override
  Future<void> startRinging(AlarmTriggerContext context) async {
    startRingingCount += 1;
  }

  @override
  Future<void> stopRinging() async {
    stopRingingCount += 1;
  }
}

class NoopAlarmRepository implements AlarmRepository {
  @override
  Future<List<Alarm>> getAlarms() async => const [];

  @override
  Future<Alarm?> getNextEnabledAlarm() async => null;

  @override
  Future<void> saveAlarm(Alarm alarm) async {}

  @override
  Future<void> setAlarmEnabled(String id, bool enabled) async {}

  @override
  Future<void> deleteAlarm(String id) async {}
}

Future<void> resetTestDatabase(String databaseName) async {
  final dbPath = await getDatabasesPath();
  await deleteDatabase(path.join(dbPath, databaseName));
}

Future<void> pumpWakeProofTestApp(
  WidgetTester tester, {
  required String databaseName,
  required FakePlatformAlarmClient platformAlarmClient,
  PermissionService? permissionService,
  List<Override> overrides = const [],
}) async {
  final appDatabase = AppDatabase(databaseName: databaseName);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(appDatabase),
        permissionServiceProvider.overrideWithValue(
          permissionService ?? GrantedPermissionService(),
        ),
        platformAlarmClientProvider.overrideWithValue(platformAlarmClient),
        ...overrides,
      ],
      child: const WakeProofApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> createAlarmThroughUi(
  WidgetTester tester, {
  required String label,
}) async {
  await tester.tap(find.byKey(const Key('home_add_alarm_button')));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const Key('create_alarm_label_field')),
    label,
  );

  await tester.tap(find.byKey(const Key('create_alarm_save_button')));
  await tester.pumpAndSettle();
}
