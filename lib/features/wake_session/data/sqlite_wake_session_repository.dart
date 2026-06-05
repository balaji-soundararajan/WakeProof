import 'package:sqflite/sqflite.dart';

import '../../../shared/services/app_database.dart';
import '../domain/verification_result.dart';
import '../domain/wake_session.dart';
import '../domain/wake_session_repository.dart';

class SqliteWakeSessionRepository implements WakeSessionRepository {
  SqliteWakeSessionRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  @override
  Future<void> completeSession({
    required String sessionId,
    required VerificationResult verificationResult,
    required int attemptCount,
    required DateTime completedAt,
  }) async {
    final db = await _appDatabase.database;
    await db.update(
      'wake_sessions',
      {
        'completed_at': completedAt.toIso8601String(),
        'attempt_count': attemptCount,
        'passed': verificationResult.passed ? 1 : 0,
        'failure_reason': verificationResult.failureReason,
        'duration_ms': verificationResult.durationMs,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  @override
  Future<List<WakeSession>> getRecentSessions(int limit) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'wake_sessions',
      orderBy: 'triggered_at DESC',
      limit: limit,
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<WakeSession> startSession({
    required String alarmId,
    required DateTime triggeredAt,
    required String platform,
  }) async {
    final db = await _appDatabase.database;
    final session = WakeSession(
      id: '${alarmId}_${triggeredAt.microsecondsSinceEpoch}',
      alarmId: alarmId,
      triggeredAt: triggeredAt,
      completedAt: null,
      verificationResult: null,
      attemptCount: 0,
      platform: platform,
    );

    await db.insert('wake_sessions', {
      'id': session.id,
      'alarm_id': session.alarmId,
      'triggered_at': session.triggeredAt.toIso8601String(),
      'completed_at': null,
      'attempt_count': session.attemptCount,
      'passed': null,
      'failure_reason': null,
      'duration_ms': null,
      'platform': session.platform,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return session;
  }

  WakeSession _fromRow(Map<String, Object?> row) {
    final passedValue = row['passed'];
    return WakeSession(
      id: row['id'] as String,
      alarmId: row['alarm_id'] as String,
      triggeredAt: DateTime.parse(row['triggered_at'] as String),
      completedAt: row['completed_at'] == null
          ? null
          : DateTime.parse(row['completed_at'] as String),
      verificationResult: passedValue == null
          ? null
          : VerificationResult(
              passed: (passedValue as num).toInt() == 1,
              failureReason: row['failure_reason'] as String?,
              durationMs: (row['duration_ms'] as num?)?.toInt(),
            ),
      attemptCount: (row['attempt_count'] as num).toInt(),
      platform: row['platform'] as String,
    );
  }
}
