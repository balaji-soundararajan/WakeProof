import 'package:go_router/go_router.dart';

import '../../features/wake_session/presentation/active_wake_flow.dart';
import '../../features/wake_session/presentation/screens/wake_success_screen.dart';
import 'app_router.dart';

bool isWakeAlarmRoute(String location) {
  return location == AppRoutes.ringing ||
      location == AppRoutes.verification ||
      location == AppRoutes.success;
}

String? redirectWakeAlarmRoute(GoRouterState state, ActiveWakeFlow? activeFlow) {
  final location = state.matchedLocation;

  if (location == AppRoutes.ringing) {
    if (state.extra is RingingRouteData) {
      return null;
    }
    if (activeFlow != null) {
      return null;
    }
    return AppRoutes.home;
  }

  if (location == AppRoutes.verification) {
    if (state.extra is VerificationRouteData) {
      return null;
    }
    if (activeFlow != null) {
      return null;
    }
    return AppRoutes.home;
  }

  if (location == AppRoutes.success) {
    if (state.extra is WakeSuccessRouteData) {
      return null;
    }
    return AppRoutes.home;
  }

  return null;
}

RingingRouteData? ringingRouteData(
  GoRouterState state,
  ActiveWakeFlow? activeFlow,
) {
  final extra = state.extra;
  if (extra is RingingRouteData) {
    return extra;
  }
  return activeFlow?.toRingingRouteData();
}

VerificationRouteData? verificationRouteData(
  GoRouterState state,
  ActiveWakeFlow? activeFlow,
) {
  final extra = state.extra;
  if (extra is VerificationRouteData) {
    return extra;
  }
  return activeFlow?.toVerificationRouteData();
}
