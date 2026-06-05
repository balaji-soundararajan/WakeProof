import 'package:camera/camera.dart';

import 'verification_state.dart';

abstract class VerificationEngine {
  Future<void> startSession();
  Future<VerificationSnapshot> processFrame(CameraImage frame);
  Future<VerificationSnapshot> processCapture(String imagePath);
  Future<void> resetSession();
  Future<void> dispose();
}
