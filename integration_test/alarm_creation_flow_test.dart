import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'test_support/test_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('creates an alarm and shows it on the home screen', (
    tester,
  ) async {
    const databaseName = 'wakeproof_alarm_creation_flow_test.db';
    await resetTestDatabase(databaseName);
    addTearDown(() => resetTestDatabase(databaseName));

    final platformAlarmClient = FakePlatformAlarmClient(NoopAlarmRepository());

    await pumpWakeProofTestApp(
      tester,
      databaseName: databaseName,
      platformAlarmClient: platformAlarmClient,
    );

    expect(find.text('WakeProof'), findsOneWidget);
    expect(
      find.text('No alarms yet. Start with one reliable wake-up flow.'),
      findsOneWidget,
    );

    await createAlarmThroughUi(tester, label: 'Gym morning');

    expect(find.text('Create Alarm'), findsNothing);
    expect(find.text('Gym morning'), findsWidgets);
    expect(find.text('6:30 AM'), findsOneWidget);
    expect(
      find.textContaining('Gym morning • Mon, Tue, Wed, Thu, Fri'),
      findsOneWidget,
    );

    expect(platformAlarmClient.rescheduleCount, 1);
    expect(platformAlarmClient.scheduledAlarms, hasLength(1));
    expect(platformAlarmClient.scheduledAlarms.single.label, 'Gym morning');
    expect(platformAlarmClient.scheduledAlarms.single.hour, 6);
    expect(platformAlarmClient.scheduledAlarms.single.minute, 30);
  });
}
