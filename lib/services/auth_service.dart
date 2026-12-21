import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import '../models/activity_log_model.dart';
import '../models/user_model.dart';
import '../utils/validators.dart';
import 'fcm_service.dart';
import 'firestore_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();
  final FcmService _fcmService = FcmService();

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Register a new account (Guru for @guru.*.belajar.id, Siswa otherwise)
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
    required String schoolName,
    String phone = '',
    String parentPhone1 = '',
    String parentPhone2 = '',
    String studentClass = '',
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

      final effectiveRole = Validators.isTeacherBelajarEmail(email)
          ? UserRole.guru
          : UserRole.siswa;

      final userModel = UserModel(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        role: effectiveRole,
        schoolName: schoolName.trim(),
        phone: phone.trim(),
        parentPhone1:
            effectiveRole == UserRole.siswa ? parentPhone1.trim() : '',
        parentPhone2:
            effectiveRole == UserRole.siswa ? parentPhone2.trim() : '',
        studentClass:
            effectiveRole == UserRole.siswa ? studentClass.trim() : '',
        isVerifiedByTeacher: false,
        verificationStatus: 'pending',
        fcmToken: fcmToken,
        createdAt: DateTime.now(),
      );

      await _firestoreService.saveUser(userModel);
      await user.sendEmailVerification();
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
    String schoolName = '',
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

      if (role == UserRole.admin) {
        final trimmedSchool = schoolName.trim();
        if (trimmedSchool.isEmpty) {
          throw StateError('Sekolah wajib dipilih untuk akun Admin.');
        }
        if (await _firestoreService.schoolHasAdmin(trimmedSchool)) {
          throw StateError(
            'Sekolah "$trimmedSchool" sudah memiliki 1 akun Admin.',
          );
        }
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

      final isAdminRole = role == UserRole.admin;
      final userModel = UserModel(
        uid: createdUser.uid,
        name: name.trim(),
        email: email.trim(),
        role: role,
        schoolName: schoolName.trim(),
        phone: phone.trim(),
        isVerifiedByTeacher: isAdminRole,
        verificationStatus: isAdminRole ? 'verified' : 'pending',
        fcmToken: '',
        createdAt: DateTime.now(),
      );

      // Written with the primary authenticated Admin / Super Admin session
      await _firestoreService.saveUser(userModel);
      if (isAdminRole) {
        final actor = _auth.currentUser;
        await _firestoreService.logActivity(
          category: ActivityCategory.admin,
          action: 'create',
          title: 'Tambah Admin: ${name.trim()}',
          detail: 'Sekolah: ${schoolName.trim()} (${email.trim()})',
          actorUid: actor?.uid ?? '',
          actorName: actor?.displayName ?? 'Super Admin',
          actorRole: UserRole.superAdmin,
          schoolName: schoolName.trim(),
        );
      }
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

  /// Send password reset email
  Future<void> sendPasswordReset({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Reload current user and check whether their email has been verified
  Future<bool> reloadAndCheckEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  /// Resend verification email to the signed-in user
  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.sendEmailVerification();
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
