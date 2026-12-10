import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Requests all required runtime permissions once when the app starts.
class PermissionService {
  static bool _requestedOnStartup = false;

  static Future<void> requestAllOnStartup() async {
    if (_requestedOnStartup) return;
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
}
