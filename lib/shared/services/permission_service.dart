import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

class PermissionSnapshot {
  const PermissionSnapshot({
    required this.cameraGranted,
    required this.notificationGranted,
    required this.exactAlarmGranted,
  });

  final bool cameraGranted;
  final bool notificationGranted;
  final bool exactAlarmGranted;

  bool get coreGranted => cameraGranted && notificationGranted;

  /// All permissions required before scheduling alarms and using the home screen.
  bool get readyForHome => coreGranted && exactAlarmGranted;
}

class PermissionService {
  Future<PermissionSnapshot> getSnapshot() async {
    final cameraStatus = await Permission.camera.status;
    final notificationStatus = await Permission.notification.status;
    final exactAlarmStatus = Platform.isAndroid
        ? await Permission.scheduleExactAlarm.status
        : PermissionStatus.granted;

    return PermissionSnapshot(
      cameraGranted: cameraStatus.isGranted,
      notificationGranted: notificationStatus.isGranted,
      exactAlarmGranted: exactAlarmStatus.isGranted,
    );
  }

  Future<PermissionSnapshot> requestCorePermissions() async {
    final cameraStatus = await Permission.camera.request();
    final notificationStatus = await Permission.notification.request();
    final exactAlarmStatus = Platform.isAndroid
        ? await Permission.scheduleExactAlarm.request()
        : PermissionStatus.granted;

    return PermissionSnapshot(
      cameraGranted: cameraStatus.isGranted,
      notificationGranted: notificationStatus.isGranted,
      exactAlarmGranted: exactAlarmStatus.isGranted,
    );
  }
}
