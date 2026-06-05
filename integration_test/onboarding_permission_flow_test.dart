import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wakeproof/shared/services/permission_service.dart';

import 'test_support/test_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('routes first-time users through onboarding and into home', (
    tester,
  ) async {
    const databaseName = 'wakeproof_onboarding_permission_flow_test.db';
    await resetTestDatabase(databaseName);
    addTearDown(() => resetTestDatabase(databaseName));

    final permissionService = FakePermissionService(
      initialSnapshot: const PermissionSnapshot(
        cameraGranted: false,
        notificationGranted: false,
        exactAlarmGranted: true,
      ),
      requestSnapshot: const PermissionSnapshot(
        cameraGranted: true,
        notificationGranted: true,
        exactAlarmGranted: true,
      ),
    );
    final platformAlarmClient = FakePlatformAlarmClient(NoopAlarmRepository());

    await pumpWakeProofTestApp(
      tester,
      databaseName: databaseName,
      platformAlarmClient: platformAlarmClient,
      permissionService: permissionService,
    );

    expect(find.text('The alarm that does not trust you.'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Exact alarms'), findsOneWidget);
    expect(permissionService.getSnapshotCount, 1);
    expect(platformAlarmClient.rescheduleCount, 1);

    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();

    expect(find.text('WakeProof'), findsOneWidget);
    expect(
      find.text('No alarms yet. Start with one reliable wake-up flow.'),
      findsOneWidget,
    );
    expect(permissionService.requestPermissionsCount, 1);
    expect(platformAlarmClient.exactAlarmSettingsOpenCount, 0);
  });
}
