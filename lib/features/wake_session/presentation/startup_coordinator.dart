import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../alarms/presentation/providers/alarm_providers.dart';
import 'active_wake_flow.dart';

final startupCoordinatorProvider = Provider<StartupCoordinator>(
  (ref) => StartupCoordinator(ref),
);

class StartupCoordinator {
  StartupCoordinator(this._ref);

  final Ref _ref;

  /// Consumes a pending native alarm trigger and navigates to ringing.
  /// Returns `true` when navigation occurred.
  Future<bool> routePendingAlarm(GoRouter router) async {
    final alarmClient = _ref.read(platformAlarmClientProvider);
    final trigger = await alarmClient.consumePendingTrigger();
    if (trigger == null) {
      return false;
    }

    final wakeSessionRepository = _ref.read(wakeSessionRepositoryProvider);
    final wakeSession = await wakeSessionRepository.startSession(
      alarmId: trigger.alarmId,
      triggeredAt: trigger.triggeredAt,
      platform: trigger.platform,
    );

    final flow = ActiveWakeFlow(
      trigger: trigger,
      wakeSessionId: wakeSession.id,
    );
    _ref.read(activeWakeFlowProvider.notifier).state = flow;

    // Start alarm audio playback (loops until stopRinging is called)
    await alarmClient.startRinging(trigger);

    router.go(
      AppRoutes.ringing,
      extra: flow.toRingingRouteData(),
    );
    return true;
  }

  /// Bootstrap entry: reschedule alarms, then pending trigger, then home/onboarding.
  Future<void> completeBootstrapRouting(BuildContext context) async {
    final permissionSnapshot = await _ref
        .read(permissionServiceProvider)
        .getSnapshot();
    await _ref.read(platformAlarmClientProvider).rescheduleEnabledAlarms();

    if (!context.mounted) {
      return;
    }

    final router = _ref.read(goRouterProvider);
    if (await routePendingAlarm(router)) {
      return;
    }

    if (!context.mounted) {
      return;
    }

    if (permissionSnapshot.readyForHome) {
      context.go(AppRoutes.home);
    } else {
      context.go(AppRoutes.onboarding);
    }
  }
}
