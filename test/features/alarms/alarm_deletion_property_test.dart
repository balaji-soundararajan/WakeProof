import 'package:glados/glados.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakeproof/features/alarms/data/sqlite_alarm_repository.dart';
import 'package:wakeproof/features/alarms/domain/alarm.dart';
import 'package:wakeproof/features/alarms/domain/alarm_difficulty.dart';
import 'package:wakeproof/shared/services/app_database.dart';

/// Generates a UUID-like string for alarm IDs.
String _generateId(Random random) {
  const chars = '0123456789abcdef';
  final segments = [8, 4, 4, 4, 12];
  return segments
      .map(
        (len) => List.generate(
          len,
          (_) => chars[random.nextInt(chars.length)],
        ).join(),
      )
      .join('-');
}

/// Generates a valid Alarm instance.
Generator<Alarm> get validAlarm {
  return any.simple(
    generate: (random, size) {
      final id = _generateId(random);
      final hour = random.nextInt(24);
      final minute = random.nextInt(60);
      final days = <int>[];
      for (var d = 1; d <= 7; d++) {
        if (random.nextBool()) days.add(d);
      }
      final labelLength = random.nextInt(20) + 1;
      final label = List.generate(
        labelLength,
        (_) => String.fromCharCode(65 + random.nextInt(26)),
      ).join();

      return Alarm(
        id: id,
        hour: hour,
        minute: minute,
        repeatDays: days,
        label: label,
        enabled: random.nextBool(),
        difficulty: AlarmDifficulty.normal,
        createdAt: DateTime(
          2024 + random.nextInt(3),
          1 + random.nextInt(12),
          1 + random.nextInt(28),
        ),
      );
    },
    shrink: (input) sync* {},
  );
}

void main() {
  late SqliteAlarmRepository repository;
  late AppDatabase appDatabase;
  int testCounter = 0;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    testCounter++;
    final dbName = 'wakeproof_deletion_prop_test_$testCounter.db';
    final dbPath = await getDatabasesPath();
    await deleteDatabase(path.join(dbPath, dbName));
    appDatabase = AppDatabase(databaseName: dbName);
    repository = SqliteAlarmRepository(appDatabase);
  });

  tearDown(() async {
    final dbPath = await getDatabasesPath();
    final dbName = 'wakeproof_deletion_prop_test_$testCounter.db';
    await deleteDatabase(path.join(dbPath, dbName));
  });

  group(
    'Feature: alarm-ux-improvements, Property 4: Alarm deletion round-trip',
    () {
      // **Validates: Requirements 2.1**
      //
      // For any valid alarm that has been saved to the repository, calling
      // `deleteAlarm` with that alarm's ID SHALL result in the alarm no longer
      // being returned by `getAlarms()`.

      Glados(
        validAlarm,
        ExploreConfig(numRuns: 100),
      ).test(
        'saved alarm is no longer returned by getAlarms after deleteAlarm',
        (alarm) async {
          // Arrange: save the alarm to the repository
          await repository.saveAlarm(alarm);

          // Verify it was saved
          final alarmsBeforeDelete = await repository.getAlarms();
          expect(
            alarmsBeforeDelete.any((a) => a.id == alarm.id),
            isTrue,
            reason: 'Alarm should exist after saving',
          );

          // Act: delete the alarm
          await repository.deleteAlarm(alarm.id);

          // Assert: alarm is no longer returned by getAlarms()
          final alarmsAfterDelete = await repository.getAlarms();
          expect(
            alarmsAfterDelete.any((a) => a.id == alarm.id),
            isFalse,
            reason:
                'Alarm with id "${alarm.id}" should not be present after deletion',
          );
        },
      );
    },
  );
}
