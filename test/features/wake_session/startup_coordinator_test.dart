import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:go_router/go_router.dart';
import 'package:wakeproof/core/routing/app_router.dart';
import 'package:wakeproof/features/alarms/domain/alarm_trigger_context.dart';
import 'package:wakeproof/features/alarms/presentation/providers/alarm_providers.dart';
import 'package:wakeproof/features/wake_session/presentation/active_wake_flow.dart';
import 'package:wakeproof/features/wake_session/presentation/startup_coordinator.dart';
import 'package:wakeproof/shared/services/app_database.dart';

import '../../test_support/fake_platform_alarm_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    final dbPath = await getDatabasesPath();
    await deleteDatabase(path.join(dbPath, 'startup_coordinator_test.db'));
  });

  test('routePendingAlarm sets active flow and returns true', () async {
    final trigger = AlarmTriggerContext(
      alarmId: 'alarm-1',
      label: 'Morning',
      scheduledAt: DateTime(2026, 5, 18, 6, 30),
      triggeredAt: DateTime(2026, 5, 18, 6, 30),
      platform: 'android',
    );
    final alarmClient = FakePlatformAlarmClient(
      NoopAlarmRepository(),
      pendingTrigger: trigger,
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(
          AppDatabase(databaseName: 'startup_coordinator_test.db'),
        ),
        platformAlarmClientProvider.overrideWithValue(alarmClient),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: AppRoutes.ringing,
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );

    final routed = await container
        .read(startupCoordinatorProvider)
        .routePendingAlarm(router);

    expect(routed, isTrue);
    expect(alarmClient.consumePendingTriggerCount, 1);
    expect(container.read(activeWakeFlowProvider)?.wakeSessionId, isNotEmpty);
    expect(
      container.read(activeWakeFlowProvider)?.trigger.alarmId,
      'alarm-1',
    );
  });

  test('routePendingAlarm returns false when no pending trigger', () async {
    final alarmClient = FakePlatformAlarmClient(NoopAlarmRepository());
    final container = ProviderContainer(
      overrides: [
        platformAlarmClientProvider.overrideWithValue(alarmClient),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(routes: const []);
    final routed = await container
        .read(startupCoordinatorProvider)
        .routePendingAlarm(router);

    expect(routed, isFalse);
    expect(container.read(activeWakeFlowProvider), isNull);
  });
}
