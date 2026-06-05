import 'package:sqflite/sqflite.dart';

import '../../../shared/services/app_database.dart';
import '../domain/alarm.dart';
import '../domain/alarm_difficulty.dart';
import '../domain/alarm_repository.dart';
import 'alarm_schedule_calculator.dart';

class SqliteAlarmRepository implements AlarmRepository {
  SqliteAlarmRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  @override
  Future<List<Alarm>> getAlarms() async {
    final db = await _appDatabase.database;
    final rows = await db.query('alarms', orderBy: 'hour ASC, minute ASC');
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Alarm?> getNextEnabledAlarm() async {
    final alarms = await getAlarms();
    final now = DateTime.now();
    final next =
        alarms
            .where((alarm) => alarm.enabled)
            .map(
              (alarm) =>
                  (alarm: alarm, nextTime: nextOccurrenceForAlarm(alarm, now)),
            )
            .where((entry) => entry.nextTime != null)
            .toList()
          ..sort((a, b) => a.nextTime!.compareTo(b.nextTime!));

    return next.isEmpty ? null : next.first.alarm;
  }

  @override
  Future<void> saveAlarm(Alarm alarm) async {
    final db = await _appDatabase.database;
    await db.insert(
      'alarms',
      _toRow(alarm),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> setAlarmEnabled(String id, bool enabled) async {
    final db = await _appDatabase.database;
    await db.update(
      'alarms',
      {'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> deleteAlarm(String id) async {
    final db = await _appDatabase.database;
    await db.delete('alarms', where: 'id = ?', whereArgs: [id]);
  }

  Map<String, dynamic> _toRow(Alarm alarm) {
    return {
      'id': alarm.id,
      'hour': alarm.hour,
      'minute': alarm.minute,
      'repeat_days': alarm.repeatDays.join(','),
      'label': alarm.label,
      'enabled': alarm.enabled ? 1 : 0,
      'difficulty': alarm.difficulty.name,
      'created_at': alarm.createdAt.toIso8601String(),
    };
  }

  Alarm _fromRow(Map<String, Object?> row) {
    final repeatDaysValue = row['repeat_days'] as String;
    return Alarm(
      id: row['id'] as String,
      hour: (row['hour'] as num).toInt(),
      minute: (row['minute'] as num).toInt(),
      repeatDays: repeatDaysValue.isEmpty
          ? const []
          : repeatDaysValue.split(',').map(int.parse).toList(),
      label: row['label'] as String,
      enabled: ((row['enabled'] as num).toInt()) == 1,
      difficulty: AlarmDifficulty.values.byName(row['difficulty'] as String),
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }
}
