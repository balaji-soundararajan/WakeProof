import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/alarms/presentation/providers/alarm_providers.dart';
import 'features/wake_session/presentation/startup_coordinator.dart';

class WakeProofApp extends ConsumerStatefulWidget {
  const WakeProofApp({super.key});

  @override
  ConsumerState<WakeProofApp> createState() => _WakeProofAppState();
}

class _WakeProofAppState extends ConsumerState<WakeProofApp>
    with WidgetsBindingObserver {
  bool _handlingTrigger = false;
  StreamSubscription? _alarmTriggerSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Listen for alarm triggers that fire while the app is in the foreground.
    _alarmTriggerSubscription = ref
        .read(platformAlarmClientProvider)
        .onAlarmTriggered
        .listen((_) => _checkPendingAlarmOnResume());
  }

  @override
  void dispose() {
    _alarmTriggerSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkPendingAlarmOnResume());
    }
  }

  Future<void> _checkPendingAlarmOnResume() async {
    if (_handlingTrigger || !mounted) {
      return;
    }

    final router = ref.read(goRouterProvider);
    final location = router.state.matchedLocation;
    if (location == AppRoutes.ringing ||
        location == AppRoutes.verification ||
        location == AppRoutes.bootstrap) {
      return;
    }

    _handlingTrigger = true;
    try {
      await ref.read(startupCoordinatorProvider).routePendingAlarm(router);
    } finally {
      _handlingTrigger = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    return MaterialApp.router(
      title: 'WakeProof',
      debugShowCheckedModeBanner: false,
      theme: buildWakeProofTheme(),
      routerConfig: router,
    );
  }
}
