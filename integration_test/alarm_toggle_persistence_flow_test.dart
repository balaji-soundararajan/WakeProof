import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'test_support/test_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('disables an alarm and keeps it disabled after relaunch', (
    tester,
  ) async {
    const databaseName = 'wakeproof_alarm_toggle_persistence_flow_test.db';
    await resetTestDatabase(databaseName);
    addTearDown(() => resetTestDatabase(databaseName));

    final platformAlarmClient = FakePlatformAlarmClient(NoopAlarmRepository());

    await pumpWakeProofTestApp(
      tester,
      databaseName: databaseName,
      platformAlarmClient: platformAlarmClient,
    );

    await createAlarmThroughUi(tester, label: 'Office wake');

    expect(
      find.textContaining('Office wake • Mon, Tue, Wed, Thu, Fri'),
      findsOneWidget,
    );
    expect(platformAlarmClient.scheduledAlarms, hasLength(1));

    final alarmId = platformAlarmClient.scheduledAlarms.single.id;
    final toggleFinder = find.byKey(ValueKey('alarm_toggle_$alarmId'));

    expect(toggleFinder, findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggleFinder).value, isTrue);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(toggleFinder).value, isFalse);
    expect(platformAlarmClient.canceledAlarmIds, contains(alarmId));
    expect(find.text('No alarm set'), findsOneWidget);

    await pumpWakeProofTestApp(
      tester,
      databaseName: databaseName,
      platformAlarmClient: FakePlatformAlarmClient(NoopAlarmRepository()),
    );

    final relaunchedToggleFinder = find.byKey(
      ValueKey('alarm_toggle_$alarmId'),
    );
    expect(relaunchedToggleFinder, findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(relaunchedToggleFinder).value,
      isFalse,
    );
    expect(
      find.textContaining('Office wake • Mon, Tue, Wed, Thu, Fri'),
      findsOneWidget,
    );
    expect(find.text('No alarm set'), findsOneWidget);
  });
}
