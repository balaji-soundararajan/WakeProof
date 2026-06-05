import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_router.dart';
import '../../../alarms/presentation/providers/alarm_providers.dart';
import '../../../wake_session/domain/verification_result.dart';
import '../../../wake_session/presentation/active_wake_flow.dart';
import '../../../wake_session/presentation/screens/wake_success_screen.dart';
import '../../domain/verification_state.dart';
import '../providers/verification_controller.dart';

class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key, required this.data});

  final VerificationRouteData data;

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  bool _completed = false;
  bool _failureRecorded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final existingFlow = ref.read(activeWakeFlowProvider);
      if (existingFlow?.wakeSessionId != widget.data.wakeSessionId) {
        ref.read(activeWakeFlowProvider.notifier).state = ActiveWakeFlow(
          trigger: widget.data.trigger,
          wakeSessionId: widget.data.wakeSessionId,
        );
      }
      unawaited(
        ref
            .read(
              verificationControllerProvider(
                widget.data.wakeSessionId,
              ).notifier,
            )
            .initialize(),
      );
    });
  }

  Future<void> _handleSuccess(VerificationControllerState state) async {
    if (_completed) {
      return;
    }
    _completed = true;
    await ref.read(platformAlarmClientProvider).stopRinging();
    final verificationResult = VerificationResult(
      passed: true,
      durationMs: state.elapsed.inMilliseconds,
    );
    await ref
        .read(wakeSessionRepositoryProvider)
        .completeSession(
          sessionId: widget.data.wakeSessionId,
          verificationResult: verificationResult,
          attemptCount: state.attemptCount,
          completedAt: DateTime.now(),
        );

    // Auto-disable once alarms after they fire so they don't re-appear as
    // active on the home screen or get re-scheduled on the next app launch.
    final alarmId = widget.data.trigger.alarmId;
    final alarms = await ref.read(alarmRepositoryProvider).getAlarms();
    final firedAlarm = alarms.where((a) => a.id == alarmId).firstOrNull;
    if (firedAlarm != null && firedAlarm.repeatDays.isEmpty && firedAlarm.enabled) {
      await ref
          .read(alarmListControllerProvider.notifier)
          .setEnabled(firedAlarm, false);
    }

    clearActiveWakeFlow(ref);
    if (!mounted) {
      return;
    }
    context.go(
      AppRoutes.success,
      extra: WakeSuccessRouteData(
        label: widget.data.trigger.label,
        completedAt: DateTime.now(),
      ),
    );
  }

  Future<void> _handleFailure(VerificationControllerState state) async {
    if (_failureRecorded || _completed) {
      return;
    }
    _failureRecorded = true;
    final failureReason =
        state.snapshot.failureReason ?? 'Wake verification failed.';
    await ref
        .read(wakeSessionRepositoryProvider)
        .completeSession(
          sessionId: widget.data.wakeSessionId,
          verificationResult: VerificationResult(
            passed: false,
            failureReason: failureReason,
            durationMs: state.elapsed.inMilliseconds,
          ),
          attemptCount: state.attemptCount,
          completedAt: DateTime.now(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final verificationState = ref.watch(
      verificationControllerProvider(widget.data.wakeSessionId),
    );
    ref.listen(verificationControllerProvider(widget.data.wakeSessionId), (
      _,
      next,
    ) {
      final value = next.valueOrNull;
      if (value == null) {
        return;
      }
      if (value.snapshot.passed) {
        unawaited(_handleSuccess(value));
      } else if (value.snapshot.phase == VerificationPhase.failed) {
        unawaited(_handleFailure(value));
      }
    });

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(title: const Text('Wake Verification')),
        body: verificationState.when(
          data: (value) => _VerificationBody(
            state: value,
            onRetry: () {
              setState(() => _failureRecorded = false);
              ref
                  .read(
                    verificationControllerProvider(
                      widget.data.wakeSessionId,
                    ).notifier,
                  )
                  .reset();
            },
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('$error')),
        ),
      ),
    );
  }
}

class _VerificationBody extends StatelessWidget {
  const _VerificationBody({required this.state, required this.onRetry});

  final VerificationControllerState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final snapshot = state.snapshot;
    final cameraController = state.cameraController;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Color(0xFF11192C)),
                child:
                    cameraController != null &&
                        cameraController.value.isInitialized
                    ? CameraPreview(cameraController)
                    : const Center(child: CircularProgressIndicator()),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _StatusCard(
            title: _headline(snapshot.phase),
            subtitle: snapshot.failureReason ?? _subtitle(snapshot),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _StatusRow(
                    label: 'Camera ready',
                    completed: cameraController?.value.isInitialized ?? false,
                  ),
                  _StatusRow(
                    label: 'Face detected',
                    completed: snapshot.faceDetected,
                  ),
                  _StatusRow(label: 'Eyes open', completed: snapshot.eyesOpen),
                  _StatusRow(
                    label: 'Eyes closed (hold)',
                    completed: snapshot.eyesClosed,
                  ),
                  _StatusRow(
                    label: 'Blink detected',
                    completed: snapshot.blinkDetected,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Attempts: ${state.attemptCount} • ${state.elapsed.inSeconds}s',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (snapshot.phase == VerificationPhase.failed) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Retry Verification'),
            ),
          ],
        ],
      ),
    );
  }

  String _headline(VerificationPhase phase) {
    switch (phase) {
      case VerificationPhase.cameraInitializing:
        return 'Starting camera...';
      case VerificationPhase.cameraReady:
        return 'Look into the camera';
      case VerificationPhase.faceMissing:
        return 'Face not locked yet';
      case VerificationPhase.blinkPrompt:
        return 'Blink once to prove you are awake';
      case VerificationPhase.passed:
        return 'Wake confirmed';
      case VerificationPhase.failed:
        return 'Wake verification incomplete';
      case VerificationPhase.idle:
        return 'Preparing verification';
    }
  }

  String _subtitle(VerificationSnapshot snapshot) {
    switch (snapshot.phase) {
      case VerificationPhase.faceMissing:
        return 'Center your face in the frame.';
      case VerificationPhase.blinkPrompt:
        // Give step-by-step coaching based on current eye state.
        if (snapshot.eyesClosed) {
          return 'Good — now open your eyes!';
        } else if (snapshot.eyesOpen) {
          return 'Eyes detected. Close them fully, then open.';
        }
        return 'Keep your eyes open, then blink once.';
      case VerificationPhase.passed:
        return 'Alarm is stopping now.';
      case VerificationPhase.failed:
        return 'Alarm is still active. Try again.';
      case VerificationPhase.cameraReady:
      case VerificationPhase.cameraInitializing:
      case VerificationPhase.idle:
        return 'WakeProof is checking face presence and blink state.';
    }
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(subtitle, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.completed});

  final String label;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            completed ? Icons.check_circle : Icons.radio_button_unchecked,
            color: completed ? Colors.greenAccent : Colors.white54,
          ),
          const SizedBox(width: 10),
          Text(label),
        ],
      ),
    );
  }
}
