import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/platform_verification_engine.dart';
import '../../domain/verification_engine.dart';
import '../../domain/verification_state.dart';

const verificationSessionTimeout = Duration(seconds: 15);
const verificationCaptureTimeout = Duration(seconds: 5);

final verificationEngineProvider = Provider<VerificationEngine>(
  (ref) => PlatformVerificationEngine(),
);

final verificationControllerProvider =
    AutoDisposeAsyncNotifierProviderFamily<
      VerificationController,
      VerificationControllerState,
      String
    >(VerificationController.new);

class VerificationControllerState {
  const VerificationControllerState({
    required this.snapshot,
    required this.attemptCount,
    required this.elapsed,
    required this.isAnalyzing,
    this.cameraController,
  });

  factory VerificationControllerState.initial() {
    return const VerificationControllerState(
      snapshot: VerificationSnapshot.idle(),
      attemptCount: 0,
      elapsed: Duration.zero,
      isAnalyzing: false,
      cameraController: null,
    );
  }

  final VerificationSnapshot snapshot;
  final int attemptCount;
  final Duration elapsed;
  final bool isAnalyzing;
  final CameraController? cameraController;

  VerificationControllerState copyWith({
    VerificationSnapshot? snapshot,
    int? attemptCount,
    Duration? elapsed,
    bool? isAnalyzing,
    CameraController? cameraController,
  }) {
    return VerificationControllerState(
      snapshot: snapshot ?? this.snapshot,
      attemptCount: attemptCount ?? this.attemptCount,
      elapsed: elapsed ?? this.elapsed,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      cameraController: cameraController ?? this.cameraController,
    );
  }
}

class VerificationController
    extends
        AutoDisposeFamilyAsyncNotifier<VerificationControllerState, String> {
  CameraController? _cameraController;
  Timer? _captureTimer;
  Timer? _sessionTimeoutTimer;
  DateTime? _sessionStartedAt;
  /// Synchronous guard that prevents overlapping capture+analysis cycles.
  /// Using a plain bool (rather than the Riverpod isAnalyzing state) avoids
  /// the async-hop race where the periodic timer fires before the state update
  /// is reflected.
  bool _pendingCapture = false;

  @override
  Future<VerificationControllerState> build(String arg) async {
    ref.onDispose(() async {
      _captureTimer?.cancel();
      _sessionTimeoutTimer?.cancel();
      await _cameraController?.dispose();
      // Only reset the session state — do NOT dispose the engine since it's a
      // singleton that outlives individual verification controllers.
      await ref.read(verificationEngineProvider).resetSession();
    });
    return VerificationControllerState.initial();
  }

  Future<void> initialize() async {
    state = const AsyncLoading();
    try {
      final engine = ref.read(verificationEngineProvider);
      await engine.startSession();
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        state = AsyncError(
          Exception('No cameras available on this device'),
          StackTrace.current,
        );
        return;
      }
      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      _cameraController = controller;
      _sessionStartedAt = DateTime.now();
      _startSessionTimeoutTimer();
      state = AsyncData(
        VerificationControllerState.initial().copyWith(
          snapshot: const VerificationSnapshot(
            phase: VerificationPhase.cameraReady,
            faceDetected: false,
            eyesOpen: false,
            eyesClosed: false,
            blinkDetected: false,
          ),
          cameraController: controller,
        ),
      );
      // 400 ms gives ~2× better coverage of a blink (~150–400 ms duration)
      // compared with the previous 700 ms interval.
      _captureTimer = Timer.periodic(
        const Duration(milliseconds: 400),
        (_) => unawaited(_captureAndAnalyze()),
      );
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> reset() async {
    _captureTimer?.cancel();
    _sessionTimeoutTimer?.cancel();
    _pendingCapture = false;
    // Dispose the previous camera controller before re-initializing
    final oldController = _cameraController;
    _cameraController = null;
    await oldController?.dispose();
    await ref.read(verificationEngineProvider).resetSession();
    await initialize();
  }

  void _startSessionTimeoutTimer() {
    _sessionTimeoutTimer?.cancel();
    _sessionTimeoutTimer = Timer(
      verificationSessionTimeout,
      () => unawaited(_handleSessionTimeout()),
    );
  }

  Future<void> _handleSessionTimeout() async {
    final current = state.valueOrNull;
    final controller = _cameraController;
    if (current == null ||
        controller == null ||
        current.snapshot.passed ||
        current.snapshot.phase == VerificationPhase.failed) {
      return;
    }

    _captureTimer?.cancel();
    final elapsed = DateTime.now().difference(_sessionStartedAt!);
    state = AsyncData(
      current.copyWith(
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
        cameraController: controller,
      ),
    );
  }

  Future<void> _captureAndAnalyze() async {
    final current = state.valueOrNull;
    final controller = _cameraController;
    // _pendingCapture is a synchronous bool checked before any async hop,
    // preventing a second cycle from starting while the first is in-flight.
    if (_pendingCapture ||
        current == null ||
        controller == null ||
        current.snapshot.passed ||
        current.snapshot.phase == VerificationPhase.failed ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }
    _pendingCapture = true;

    if (_sessionStartedAt != null &&
        DateTime.now().difference(_sessionStartedAt!) >
            verificationSessionTimeout) {
      _pendingCapture = false;
      await _handleSessionTimeout();
      return;
    }

    state = AsyncData(current.copyWith(isAnalyzing: true));
    try {
      final picture = await controller
          .takePicture()
          .timeout(verificationCaptureTimeout);
      final snapshot = await ref
          .read(verificationEngineProvider)
          .processCapture(picture.path)
          .timeout(verificationCaptureTimeout);
      await File(picture.path).delete().catchError((_) => File(picture.path));
      final elapsed = DateTime.now().difference(_sessionStartedAt!);
      final attemptCount = current.attemptCount + 1;
      final updated = current.copyWith(
        snapshot: snapshot,
        attemptCount: attemptCount,
        elapsed: elapsed,
        isAnalyzing: false,
        cameraController: controller,
      );
      state = AsyncData(updated);
      _pendingCapture = false;

      if (snapshot.passed) {
        _captureTimer?.cancel();
        _sessionTimeoutTimer?.cancel();
      } else if (elapsed > verificationSessionTimeout) {
        await _handleSessionTimeout();
      }
    } on TimeoutException {
      final elapsed = DateTime.now().difference(_sessionStartedAt!);
      _pendingCapture = false;
      state = AsyncData(
        current.copyWith(
          isAnalyzing: false,
          elapsed: elapsed,
          cameraController: controller,
        ),
      );
      if (elapsed > verificationSessionTimeout) {
        await _handleSessionTimeout();
      }
    } catch (error) {
      _pendingCapture = false;
      _captureTimer?.cancel();
      _sessionTimeoutTimer?.cancel();
      state = AsyncData(
        current.copyWith(
          snapshot: VerificationSnapshot(
            phase: VerificationPhase.failed,
            faceDetected: false,
            eyesOpen: false,
            eyesClosed: false,
            blinkDetected: false,
            failureReason: '$error',
          ),
          isAnalyzing: false,
          cameraController: controller,
        ),
      );
    }
  }
}

/// Visible for testing.
bool shouldFailVerificationSession(Duration elapsed) {
  return elapsed > verificationSessionTimeout;
}
