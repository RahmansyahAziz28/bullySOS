import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/app_theme.dart';

/// Requests all required runtime permissions, enforces mandatory notifications,
/// and re-checks / re-requests permissions whenever a feature needs them.
class PermissionService {
  static bool _requestedOnStartup = false;

  static Future<bool> isNotificationGranted() async {
    if (kIsWeb) return true;
    return await Permission.notification.isGranted;
  }

  static Future<bool> requestAllOnStartup() async {
    if (kIsWeb) return true;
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
    if (kIsWeb) return true;
    final status = await Permission.notification.request();
    if (status.isPermanentlyDenied || status.isRestricted) {
      await openAppSettings();
      return await Permission.notification.isGranted;
    }
    return status.isGranted;
  }

  /// Ensures GPS/Location service is ON and location permission is granted.
  /// Re-requests permission or prompts the user to enable GPS / open app settings.
  static Future<bool> ensureLocationReady(
    BuildContext context, {
    bool requestBackground = false,
  }) async {
    if (kIsWeb) return true;

    // 1. Check GPS / Location service enabled
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!context.mounted) return false;
      final openSettings = await _showActionDialog(
        context,
        title: 'Lokasi (GPS) Tidak Aktif',
        message:
            'Aktifkan layanan lokasi (GPS) di perangkat Anda agar fitur ini dapat berjalan.',
        confirmLabel: 'Aktifkan Lokasi',
        icon: Icons.location_off_rounded,
      );
      if (openSettings == true) {
        await Geolocator.openLocationSettings();
      }
      return await Geolocator.isLocationServiceEnabled();
    }

    // 2. Check & re-request foreground location permission
    var status = await Permission.locationWhenInUse.status;
    if (!status.isGranted) {
      status = await Permission.locationWhenInUse.request();
    }

    if (status.isPermanentlyDenied || status.isRestricted) {
      if (!context.mounted) return false;
      final openSettings = await _showActionDialog(
        context,
        title: 'Izin Lokasi Diperlukan',
        message:
            'Izin lokasi belum diaktifkan. Buka pengaturan aplikasi untuk mengizinkan akses lokasi.',
        confirmLabel: 'Buka Pengaturan',
        icon: Icons.location_on_outlined,
      );
      if (openSettings == true) {
        await openAppSettings();
      }
      return await Permission.locationWhenInUse.isGranted;
    }

    if (!status.isGranted) return false;

    // 3. Re-request background location if needed (best-effort)
    if (requestBackground && !await Permission.locationAlways.isGranted) {
      await Permission.locationAlways.request();
    }

    return true;
  }

  /// Re-checks and re-requests microphone permission before audio recording.
  static Future<bool> ensureMicrophonePermission(BuildContext context) async {
    if (kIsWeb) return true;

    var status = await Permission.microphone.status;
    if (status.isGranted) return true;

    status = await Permission.microphone.request();
    if (status.isGranted) return true;

    if (status.isPermanentlyDenied || status.isRestricted) {
      if (!context.mounted) return false;
      final openSettings = await _showActionDialog(
        context,
        title: 'Izin Mikrofon Diperlukan',
        message:
            'Izin mikrofon dibutuhkan untuk merekam suara secara otomatis saat SOS aktif. Buka pengaturan untuk mengizinkannya.',
        confirmLabel: 'Buka Pengaturan',
        icon: Icons.mic_off_rounded,
      );
      if (openSettings == true) {
        await openAppSettings();
      }
      return await Permission.microphone.isGranted;
    }

    return false;
  }

  static Future<bool?> _showActionDialog(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required IconData icon,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(icon, color: AppTheme.primary, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Nanti',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }
}
