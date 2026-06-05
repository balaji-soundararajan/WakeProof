import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakeproof/features/wake_session/data/sqlite_wake_session_repository.dart';
import 'package:wakeproof/features/wake_session/domain/verification_result.dart';
import 'package:wakeproof/shared/services/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<void> resetDb() async {
    final dbPath = await getDatabasesPath();
    await deleteDatabase(path.join(dbPath, 'wakeproof_sessions_test.db'));
  }

  setUp(resetDb);
  tearDown(resetDb);

  test('records and completes wake sessions', () async {
    final repository = SqliteWakeSessionRepository(
      AppDatabase(databaseName: 'wakeproof_sessions_test.db'),
    );
    final started = await repository.startSession(
      alarmId: 'alarm-1',
      triggeredAt: DateTime(2026, 5, 13, 6, 30),
      platform: 'android',
    );

    await repository.completeSession(
      sessionId: started.id,
      verificationResult: const VerificationResult(
        passed: true,
        durationMs: 3200,
      ),
      attemptCount: 2,
      completedAt: DateTime(2026, 5, 13, 6, 31),
    );

    final sessions = await repository.getRecentSessions(10);

    expect(sessions, hasLength(1));
    expect(sessions.single.verificationResult?.passed, isTrue);
    expect(sessions.single.attemptCount, 2);
    expect(sessions.single.completedAt, DateTime(2026, 5, 13, 6, 31));
  });
}
