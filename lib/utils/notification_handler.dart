import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Top-level background message handler — must be a top-level function
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized by the time this is called
  // because firebase_messaging initializes Firebase automatically
  debugPrint('[FCM] Background message received: ${message.messageId}');
  debugPrint('[FCM] Data: ${message.data}');
}

class NotificationHandler {
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'sos_channel',
    'SOS Alerts',
    description: 'High-priority channel for SOS emergency alerts',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel _locationChannel =
      AndroidNotificationChannel(
    'safealert_location',
    'SOS Location Tracking',
    description: 'Foreground service notification while SOS is active',
    importance: Importance.low,
  );

  /// Call once during app initialization
  static Future<void> initialize({
    required void Function(String sessionId) onNotificationTap,
  }) async {
    // Local notifications setup
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload;
        if (payload != null && payload.isNotEmpty) {
          onNotificationTap(payload);
        }
      },
    );

    // Create notification channels and request Android 13+ notification permission
    final androidNotifications = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidNotifications?.createNotificationChannel(_channel);
    await androidNotifications?.createNotificationChannel(_locationChannel);
    await androidNotifications?.requestNotificationsPermission();

    // Request permission
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    // Handle foreground FCM messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('[FCM] Foreground message: ${message.messageId}');
      _showLocalNotification(message);
    });
  }

  /// Show a local notification from an FCM message
  static Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    final android = message.notification?.android;
    final sessionId = message.data['sessionId'] ?? '';

    if (notification != null && android != null) {
      await showSosAlertNotification(
        sessionId: sessionId,
        title: notification.title ?? '🚨 SOS Alert!',
        body: notification.body ?? 'Someone needs help!',
      );
    }
  }

  /// Show a high-priority local notification for an active SOS session
  static Future<void> showSosAlertNotification({
    required String sessionId,
    String title = '🚨 SOS Alert!',
    required String body,
  }) async {
    if (kIsWeb) return;
    await _localNotifications.show(
      id: sessionId.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          playSound: true,
          enableVibration: true,
        ),
      ),
      payload: sessionId,
    );
  }

  /// Get session ID from notification that opened the app from terminated state
  static Future<String?> getInitialSessionId() async {
    final message = await FirebaseMessaging.instance.getInitialMessage();
    if (message != null) {
      return message.data['sessionId'] as String?;
    }
    return null;
  }

  /// Set up handler for notification tap when app was in background (not killed)
  static void onMessageOpenedApp(void Function(String sessionId) callback) {
    if (kIsWeb) return;
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final sessionId = message.data['sessionId'];
      if (sessionId != null && (sessionId as String).isNotEmpty) {
        callback(sessionId);
      }
    });
  }
}
