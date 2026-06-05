enum VerificationPhase {
  idle,
  cameraInitializing,
  cameraReady,
  faceMissing,
  blinkPrompt,
  passed,
  failed,
}

class VerificationSnapshot {
  const VerificationSnapshot({
    required this.phase,
    required this.faceDetected,
    required this.eyesOpen,
    required this.eyesClosed,
    required this.blinkDetected,
    this.failureReason,
  });

  const VerificationSnapshot.idle()
    : phase = VerificationPhase.idle,
      faceDetected = false,
      eyesOpen = false,
      eyesClosed = false,
      blinkDetected = false,
      failureReason = null;

  final VerificationPhase phase;
  final bool faceDetected;
  /// True when the native layer has confirmed eyes are closed (but blink not
  /// yet completed). Use this to coach the user with "Now open your eyes!".
  final bool eyesClosed;
  final bool eyesOpen;
  final bool blinkDetected;
  final String? failureReason;

  bool get passed => phase == VerificationPhase.passed;

  VerificationSnapshot copyWith({
    VerificationPhase? phase,
    bool? faceDetected,
    bool? eyesOpen,
    bool? eyesClosed,
    bool? blinkDetected,
    String? failureReason,
  }) {
    return VerificationSnapshot(
      phase: phase ?? this.phase,
      faceDetected: faceDetected ?? this.faceDetected,
      eyesOpen: eyesOpen ?? this.eyesOpen,
      eyesClosed: eyesClosed ?? this.eyesClosed,
      blinkDetected: blinkDetected ?? this.blinkDetected,
      failureReason: failureReason,
    );
  }

  factory VerificationSnapshot.fromMap(Map<Object?, Object?> map) {
    final phaseName = map['phase'] as String? ?? 'failed';
    return VerificationSnapshot(
      phase: VerificationPhase.values.firstWhere(
        (value) => value.name == phaseName,
        orElse: () => VerificationPhase.failed,
      ),
      faceDetected: map['faceDetected'] as bool? ?? false,
      eyesOpen: map['eyesOpen'] as bool? ?? false,
      eyesClosed: map['eyesClosed'] as bool? ?? false,
      blinkDetected: map['blinkDetected'] as bool? ?? false,
      failureReason: map['failureReason'] as String?,
    );
  }
}
