import 'package:flutter_test/flutter_test.dart';
import 'package:wakeproof/features/verification/presentation/providers/verification_controller.dart';

void main() {
  group('shouldFailVerificationSession', () {
    test('returns false before the session timeout elapses', () {
      expect(shouldFailVerificationSession(const Duration(seconds: 10)), isFalse);
    });

    test('returns true after the session timeout elapses', () {
      expect(
        shouldFailVerificationSession(
          verificationSessionTimeout + const Duration(seconds: 1),
        ),
        isTrue,
      );
    });
  });
}
