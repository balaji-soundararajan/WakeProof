import 'verification_result.dart';
import 'wake_session.dart';

abstract class WakeSessionRepository {
  Future<WakeSession> startSession({
    required String alarmId,
    required DateTime triggeredAt,
    required String platform,
  });

  Future<void> completeSession({
    required String sessionId,
    required VerificationResult verificationResult,
    required int attemptCount,
    required DateTime completedAt,
  });

  Future<List<WakeSession>> getRecentSessions(int limit);
}
