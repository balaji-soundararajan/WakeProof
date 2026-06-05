import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/constants/method_channels.dart';
import '../domain/alarm.dart';
import '../domain/alarm_runtime_controller.dart';
import '../domain/alarm_scheduler.dart';
import '../domain/alarm_trigger_context.dart';
import '../domain/alarm_repository.dart';

class PlatformAlarmClient implements AlarmScheduler, AlarmRuntimeController {
  PlatformAlarmClient(this._alarmRepository) {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  final AlarmRepository _alarmRepository;
  final MethodChannel _channel = const MethodChannel(alarmChannelName);

  final StreamController<AlarmTriggerContext> _triggerController =
      StreamController<AlarmTriggerContext>.broadcast();

  /// Stream that emits when a native alarm fires while the app is running.
  Stream<AlarmTriggerContext> get onAlarmTriggered => _triggerController.stream;

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'alarmTriggered':
        final args = Map<String, dynamic>.from(call.arguments as Map);
        final trigger = AlarmTriggerContext.fromMap(args);
        _triggerController.add(trigger);
        return null;
      default:
        throw MissingPluginException('No handler for ${call.method}');
    }
  }

  @override
  Future<void> cancelAlarm(String alarmId) {
    return _channel.invokeMethod<void>('cancelExactAlarm', {
      'alarmId': alarmId,
    });
  }

  Future<AlarmTriggerContext?> consumePendingTrigger() async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>?>(
      'consumePendingAlarmTrigger',
    );
    if (result == null) {
      return null;
    }
    return AlarmTriggerContext.fromMap(result);
  }

  Future<void> openExactAlarmSettings() {
    return _channel.invokeMethod<void>('openExactAlarmSettings');
  }

  @override
  Future<void> rescheduleEnabledAlarms() async {
    final alarms = await _alarmRepository.getAlarms();
    await _channel.invokeMethod<void>('rescheduleEnabledAlarms', {
      'alarms': alarms
          .where((alarm) => alarm.enabled)
          .map((alarm) => alarm.toMap())
          .toList(),
    });
  }

  @override
  Future<void> scheduleAlarm(Alarm alarm) {
    return _channel.invokeMethod<void>('scheduleExactAlarm', alarm.toMap());
  }

  @override
  Future<void> startRinging(AlarmTriggerContext context) {
    return _channel.invokeMethod<void>(
      'startAlarmPresentation',
      context.toMap(),
    );
  }

  @override
  Future<void> stopRinging() {
    return _channel.invokeMethod<void>('stopAlarmPresentation');
  }
}
