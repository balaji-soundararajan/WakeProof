import 'alarm.dart';

abstract class AlarmRepository {
  Future<void> saveAlarm(Alarm alarm);
  Future<List<Alarm>> getAlarms();
  Future<Alarm?> getNextEnabledAlarm();
  Future<void> setAlarmEnabled(String id, bool enabled);
  Future<void> deleteAlarm(String id);
}
