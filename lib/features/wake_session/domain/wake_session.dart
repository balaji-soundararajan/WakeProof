import 'verification_result.dart';

class WakeSession {
  const WakeSession({
    required this.id,
    required this.alarmId,
    required this.triggeredAt,
    required this.completedAt,
    required this.verificationResult,
    required this.attemptCount,
    required this.platform,
  });

  final String id;
  final String alarmId;
  final DateTime triggeredAt;
  final DateTime? completedAt;
  final VerificationResult? verificationResult;
  final int attemptCount;
  final String platform;
}
