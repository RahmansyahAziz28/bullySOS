import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import 'firestore_service.dart';

class FcmService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Get the current device FCM token
  Future<String?> getToken() async {
    if (kIsWeb) return null;
    try {
      final token = await _messaging.getToken();
      debugPrint('[FCM] Token: $token');
      return token;
    } catch (e) {
      debugPrint('[FCM] getToken error: $e');
      return null;
    }
  }

  /// Listen for token refresh and update Firestore
  void listenForTokenRefresh(String uid) {
    if (kIsWeb) return;
    _messaging.onTokenRefresh.listen((newToken) async {
      debugPrint('[FCM] Token refreshed: $newToken');
      try {
        await FirestoreService().updateFcmToken(uid, newToken);
      } catch (e) {
        debugPrint('[FCM] Token refresh update error: $e');
      }
    });
  }

  /// Send SOS notification to all other users via FCM HTTP v1 API
  /// NOTE: In production, this should be done from a secure server (Cloud Functions).
  /// This direct approach is for development/demo only.
  /// For production, replace with a Cloud Function trigger.
  Future<void> sendSosNotificationToAll({
    required String victimUid,
    required String victimName,
    required String sessionId,
    required String serverKey, // FCM Legacy Server Key
  }) async {
    try {
      final firestoreService = FirestoreService();
      final otherUsers = await firestoreService.getAllOtherUsers(victimUid);

      if (otherUsers.isEmpty) {
        debugPrint('[FCM] No other users to notify');
        return;
      }

      final tokens = otherUsers
          .where((u) => u.fcmToken.isNotEmpty)
          .map((u) => u.fcmToken)
          .toList();

      if (tokens.isEmpty) {
        debugPrint('[FCM] No valid FCM tokens found');
        return;
      }

      await _sendMulticast(
        tokens: tokens,
        title: '🚨 SOS Alert!',
        body: '$victimName needs help!',
        data: {
          'sessionId': sessionId,
          'victimUid': victimUid,
          'type': 'sos_alert',
        },
        serverKey: serverKey,
      );
    } catch (e) {
      debugPrint('[FCM] sendSosNotificationToAll error: $e');
      rethrow;
    }
  }

  Future<void> _sendMulticast({
    required List<String> tokens,
    required String title,
    required String body,
    required Map<String, String> data,
    required String serverKey,
  }) async {
    // Send in batches of 500 (FCM limit)
    const batchSize = 500;
    for (var i = 0; i < tokens.length; i += batchSize) {
      final batch = tokens.sublist(
        i,
        (i + batchSize < tokens.length) ? i + batchSize : tokens.length,
      );

      final payload = {
        'registration_ids': batch,
        'notification': {
          'title': title,
          'body': body,
          'sound': 'default',
        },
        'data': data,
        'priority': 'high',
        'android': {
          'priority': 'high',
          'notification': {
            'channel_id': 'sos_channel',
            'sound': 'default',
            'default_vibrate_timings': true,
          },
        },
      };

      final response = await http.post(
        Uri.parse('https://fcm.googleapis.com/fcm/send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'key=$serverKey',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        debugPrint('[FCM] Multicast sent successfully to ${batch.length} tokens');
      } else {
        debugPrint('[FCM] Multicast failed: ${response.statusCode} ${response.body}');
      }
    }
  }

  /// Send to a list of users directly (alternative: use Cloud Functions)
  Future<void> sendToUsers({
    required List<UserModel> users,
    required String title,
    required String body,
    required Map<String, String> data,
    required String serverKey,
  }) async {
    final tokens = users
        .where((u) => u.fcmToken.isNotEmpty)
        .map((u) => u.fcmToken)
        .toList();

    if (tokens.isEmpty) return;

    await _sendMulticast(
      tokens: tokens,
      title: title,
      body: body,
      data: data,
      serverKey: serverKey,
    );
  }
}
