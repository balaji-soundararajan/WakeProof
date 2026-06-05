import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/method_channels.dart';
import '../domain/verification_engine.dart';
import '../domain/verification_state.dart';

class PlatformVerificationEngine implements VerificationEngine {
  final MethodChannel _channel = const MethodChannel(verificationChannelName);

  @override
  Future<void> dispose() {
    return _channel.invokeMethod<void>('disposeVerificationSession');
  }

  @override
  Future<VerificationSnapshot> processCapture(String imagePath) async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'analyzeVerificationFrame',
      {'imagePath': imagePath},
    );
    if (result == null) {
      return const VerificationSnapshot(
        phase: VerificationPhase.failed,
        faceDetected: false,
        eyesOpen: false,
        eyesClosed: false,
        blinkDetected: false,
        failureReason: 'No verification result returned.',
      );
    }
    return VerificationSnapshot.fromMap(result);
  }

  @override
  Future<VerificationSnapshot> processFrame(CameraImage frame) {
    throw UnimplementedError(
      'WakeProof Sprint 1 uses native analysis of captured still frames.',
    );
  }

  @override
  Future<void> resetSession() {
    return _channel.invokeMethod<void>('resetVerificationSession');
  }

  @override
  Future<void> startSession() {
    return _channel.invokeMethod<void>('startVerificationSession');
  }
}
