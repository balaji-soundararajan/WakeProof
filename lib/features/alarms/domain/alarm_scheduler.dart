import 'alarm.dart';

abstract class AlarmScheduler {
  Future<void> scheduleAlarm(Alarm alarm);
  Future<void> cancelAlarm(String alarmId);
  Future<void> rescheduleEnabledAlarms();
}
