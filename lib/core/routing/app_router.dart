import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/alarms/domain/alarm.dart';
import '../../features/alarms/domain/alarm_trigger_context.dart';
import '../../features/alarms/presentation/screens/alarm_form_screen.dart';
import '../../features/alarms/presentation/screens/home_screen.dart';
import '../../features/alarms/presentation/screens/ringing_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/verification/presentation/screens/verification_screen.dart';
import '../../features/wake_session/presentation/active_wake_flow.dart';
import '../../features/wake_session/presentation/screens/bootstrap_screen.dart';
import '../../features/wake_session/presentation/screens/wake_success_screen.dart'
    show WakeSuccessRouteData, WakeSuccessScreen;
import 'wake_route_guard.dart';

abstract final class AppRoutes {
  static const bootstrap = '/';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const createAlarm = '/create-alarm';
  static const editAlarm = '/edit-alarm';
  static const ringing = '/ringing';
  static const verification = '/verification';
  static const success = '/success';
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final activeWakeFlowRefresh = ref.watch(activeWakeFlowRefreshProvider);

  return GoRouter(
    initialLocation: AppRoutes.bootstrap,
    refreshListenable: activeWakeFlowRefresh,
    redirect: (context, state) {
      return redirectWakeAlarmRoute(state, ref.read(activeWakeFlowProvider));
    },
    routes: [
      GoRoute(
        path: AppRoutes.bootstrap,
        builder: (context, state) => const BootstrapScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.createAlarm,
        builder: (context, state) => const AlarmFormScreen(alarm: null),
      ),
      GoRoute(
        path: AppRoutes.editAlarm,
        builder: (context, state) {
          final alarm = state.extra as Alarm?;
          if (alarm == null) {
            return const HomeScreen();
          }
          return AlarmFormScreen(alarm: alarm);
        },
      ),
      GoRoute(
        path: AppRoutes.ringing,
        builder: (context, state) {
          final data = ringingRouteData(
            state,
            ref.read(activeWakeFlowProvider),
          );
          if (data == null) {
            return const HomeScreen();
          }
          return RingingScreen(data: data);
        },
      ),
      GoRoute(
        path: AppRoutes.verification,
        builder: (context, state) {
          final data = verificationRouteData(
            state,
            ref.read(activeWakeFlowProvider),
          );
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
});

class RingingRouteData {
  const RingingRouteData({required this.trigger, required this.wakeSessionId});

  final AlarmTriggerContext trigger;
  final String wakeSessionId;
}

class VerificationRouteData {
  const VerificationRouteData({
    required this.trigger,
    required this.wakeSessionId,
  });

  final AlarmTriggerContext trigger;
  final String wakeSessionId;
}
