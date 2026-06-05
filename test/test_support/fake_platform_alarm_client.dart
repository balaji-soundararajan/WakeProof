import 'package:wakeproof/features/alarms/data/platform_alarm_client.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_repository.dart';
import 'package:wakeproof/features/alarms/domain/alarm_trigger_context.dart';

class FakePlatformAlarmClient extends PlatformAlarmClient {
  FakePlatformAlarmClient(super.alarmRepository, {this.pendingTrigger});

  final AlarmTriggerContext? pendingTrigger;
  int consumePendingTriggerCount = 0;
  var _pendingTriggerConsumed = false;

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
  Future<void> cancelAlarm(String alarmId) async {}

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<void> rescheduleEnabledAlarms() async {}

  @override
  Future<void> scheduleAlarm(Alarm alarm) async {}

  @override
  Future<void> startRinging(AlarmTriggerContext context) async {}

  @override
  Future<void> stopRinging() async {}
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
