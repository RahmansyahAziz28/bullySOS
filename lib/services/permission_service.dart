import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Requests all required runtime permissions and enforces mandatory notification access.
class PermissionService {
  static bool _requestedOnStartup = false;

  static Future<bool> isNotificationGranted() async {
    return await Permission.notification.isGranted;
  }

  static Future<bool> requestAllOnStartup() async {
    if (!_requestedOnStartup) {
      _requestedOnStartup = true;
      try {
        await [
          Permission.notification,
          Permission.locationWhenInUse,
          Permission.microphone,
          Permission.storage,
        ].request();

        // Background location must be requested after foreground location is granted (Android 11+)
        if (await Permission.locationWhenInUse.isGranted) {
          await Permission.locationAlways.request();
        }
      } catch (e) {
        debugPrint('[Permissions] Startup request error: $e');
      }
    }
    return await Permission.notification.isGranted;
  }

  static Future<bool> ensureNotificationPermission() async {
    final status = await Permission.notification.request();
    if (status.isPermanentlyDenied || status.isRestricted) {
      await openAppSettings();
      return await Permission.notification.isGranted;
    }
    return status.isGranted;
  }
}
