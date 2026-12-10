import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';
import '../models/sos_session_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _sosSessions =>
      _db.collection('sos_sessions');

  // ─── USER OPERATIONS ───────────────────────────────────────────────────────

  Future<void> saveUser(UserModel user) async {
    try {
      await _users.doc(user.uid).set(user.toMap());
    } catch (e) {
      debugPrint('[Firestore] saveUser error: $e');
      rethrow;
    }
  }

  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _users.doc(uid).get();
      if (!doc.exists || doc.data() == null) return null;
      return UserModel.fromMap(doc.data()!);
    } catch (e) {
      debugPrint('[Firestore] getUser error: $e');
      rethrow;
    }
  }

  Future<void> updateFcmToken(String uid, String token) async {
    try {
      await _users.doc(uid).update({'fcmToken': token});
    } catch (e) {
      debugPrint('[Firestore] updateFcmToken error: $e');
      rethrow;
    }
  }

  /// Get all users except the one with [excludeUid]
  Future<List<UserModel>> getAllOtherUsers(String excludeUid) async {
    try {
      final snapshot = await _users.get();
      return snapshot.docs
          .where((doc) => doc.id != excludeUid)
          .map((doc) => UserModel.fromMap(doc.data()))
          .toList();
    } catch (e) {
      debugPrint('[Firestore] getAllOtherUsers error: $e');
      rethrow;
    }
  }

  /// Stream users filtered by role (sorted newest first in Dart to avoid composite index)
  Stream<List<UserModel>> streamUsersByRole(String role) {
    return _users.where('role', isEqualTo: role).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Find a user by email (returns null if not found)
  Future<UserModel?> findUserByEmail(String email) async {
    try {
      final snapshot = await _users
          .where('email', isEqualTo: email.trim())
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) return null;
      return UserModel.fromMap(snapshot.docs.first.data());
    } catch (e) {
      debugPrint('[Firestore] findUserByEmail error: $e');
      return null;
    }
  }

  // ─── SOS SESSION OPERATIONS ────────────────────────────────────────────────

  /// Create a new SOS session and return its ID
  Future<String> createSosSession({
    required String victimUid,
    required String victimName,
    String victimPhone = '',
    String victimParentPhone1 = '',
    String victimParentPhone2 = '',
    String victimClass = '',
    required double latitude,
    required double longitude,
  }) async {
    try {
      final docRef = _sosSessions.doc();
      final session = SosSessionModel(
        sessionId: docRef.id,
        victimUid: victimUid,
        victimName: victimName,
        victimPhone: victimPhone,
        victimParentPhone1: victimParentPhone1,
        victimParentPhone2: victimParentPhone2,
        victimClass: victimClass,
        latitude: latitude,
        longitude: longitude,
        timestamp: DateTime.now(),
        isActive: true,
      );
      await docRef.set(session.toMap());
      return docRef.id;
    } catch (e) {
      debugPrint('[Firestore] createSosSession error: $e');
      rethrow;
    }
  }

  /// Update live location for an active SOS session
  Future<void> updateSosLocation({
    required String sessionId,
    required double latitude,
    required double longitude,
  }) async {
    try {
      await _sosSessions.doc(sessionId).update({
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      debugPrint('[Firestore] updateSosLocation error: $e');
      rethrow;
    }
  }

  /// Mark a session as inactive (SOS cancelled)
  Future<void> deactivateSosSession(String sessionId) async {
    try {
      await _sosSessions.doc(sessionId).update({'isActive': false});
    } catch (e) {
      debugPrint('[Firestore] deactivateSosSession error: $e');
      rethrow;
    }
  }

  /// Stream a single SOS session for real-time updates on map
  Stream<SosSessionModel?> streamSosSession(String sessionId) {
    return _sosSessions.doc(sessionId).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) return null;
      return SosSessionModel.fromMap(snapshot.data()!, snapshot.id);
    });
  }

  /// Stream all active SOS sessions (sorted newest first in Dart to avoid composite index)
  Stream<List<SosSessionModel>> streamActiveSosSessions() {
    return _sosSessions
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => SosSessionModel.fromMap(doc.data(), doc.id))
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return list;
    });
  }

  /// Get a single session by ID (one-time fetch)
  Future<SosSessionModel?> getSosSession(String sessionId) async {
    try {
      final doc = await _sosSessions.doc(sessionId).get();
      if (!doc.exists || doc.data() == null) return null;
      return SosSessionModel.fromMap(doc.data()!, doc.id);
    } catch (e) {
      debugPrint('[Firestore] getSosSession error: $e');
      rethrow;
    }
  }
}
