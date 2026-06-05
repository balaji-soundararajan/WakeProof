import 'package:flutter_test/flutter_test.dart';
import 'package:wakeproof/shared/services/permission_service.dart';

void main() {
  group('PermissionSnapshot', () {
    test('readyForHome requires core and exact alarm permissions', () {
      const ready = PermissionSnapshot(
        cameraGranted: true,
        notificationGranted: true,
        exactAlarmGranted: true,
      );
      const missingExact = PermissionSnapshot(
        cameraGranted: true,
        notificationGranted: true,
        exactAlarmGranted: false,
      );
      const missingCamera = PermissionSnapshot(
        cameraGranted: false,
        notificationGranted: true,
        exactAlarmGranted: true,
      );

      expect(ready.readyForHome, isTrue);
      expect(ready.coreGranted, isTrue);
      expect(missingExact.readyForHome, isFalse);
      expect(missingExact.coreGranted, isTrue);
      expect(missingCamera.readyForHome, isFalse);
      expect(missingCamera.coreGranted, isFalse);
    });
  });
}
