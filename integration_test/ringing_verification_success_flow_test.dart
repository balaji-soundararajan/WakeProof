import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wakeproof/core/routing/app_router.dart';
import 'package:wakeproof/features/alarms/domain/alarm_trigger_context.dart';
import 'package:wakeproof/features/alarms/presentation/screens/home_screen.dart';
import 'package:wakeproof/features/alarms/presentation/screens/ringing_screen.dart';
import 'package:wakeproof/features/verification/domain/verification_state.dart';
import 'package:wakeproof/features/verification/presentation/providers/verification_controller.dart';
import 'package:wakeproof/features/verification/presentation/screens/verification_screen.dart';
import 'package:wakeproof/features/wake_session/data/sqlite_wake_session_repository.dart';
import 'package:wakeproof/features/wake_session/presentation/screens/wake_success_screen.dart';
import 'package:wakeproof/shared/services/app_database.dart';

import 'test_support/test_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('moves from ringing to verification to success and back home', (
    tester,
  ) async {
    const databaseName = 'wakeproof_ringing_verification_success_flow_test.db';
    await resetTestDatabase(databaseName);
    addTearDown(() => resetTestDatabase(databaseName));

    final appDatabase = AppDatabase(databaseName: databaseName);
    final wakeSessionRepository = SqliteWakeSessionRepository(appDatabase);
    final triggeredAt = DateTime(2026, 5, 18, 6, 30);
    final wakeSession = await wakeSessionRepository.startSession(
      alarmId: 'alarm-ring-1',
      triggeredAt: triggeredAt,
      platform: 'ios',
    );
    final trigger = AlarmTriggerContext(
      alarmId: 'alarm-ring-1',
      label: 'Wake up',
      scheduledAt: DateTime(2026, 5, 18, 6, 30),
      triggeredAt: triggeredAt,
      platform: 'ios',
    );
    final platformAlarmClient = FakePlatformAlarmClient(NoopAlarmRepository());

    await pumpWakeProofTestApp(
      tester,
      databaseName: databaseName,
      platformAlarmClient: platformAlarmClient,
      overrides: [
        goRouterProvider.overrideWithValue(
          _buildRingingFlowRouter(trigger, wakeSession.id),
        ),
        verificationControllerProvider.overrideWith(
          FakePassedVerificationController.new,
        ),
      ],
    );

    expect(find.text("I'm Awake"), findsOneWidget);
    expect(find.text('Wake up'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ringing_awake_button')));
    await tester.pumpAndSettle();

    expect(find.text('Wake confirmed'), findsOneWidget);
    expect(find.textContaining('Wake up stopped at'), findsOneWidget);
    expect(platformAlarmClient.stopRingingCount, 1);

    final sessions = await wakeSessionRepository.getRecentSessions(5);
    final completedSession = sessions.singleWhere(
      (session) => session.id == wakeSession.id,
    );
    expect(completedSession.verificationResult?.passed, isTrue);
    expect(completedSession.attemptCount, 1);
    expect(completedSession.completedAt, isNotNull);

    await tester.tap(find.byKey(const Key('success_return_home_button')));
    await tester.pumpAndSettle();

    expect(find.text('WakeProof'), findsOneWidget);
    expect(
      find.text('No alarms yet. Start with one reliable wake-up flow.'),
      findsOneWidget,
    );
  });
}

GoRouter _buildRingingFlowRouter(
  AlarmTriggerContext trigger,
  String wakeSessionId,
) {
  return GoRouter(
    initialLocation: AppRoutes.ringing,
    initialExtra: RingingRouteData(
      trigger: trigger,
      wakeSessionId: wakeSessionId,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.ringing,
        builder: (context, state) {
          final data = state.extra as RingingRouteData?;
          if (data == null) {
            return const HomeScreen();
          }
          return RingingScreen(data: data);
        },
      ),
      GoRoute(
        path: AppRoutes.verification,
        builder: (context, state) {
          final data = state.extra as VerificationRouteData?;
          if (data == null) {
            return const HomeScreen();
          }
          return VerificationScreen(data: data);
        },
      ),
      GoRoute(
        path: AppRoutes.success,
        builder: (context, state) {
          final data = state.extra as WakeSuccessRouteData?;
          if (data == null) {
            return const HomeScreen();
          }
          return WakeSuccessScreen(data: data);
        },
      ),
    ],
  );
}

class FakePassedVerificationController extends VerificationController {
  @override
  Future<VerificationControllerState> build(String arg) async {
    return VerificationControllerState.initial();
  }

  @override
  Future<void> initialize() async {
    state = AsyncData(
      VerificationControllerState.initial().copyWith(
        snapshot: const VerificationSnapshot(
          phase: VerificationPhase.passed,
          faceDetected: true,
          eyesOpen: true,
          eyesClosed: false,
          blinkDetected: true,
        ),
        attemptCount: 1,
        elapsed: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Future<void> reset() async {
    await initialize();
  }
}
