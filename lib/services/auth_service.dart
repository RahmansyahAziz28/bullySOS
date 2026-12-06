import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import '../models/user_model.dart';
import 'fcm_service.dart';
import 'firestore_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();
  final FcmService _fcmService = FcmService();

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Register a new student (Siswa) account and save profile to Firestore
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String parentPhone1,
    required String parentPhone2,
    required String studentClass,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;
      if (user == null) throw Exception('User creation failed');

      await user.updateDisplayName(name.trim());

      final fcmToken = await _fcmService.getToken() ?? '';

      final userModel = UserModel(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        role: UserRole.siswa,
        phone: phone.trim(),
        parentPhone1: parentPhone1.trim(),
        parentPhone2: parentPhone2.trim(),
        studentClass: studentClass.trim(),
        fcmToken: fcmToken,
        createdAt: DateTime.now(),
      );

      await _firestoreService.saveUser(userModel);
      return userModel;
    } on FirebaseAuthException catch (e) {
      debugPrint('[Auth] Register error: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[Auth] Register unexpected error: $e');
      rethrow;
    }
  }

  /// Create a Guru or Admin account using a secondary FirebaseApp so the
  /// currently signed-in Admin / Super Admin session is not replaced.
  Future<UserModel> createManagedUser({
    required String name,
    required String email,
    required String password,
    required String role,
    String phone = '',
  }) async {
    FirebaseApp? secondaryApp;
    try {
      try {
        secondaryApp = Firebase.app('managed_user_creator');
      } catch (_) {
        secondaryApp = await Firebase.initializeApp(
          name: 'managed_user_creator',
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final createdUser = credential.user;
      if (createdUser == null) {
        throw Exception('Gagal membuat akun $role');
      }

      await createdUser.updateDisplayName(name.trim());

      final userModel = UserModel(
        uid: createdUser.uid,
        name: name.trim(),
        email: email.trim(),
        role: role,
        phone: phone.trim(),
        fcmToken: '',
        createdAt: DateTime.now(),
      );

      // Written with the primary authenticated Admin / Super Admin session
      await _firestoreService.saveUser(userModel);
      await secondaryAuth.signOut();
      return userModel;
    } on FirebaseAuthException catch (e) {
      debugPrint('[Auth] createManagedUser error: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[Auth] createManagedUser unexpected error: $e');
      rethrow;
    }
  }

  /// Send password reset email (optionally validating phone number if provided)
  Future<void> sendPasswordReset({
    required String email,
    String? phone,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedPhone = phone?.trim() ?? '';

    if (trimmedPhone.isNotEmpty) {
      final user = await _firestoreService.findUserByEmail(trimmedEmail);
      if (user != null && user.phone.isNotEmpty) {
        final inputDigits = trimmedPhone.replaceAll(RegExp(r'[^0-9]'), '');
        final savedDigits = user.phone.replaceAll(RegExp(r'[^0-9]'), '');
        if (inputDigits != savedDigits) {
          throw FirebaseAuthException(
            code: 'phone-mismatch',
            message: 'Nomor telepon tidak sesuai dengan akun ini.',
          );
        }
      }
    }

    await _auth.sendPasswordResetEmail(email: trimmedEmail);
  }

  /// Login and refresh FCM token in Firestore
  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;
      if (user == null) throw Exception('Login failed');

      // Refresh FCM token on every login
      final fcmToken = await _fcmService.getToken();
      if (fcmToken != null) {
        await _firestoreService.updateFcmToken(user.uid, fcmToken);
      }

      final userModel = await _firestoreService.getUser(user.uid);
      return userModel;
    } on FirebaseAuthException catch (e) {
      debugPrint('[Auth] Login error: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[Auth] Login unexpected error: $e');
      rethrow;
    }
  }

  /// Sign out the current user
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint('[Auth] Sign out error: $e');
      rethrow;
    }
  }
}
