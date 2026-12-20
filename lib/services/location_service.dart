import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import '../firebase_options.dart';

class LocationService {
  static Timer? _locationTimer;

  /// Request location permission from user
  static Future<bool> requestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('[Location] Location services disabled');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint('[Location] Permission denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('[Location] Permission denied forever');
      return false;
    }

    return true;
  }

  /// Get the current position once
  static Future<Position?> getCurrentPosition() async {
    try {
      final hasPermission = await requestPermission();
      if (!hasPermission) return null;

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
    } catch (e) {
      debugPrint('[Location] getCurrentPosition error: $e');
      return null;
    }
  }

  /// Initialize background service (call once at app startup)
  static Future<void> initializeBackgroundService() async {
    if (kIsWeb) return;
    final service = FlutterBackgroundService();

    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onBackgroundServiceStart,
        autoStart: false,
        isForegroundMode: true,
        notificationChannelId: 'safealert_location',
        initialNotificationTitle: 'SYLVA',
        initialNotificationContent: 'SOS Active – Sharing location...',
        foregroundServiceNotificationId: 888,
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: onBackgroundServiceStart,
      ),
    );
  }

  /// Start the background GPS tracking service
  static Future<void> startBackgroundTracking({
    required String sessionId,
    required void Function(double lat, double lng) onLocationUpdate,
  }) async {
    debugPrint('[Location] Starting background tracking for session: $sessionId');

    // Also start a local timer for immediate updates
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final position = await getCurrentPosition();
      if (position != null) {
        onLocationUpdate(position.latitude, position.longitude);
      }
    });

    // Start background service (mobile only)
    if (!kIsWeb) {
      final service = FlutterBackgroundService();
      await service.startService();
      service.invoke('startTracking', {'sessionId': sessionId});
    }
  }

  /// Start background SOS alert monitor for Guru so alerts still arrive when app is closed
  static Future<void> startGuruMonitor(
    String guruUid, {
    String schoolName = '',
  }) async {
    if (kIsWeb) return;
    try {
      final service = FlutterBackgroundService();
      final isRunning = await service.isRunning();
      if (!isRunning) {
        await service.startService();
      }
      service.invoke('startGuruMonitor', {
        'uid': guruUid,
        'schoolName': schoolName,
      });
    } catch (e) {
      debugPrint('[Location] startGuruMonitor error: $e');
    }
  }

  /// Stop the background GPS tracking service
  static Future<void> stopBackgroundTracking() async {
    debugPrint('[Location] Stopping background tracking');
    _locationTimer?.cancel();
    _locationTimer = null;

    if (!kIsWeb) {
      final service = FlutterBackgroundService();
      service.invoke('stopTracking');
      service.invoke('stopSelf');
    }
  }
}
  
/// Background isolate entry point — must be top-level
@pragma('vm:entry-point')
void onBackgroundServiceStart(ServiceInstance service) async {
  debugPrint('[BG Service] Started');

  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((_) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((_) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopSelf').listen((_) {
    service.stopSelf();
  });

  service.on('stopTracking').listen((_) {
    debugPrint('[BG Service] Stop tracking requested');
    service.stopSelf();
  });

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? guruSub;

  service.on('startGuruMonitor').listen((data) async {
    final guruUid = data?['uid'] as String?;
    final guruSchool = (data?['schoolName'] as String? ?? '').toLowerCase();
    if (guruUid == null || guruUid.isEmpty || guruSchool.isEmpty) return;

    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(
        title: 'SYLVA (Guru)',
        content: 'Memantau sinyal SOS siswa secara aktif',
      );
    }

    try {
      WidgetsFlutterBinding.ensureInitialized();
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (e) {
      debugPrint('[BG Service] Firebase init note: $e');
    }

    final localNotifications = FlutterLocalNotificationsPlugin();
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await localNotifications.initialize(settings: initSettings);

    await guruSub?.cancel();
    var initialLoaded = false;
    final knownIds = <String>{};

    guruSub = FirebaseFirestore.instance
        .collection('sos_sessions')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .listen(
      (snapshot) async {
        final filteredDocs = guruSchool.isEmpty
            ? snapshot.docs
            : snapshot.docs.where((d) {
                final s = (d.data()['schoolName'] as String? ?? '').toLowerCase();
                return s == guruSchool;
              }).toList();

        final currentIds = filteredDocs.map((d) => d.id).toSet();
        if (!initialLoaded) {
          knownIds.addAll(currentIds);
          initialLoaded = true;
          return;
        }

        for (final doc in filteredDocs) {
          final map = doc.data();
          final victimUid = map['victimUid'] as String? ?? '';
          if (victimUid != guruUid && !knownIds.contains(doc.id)) {
            final name = (map['victimName'] as String? ?? '').isEmpty
                ? 'Siswa'
                : map['victimName'] as String;
            final kelas = map['victimClass'] as String? ?? '';
            final label = kelas.isEmpty ? name : '$name ($kelas)';

            await localNotifications.show(
              id: doc.id.hashCode,
              title: '🚨 SOS Alert!',
              body: '$label membutuhkan bantuan! Buka aplikasi untuk melihat lokasi.',
              notificationDetails: const NotificationDetails(
                android: AndroidNotificationDetails(
                  'sos_channel',
                  'SOS Alerts',
                  channelDescription:
                      'High-priority channel for SOS emergency alerts',
                  importance: Importance.max,
                  priority: Priority.high,
                  icon: '@mipmap/ic_launcher',
                  playSound: true,
                  enableVibration: true,
                ),
              ),
              payload: doc.id,
            );
          }
        }

        knownIds
          ..clear()
          ..addAll(currentIds);
      },
      onError: (e) => debugPrint('[BG Service] Guru monitor error: $e'),
    );
  });

  service.on('startTracking').listen((data) async {
    final sessionId = data?['sessionId'] as String?;
    if (sessionId == null) return;

    debugPrint('[BG Service] Tracking for session: $sessionId');

    // Update location every 5 seconds
    Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) return;

        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 8),
        );

        // Notify the main isolate
        service.invoke('locationUpdate', {
          'sessionId': sessionId,
          'latitude': position.latitude,
          'longitude': position.longitude,
          'timestamp': DateTime.now().toIso8601String(),
        });

        debugPrint(
          '[BG Service] Location updated: ${position.latitude}, ${position.longitude}',
        );
      } catch (e) {
        debugPrint('[BG Service] Location update error: $e');
      }
    });
  });
}
