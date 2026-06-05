class VerificationResult {
  const VerificationResult({
    required this.passed,
    this.failureReason,
    this.durationMs,
  });

  final bool passed;
  final String? failureReason;
  final int? durationMs;
}
