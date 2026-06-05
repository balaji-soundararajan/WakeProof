import 'package:flutter_test/flutter_test.dart';
import 'package:wakeproof/features/verification/domain/verification_state.dart';

void main() {
  test('fromMap builds a passed verification snapshot', () {
    final snapshot = VerificationSnapshot.fromMap({
      'phase': 'passed',
      'faceDetected': true,
      'eyesOpen': true,
      'blinkDetected': true,
    });

    expect(snapshot.phase, VerificationPhase.passed);
    expect(snapshot.passed, isTrue);
    expect(snapshot.faceDetected, isTrue);
  });

  test('copyWith preserves values that are not replaced', () {
    const initial = VerificationSnapshot(
      phase: VerificationPhase.blinkPrompt,
      faceDetected: true,
      eyesOpen: true,
      eyesClosed: false,
      blinkDetected: false,
    );

    final updated = initial.copyWith(blinkDetected: true);

    expect(updated.phase, VerificationPhase.blinkPrompt);
    expect(updated.faceDetected, isTrue);
    expect(updated.blinkDetected, isTrue);
  });
}
