import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakeproof/features/alarms/data/sqlite_alarm_repository.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';
import 'package:wakeproof/shared/services/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<void> resetDb() async {
    final dbPath = await getDatabasesPath();
    await deleteDatabase(path.join(dbPath, 'wakeproof_alarm_test.db'));
  }

  setUp(resetDb);
  tearDown(resetDb);

  test('saves alarms and returns the next enabled alarm', () async {
    final repository = SqliteAlarmRepository(
      AppDatabase(databaseName: 'wakeproof_alarm_test.db'),
    );
    final morning = Alarm(
      id: '1',
      hour: 6,
      minute: 30,
      repeatDays: const [1, 2, 3, 4, 5],
      label: 'Morning',
      enabled: true,
      difficulty: AlarmDifficulty.normal,
      createdAt: DateTime(2026, 5, 13),
    );
    final backup = Alarm(
      id: '2',
      hour: 8,
      minute: 45,
      repeatDays: const [1, 2, 3, 4, 5],
      label: 'Backup',
      enabled: true,
      difficulty: AlarmDifficulty.normal,
      createdAt: DateTime(2026, 5, 13),
    );

    await repository.saveAlarm(backup);
    await repository.saveAlarm(morning);

    final alarms = await repository.getAlarms();
    final nextAlarm = await repository.getNextEnabledAlarm();

    expect(alarms, hasLength(2));
    expect(nextAlarm?.id, '1');
  });

  test('setAlarmEnabled disables an alarm', () async {
    final repository = SqliteAlarmRepository(
      AppDatabase(databaseName: 'wakeproof_alarm_test.db'),
    );
    final alarm = Alarm(
      id: '3',
      hour: 6,
      minute: 30,
      repeatDays: const [1, 2, 3, 4, 5],
      label: 'Morning',
      enabled: true,
      difficulty: AlarmDifficulty.normal,
      createdAt: DateTime(2026, 5, 13),
    );

    await repository.saveAlarm(alarm);
    await repository.setAlarmEnabled(alarm.id, false);

    final saved = await repository.getAlarms();
    expect(saved.single.enabled, isFalse);
  });
}
