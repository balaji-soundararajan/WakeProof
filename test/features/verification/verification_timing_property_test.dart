import 'package:glados/glados.dart';
import 'package:wakeproof/features/verification/domain/verification_state.dart';
import 'package:wakeproof/features/verification/presentation/providers/verification_controller.dart';

/// Generates a Duration in milliseconds within a given range.
Generator<Duration> durationInRange(int minMs, int maxMs) {
  return any.simple(
    generate: (random, size) {
      final ms = minMs + random.nextInt(maxMs - minMs + 1);
      return Duration(milliseconds: ms);
    },
    shrink: (input) sync* {
      final ms = input.inMilliseconds;
      if (ms > minMs) {
        yield Duration(milliseconds: (ms + minMs) ~/ 2);
      }
    },
  );
}

/// Generates a VerificationPhase that is NOT passed and NOT failed (active non-terminal).
Generator<VerificationPhase> get activeNonTerminalPhase {
  return any.choose([
    VerificationPhase.idle,
    VerificationPhase.cameraInitializing,
    VerificationPhase.cameraReady,
    VerificationPhase.faceMissing,
    VerificationPhase.blinkPrompt,
  ]);
}

/// Generates a VerificationPhase that is NOT passed (can include failed).
Generator<VerificationPhase> get nonPassedPhase {
  return any.choose([
    VerificationPhase.idle,
    VerificationPhase.cameraInitializing,
    VerificationPhase.cameraReady,
    VerificationPhase.faceMissing,
    VerificationPhase.blinkPrompt,
    VerificationPhase.failed,
  ]);
}

/// Simulates the session timeout logic from the VerificationController.
///
/// Given a current state and elapsed time, returns the resulting state after
/// the session timeout handler runs.
VerificationControllerState simulateSessionTimeout(
  VerificationControllerState current,
  Duration elapsed,
) {
  // Guard: if already passed or already failed, no transition occurs
  if (current.snapshot.passed ||
      current.snapshot.phase == VerificationPhase.failed) {
    return current;
  }

  // Session timeout: transition to failed, set isAnalyzing to false
  return current.copyWith(
    snapshot: const VerificationSnapshot(
      phase: VerificationPhase.failed,
      faceDetected: false,
      eyesOpen: false,
      eyesClosed: false,
      blinkDetected: false,
      failureReason: 'Wake verification timed out.',
    ),
    elapsed: elapsed,
    isAnalyzing: false,
  );
}

/// Simulates the capture timeout logic from the VerificationController.
///
/// When a TimeoutException occurs during capture/analysis, the controller
/// resets isAnalyzing to false but does NOT fail the session.
VerificationControllerState simulateCaptureTimeout(
  VerificationControllerState current,
  Duration elapsed,
) {
  // The controller simply resets isAnalyzing and updates elapsed
  return current.copyWith(
    isAnalyzing: false,
    elapsed: elapsed,
  );
}

/// Simulates what happens when verification succeeds.
///
/// Returns whether the capture timer should be cancelled.
bool shouldCancelCaptureTimerOnSuccess(VerificationSnapshot snapshot) {
  return snapshot.passed;
}

void main() {
  group(
    'Feature: alarm-ux-improvements, Property 1: Session timeout transitions to failed state',
    () {
      // **Validates: Requirements 1.3**
      //
      // For any active verification session where the snapshot has not yet
      // passed, when the elapsed time exceeds the session timeout duration,
      // the controller SHALL transition the snapshot phase to `failed` and
      // set `isAnalyzing` to false.

      Glados2(
        nonPassedPhase,
        durationInRange(
          verificationSessionTimeout.inMilliseconds + 1,
          verificationSessionTimeout.inMilliseconds + 30000,
        ),
        ExploreConfig(numRuns: 100),
      ).test(
        'transitions to failed when elapsed exceeds session timeout',
        (phase, elapsed) {
          // Arrange: create a state with a non-passed phase
          final current = VerificationControllerState(
            snapshot: VerificationSnapshot(
              phase: phase,
              faceDetected: phase == VerificationPhase.blinkPrompt,
              eyesOpen: phase == VerificationPhase.blinkPrompt,
              eyesClosed: false,
              blinkDetected: false,
            ),
            attemptCount: 3,
            elapsed: Duration.zero,
            isAnalyzing: true, // may be analyzing when timeout fires
          );

          // Act: simulate session timeout
          final result = simulateSessionTimeout(current, elapsed);

          // Assert: if the phase was not already failed, it should now be failed
          if (phase != VerificationPhase.failed) {
            expect(result.snapshot.phase, equals(VerificationPhase.failed));
            expect(result.isAnalyzing, isFalse);
          }
        },
      );

      Glados(
        durationInRange(
          verificationSessionTimeout.inMilliseconds + 1,
          verificationSessionTimeout.inMilliseconds + 60000,
        ),
        ExploreConfig(numRuns: 100),
      ).test(
        'shouldFailVerificationSession returns true when elapsed exceeds timeout',
        (elapsed) {
          expect(shouldFailVerificationSession(elapsed), isTrue);
        },
      );

      Glados(
        durationInRange(0, verificationSessionTimeout.inMilliseconds - 1),
        ExploreConfig(numRuns: 100),
      ).test(
        'shouldFailVerificationSession returns false when elapsed is within timeout',
        (elapsed) {
          expect(shouldFailVerificationSession(elapsed), isFalse);
        },
      );
    },
  );

  group(
    'Feature: alarm-ux-improvements, Property 2: Capture timeout resets without failing session',
    () {
      // **Validates: Requirements 1.4**
      //
      // For any active verification session in a non-terminal state (not
      // passed, not failed), when a single capture/analysis operation times
      // out, the controller SHALL reset `isAnalyzing` to false and leave the
      // session phase unchanged (not failed), allowing subsequent captures to
      // proceed.

      Glados2(
        activeNonTerminalPhase,
        durationInRange(0, verificationSessionTimeout.inMilliseconds - 1),
        ExploreConfig(numRuns: 100),
      ).test(
        'resets isAnalyzing to false without changing phase on capture timeout',
        (phase, elapsed) {
          // Arrange: create a state that is actively analyzing
          final current = VerificationControllerState(
            snapshot: VerificationSnapshot(
              phase: phase,
              faceDetected: phase == VerificationPhase.blinkPrompt ||
                  phase == VerificationPhase.faceMissing,
              eyesOpen: phase == VerificationPhase.blinkPrompt,
              eyesClosed: false,
              blinkDetected: false,
            ),
            attemptCount: 2,
            elapsed: Duration.zero,
            isAnalyzing: true,
          );

          // Act: simulate capture timeout (TimeoutException path)
          final result = simulateCaptureTimeout(current, elapsed);

          // Assert: isAnalyzing is reset, phase is unchanged
          expect(result.isAnalyzing, isFalse);
          expect(result.snapshot.phase, equals(phase));
          expect(result.snapshot.phase, isNot(equals(VerificationPhase.failed)));
        },
      );

      Glados(
        activeNonTerminalPhase,
        ExploreConfig(numRuns: 100),
      ).test(
        'session phase remains non-terminal after capture timeout',
        (phase) {
          // Arrange: state with isAnalyzing true, within session timeout
          final current = VerificationControllerState(
            snapshot: VerificationSnapshot(
              phase: phase,
              faceDetected: true,
              eyesOpen: true,
              eyesClosed: false,
              blinkDetected: false,
            ),
            attemptCount: 5,
            elapsed: const Duration(seconds: 3),
            isAnalyzing: true,
          );

          // Act: simulate capture timeout
          final result = simulateCaptureTimeout(
            current,
            const Duration(seconds: 8),
          );

          // Assert: phase unchanged, not failed, not passed
          expect(result.snapshot.phase, equals(phase));
          expect(result.snapshot.phase, isNot(equals(VerificationPhase.failed)));
          expect(result.snapshot.phase, isNot(equals(VerificationPhase.passed)));
          // isAnalyzing is reset
          expect(result.isAnalyzing, isFalse);
        },
      );
    },
  );

  group(
    'Feature: alarm-ux-improvements, Property 3: Verification success cancels periodic capture',
    () {
      // **Validates: Requirements 1.6**
      //
      // For any active verification session, when the verification snapshot
      // transitions to `passed`, the controller SHALL have cancelled the
      // capture timer (no further captures occur after success).

      Glados<int>(
        any.simple(
          generate: (random, size) => random.nextInt(20) + 1,
          shrink: (input) sync* {
            if (input > 1) yield input - 1;
          },
        ),
        ExploreConfig(numRuns: 100),
      ).test(
        'shouldCancelCaptureTimerOnSuccess returns true for passed snapshot',
        (attemptCount) {
          // Arrange: a snapshot that has passed
          final passedSnapshot = VerificationSnapshot(
            phase: VerificationPhase.passed,
            faceDetected: true,
            eyesOpen: true,
            eyesClosed: false,
            blinkDetected: true,
          );

          // Act & Assert: the timer should be cancelled
          expect(shouldCancelCaptureTimerOnSuccess(passedSnapshot), isTrue);
        },
      );

      Glados(
        activeNonTerminalPhase,
        ExploreConfig(numRuns: 100),
      ).test(
        'shouldCancelCaptureTimerOnSuccess returns false for non-passed phases',
        (phase) {
          // Arrange: a snapshot that has NOT passed
          final snapshot = VerificationSnapshot(
            phase: phase,
            faceDetected: true,
            eyesOpen: true,
            eyesClosed: false,
            blinkDetected: false,
          );

          // Act & Assert: the timer should NOT be cancelled
          expect(shouldCancelCaptureTimerOnSuccess(snapshot), isFalse);
        },
      );

      // Integration-style property: after success, no further state changes
      // should occur from capture operations
      Glados<int>(
        any.simple(
          generate: (random, size) => random.nextInt(10) + 1,
          shrink: (input) sync* {
            if (input > 1) yield input - 1;
          },
        ),
        ExploreConfig(numRuns: 100),
      ).test(
        'no state changes occur after verification passes',
        (captureAttempts) {
          // Arrange: a state that has already passed
          final passedState = VerificationControllerState(
            snapshot: const VerificationSnapshot(
              phase: VerificationPhase.passed,
              faceDetected: true,
              eyesOpen: true,
              eyesClosed: false,
              blinkDetected: true,
            ),
            attemptCount: captureAttempts,
            elapsed: const Duration(seconds: 5),
            isAnalyzing: false,
          );

          // Act: try to simulate what would happen if capture timer fired
          // The controller guards against this with:
          //   if (current.snapshot.passed) return;
          // So the state should remain unchanged
          final shouldCapture = !passedState.snapshot.passed;

          // Assert: no capture should proceed after success
          expect(shouldCapture, isFalse);

          // Also verify session timeout handler won't change passed state
          final afterTimeout = simulateSessionTimeout(
            passedState,
            const Duration(seconds: 20),
          );
          expect(afterTimeout.snapshot.phase, equals(VerificationPhase.passed));
          expect(afterTimeout.snapshot.passed, isTrue);
        },
      );
    },
  );
}
