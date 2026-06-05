import 'alarm_trigger_context.dart';

abstract class AlarmRuntimeController {
  Future<void> startRinging(AlarmTriggerContext context);
  Future<void> stopRinging();
}
