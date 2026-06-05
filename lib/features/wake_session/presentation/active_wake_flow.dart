import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/app_router.dart';
import '../../alarms/domain/alarm_trigger_context.dart';

/// Tracks an in-progress alarm dismissal flow (ringing → verification).
class ActiveWakeFlow {
  const ActiveWakeFlow({
    required this.trigger,
    required this.wakeSessionId,
  });

  final AlarmTriggerContext trigger;
  final String wakeSessionId;

  RingingRouteData toRingingRouteData() {
    return RingingRouteData(trigger: trigger, wakeSessionId: wakeSessionId);
  }

  VerificationRouteData toVerificationRouteData() {
    return VerificationRouteData(
      trigger: trigger,
      wakeSessionId: wakeSessionId,
    );
  }
}

final activeWakeFlowProvider = StateProvider<ActiveWakeFlow?>(
  (ref) => null,
);

class ActiveWakeFlowRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final activeWakeFlowRefreshProvider = Provider<ActiveWakeFlowRefreshNotifier>(
  (ref) {
    final notifier = ActiveWakeFlowRefreshNotifier();
    ref.onDispose(notifier.dispose);
    ref.listen(activeWakeFlowProvider, (_, _) => notifier.refresh());
    return notifier;
  },
);

void setActiveWakeFlow(WidgetRef ref, ActiveWakeFlow flow) {
  ref.read(activeWakeFlowProvider.notifier).state = flow;
}

void clearActiveWakeFlow(WidgetRef ref) {
  ref.read(activeWakeFlowProvider.notifier).state = null;
}
