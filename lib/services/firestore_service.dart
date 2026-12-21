import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/activity_log_model.dart';
import '../models/bully_report_model.dart';
import '../models/sos_session_model.dart';
import '../models/user_model.dart';
import '../models/verification_log_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _schools =>
      _db.collection('schools');
  CollectionReference<Map<String, dynamic>> get _bullyReports =>
      _db.collection('bully_reports');
  CollectionReference<Map<String, dynamic>> get _verificationLogs =>
      _db.collection('verification_logs');
  CollectionReference<Map<String, dynamic>> get _activityLogs =>
      _db.collection('activity_logs');
  CollectionReference<Map<String, dynamic>> get _sosSessions =>
      _db.collection('sos_sessions');
  DocumentReference<Map<String, dynamic>> get _maintenanceDoc =>
      _db.collection('system').doc('maintenance');

  /// Record an entry in the unified `activity_logs` collection.
  Future<void> logActivity({
    required String category,
    required String action,
    required String title,
    String detail = '',
    String actorUid = '',
    String actorName = '',
    String actorRole = '',
    String schoolName = '',
  }) async {
    try {
      final ref = _activityLogs.doc();
      final log = ActivityLogModel(
        id: ref.id,
        category: category,
        action: action,
        title: title,
        detail: detail,
        actorUid: actorUid,
        actorName: actorName,
        actorRole: actorRole,
        schoolName: schoolName,
        createdAt: DateTime.now(),
      );
      await ref.set(log.toMap());
    } catch (e) {
      debugPrint('[Firestore] logActivity error: $e');
    }
  }

  /// Stream unified activity logs, optionally scoped to [schoolName], newest first.
  Stream<List<ActivityLogModel>> streamActivityLogs({String? schoolName}) {
    final target = schoolName?.trim().toLowerCase() ?? '';
    return _activityLogs.snapshots().map((snapshot) {
      var list = snapshot.docs
          .map((doc) => ActivityLogModel.fromMap(doc.data(), doc.id))
          .toList();
      if (target.isNotEmpty) {
        list = list
            .where((l) => l.schoolName.trim().toLowerCase() == target)
            .toList();
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // ─── SCHOOL OPERATIONS (Super Admin) ──────────────────────────────────────

  Future<bool> _schoolNameExists(String name, {String? excludeId}) async {
    final target = name.trim().toLowerCase();
    final snap = await _schools.get();
    return snap.docs.any((doc) {
      if (excludeId != null && doc.id == excludeId) return false;
      final existing = (doc.data()['name'] as String? ?? '').trim().toLowerCase();
      return existing == target;
    });
  }

  Future<bool> _schoolNpsnExists(String npsn, {String? excludeId}) async {
    final target = npsn.trim();
    if (target.isEmpty) return false;
    final snap = await _schools.get();
    return snap.docs.any((doc) {
      if (excludeId != null && doc.id == excludeId) return false;
      final existing = (doc.data()['npsn'] as String? ?? '').trim();
      return existing == target;
    });
  }

  Future<void> addSchool({
    required String name,
    required String npsn,
    String address = '',
    String level = SchoolLevel.sma,
    UserModel? actor,
  }) async {
    final trimmed = name.trim();
    final trimmedNpsn = npsn.trim();
    if (await _schoolNameExists(trimmed)) {
      throw StateError('Sekolah "$trimmed" sudah terdaftar.');
    }
    if (await _schoolNpsnExists(trimmedNpsn)) {
      throw StateError('NPSN "$trimmedNpsn" sudah terdaftar.');
    }
    final normalizedLevel = SchoolLevel.normalize(level, schoolName: trimmed);
    await _schools.add({
      'name': trimmed,
      'npsn': trimmedNpsn,
      'address': address.trim(),
      'level': normalizedLevel,
      'isActive': true,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
    await logActivity(
      category: ActivityCategory.school,
      action: 'create',
      title: 'Tambah Sekolah: $trimmed',
      detail: 'Jenjang $normalizedLevel · NPSN $trimmedNpsn',
      actorUid: actor?.uid ?? '',
      actorName: actor?.name ?? 'Super Admin',
      actorRole: actor?.role ?? UserRole.superAdmin,
      schoolName: trimmed,
    );
  }

  /// Update school info; if the name changed, sync `schoolName` on linked records.
  Future<void> updateSchool({
    required String schoolId,
    required String oldName,
    required String newName,
    required String newNpsn,
    required String newAddress,
    String? newLevel,
    UserModel? actor,
  }) async {
    final trimmedNew = newName.trim();
    final trimmedOld = oldName.trim();
    final trimmedNpsn = newNpsn.trim();

    if (await _schoolNameExists(trimmedNew, excludeId: schoolId)) {
      throw StateError('Sekolah "$trimmedNew" sudah terdaftar.');
    }
    if (await _schoolNpsnExists(trimmedNpsn, excludeId: schoolId)) {
      throw StateError('NPSN "$trimmedNpsn" sudah terdaftar.');
    }

    await _schools.doc(schoolId).update({
      'name': trimmedNew,
      'npsn': trimmedNpsn,
      'address': newAddress.trim(),
      if (newLevel != null)
        'level': SchoolLevel.normalize(newLevel, schoolName: trimmedNew),
    });

    await logActivity(
      category: ActivityCategory.school,
      action: 'update',
      title: 'Edit Sekolah: $trimmedNew',
      detail: trimmedNew.toLowerCase() != trimmedOld.toLowerCase()
          ? 'Nama diubah dari "$trimmedOld" · NPSN $trimmedNpsn'
          : 'NPSN $trimmedNpsn · ${newAddress.trim()}',
      actorUid: actor?.uid ?? '',
      actorName: actor?.name ?? 'Super Admin',
      actorRole: actor?.role ?? UserRole.superAdmin,
      schoolName: trimmedNew,
    );

    if (trimmedNew.toLowerCase() == trimmedOld.toLowerCase()) return;

    final batch = _db.batch();
    for (final col in [_users, _sosSessions, _bullyReports]) {
      final snap = await col.where('schoolName', isEqualTo: trimmedOld).get();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'schoolName': trimmedNew});
      }
    }
    await batch.commit();
  }

  /// Soft delete or restore a school without wiping historical records.
  Future<void> setSchoolActive(
    String schoolId,
    bool isActive, {
    String schoolName = '',
    UserModel? actor,
  }) async {
    await _schools.doc(schoolId).update({
      'isActive': isActive,
      'deletedAt': isActive ? null : Timestamp.fromDate(DateTime.now()),
    });
    await logActivity(
      category: ActivityCategory.school,
      action: isActive ? 'activate' : 'deactivate',
      title: isActive
          ? 'Aktifkan Sekolah: ${schoolName.isEmpty ? schoolId : schoolName}'
          : 'Nonaktifkan Sekolah: ${schoolName.isEmpty ? schoolId : schoolName}',
      actorUid: actor?.uid ?? '',
      actorName: actor?.name ?? 'Super Admin',
      actorRole: actor?.role ?? UserRole.superAdmin,
      schoolName: schoolName,
    );
  }

  Stream<List<Map<String, dynamic>>> streamSchools({
    bool includeInactive = false,
  }) {
    return _schools.snapshots().map((snapshot) {
      var list = snapshot.docs
          .map((doc) => {'id': doc.id, ...doc.data()})
          .toList();
      if (!includeInactive) {
        list = list
            .where((s) => (s['isActive'] as bool? ?? true) == true)
            .toList();
      }
      list.sort((a, b) {
        final ta = a['createdAt'] as Timestamp?;
        final tb = b['createdAt'] as Timestamp?;
        return (tb?.millisecondsSinceEpoch ?? 0)
            .compareTo(ta?.millisecondsSinceEpoch ?? 0);
      });
      return list;
    });
  }

  /// Stream school level ('SMP' or 'SMA') for [schoolName].
  Stream<String> streamSchoolLevel(String schoolName) {
    final target = schoolName.trim().toLowerCase();
    if (target.isEmpty) return Stream.value(SchoolLevel.sma);
    return _schools.snapshots().map((snapshot) {
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final name = (data['name'] as String? ?? '').trim().toLowerCase();
        if (name == target) {
          return SchoolLevel.normalize(
            data['level'] as String?,
            schoolName: name,
          );
        }
      }
      return SchoolLevel.normalize(null, schoolName: target);
    });
  }

  /// Stream whether [schoolName] exists and is active in `schools`.
  Stream<bool> streamIsSchoolActive(String schoolName) {
    final target = schoolName.trim().toLowerCase();
    if (target.isEmpty) return Stream.value(false);
    return _schools.snapshots().map((snapshot) {
      return snapshot.docs.any((doc) {
        final data = doc.data();
        final name = (data['name'] as String? ?? '').trim().toLowerCase();
        final active = data['isActive'] as bool? ?? true;
        return name == target && active;
      });
    });
  }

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

  /// Stream a single user document in real time (e.g. instant verification status updates)
  Stream<UserModel?> streamUser(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return UserModel.fromMap(doc.data()!);
    });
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

  /// Stream users filtered by role (and optionally by [schoolName]).
  Stream<List<UserModel>> streamUsersByRole(
    String role, {
    String? schoolName,
  }) {
    final targetSchool = schoolName?.trim().toLowerCase() ?? '';
    return _users.where('role', isEqualTo: role).snapshots().map((snapshot) {
      var list = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data()))
          .toList();
      if (targetSchool.isNotEmpty) {
        list = list
            .where((u) => u.schoolName.trim().toLowerCase() == targetSchool)
            .toList();
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Returns true if [schoolName] already has an ACTIVE Admin account (max 1 per school).
  Future<bool> schoolHasAdmin(
    String schoolName, {
    String? excludeUid,
  }) async {
    final target = schoolName.trim().toLowerCase();
    if (target.isEmpty) return false;
    final snap = await _users.where('role', isEqualTo: UserRole.admin).get();
    return snap.docs.any((doc) {
      if (excludeUid != null && doc.id == excludeUid) return false;
      final data = doc.data();
      final isActive = data['isActive'] as bool? ?? true;
      if (!isActive) return false;
      final name = (data['schoolName'] as String? ?? '').trim().toLowerCase();
      return name == target;
    });
  }

  /// Super Admin updates an Admin's name and/or assigned school (enforcing 1 active admin per school).
  Future<void> updateAdmin({
    required UserModel admin,
    required String newName,
    required String newSchool,
    UserModel? actor,
  }) async {
    final trimmedName = newName.trim();
    final trimmedSchool = newSchool.trim();
    if (admin.isActive &&
        await schoolHasAdmin(trimmedSchool, excludeUid: admin.uid)) {
      throw StateError(
        'Sekolah "$trimmedSchool" sudah memiliki 1 akun Admin aktif.',
      );
    }
    await _users.doc(admin.uid).update({
      'name': trimmedName,
      'schoolName': trimmedSchool,
    });
    await logActivity(
      category: ActivityCategory.admin,
      action: 'update',
      title: 'Edit Admin: $trimmedName',
      detail: 'Sekolah: $trimmedSchool (${admin.email})',
      actorUid: actor?.uid ?? '',
      actorName: actor?.name ?? 'Super Admin',
      actorRole: actor?.role ?? UserRole.superAdmin,
      schoolName: trimmedSchool,
    );
  }

  /// Super Admin soft-deletes (deactivates) or reactivates a School Admin.
  Future<void> setAdminActive({
    required UserModel admin,
    required bool isActive,
    UserModel? actor,
  }) async {
    if (isActive &&
        await schoolHasAdmin(admin.schoolName, excludeUid: admin.uid)) {
      throw StateError(
        'Sekolah "${admin.schoolName}" sudah memiliki Admin aktif lain.',
      );
    }
    final now = DateTime.now();
    await _users.doc(admin.uid).update({
      'isActive': isActive,
      'deactivatedByName': isActive ? '' : (actor?.name ?? 'Super Admin'),
      'deactivatedAt': isActive ? null : Timestamp.fromDate(now),
    });
    await logActivity(
      category: ActivityCategory.admin,
      action: isActive ? 'activate' : 'deactivate',
      title: isActive
          ? 'Aktifkan Admin: ${admin.name}'
          : 'Nonaktifkan Admin: ${admin.name}',
      detail: 'Sekolah: ${admin.schoolName} (${admin.email})',
      actorUid: actor?.uid ?? '',
      actorName: actor?.name ?? 'Super Admin',
      actorRole: actor?.role ?? UserRole.superAdmin,
      schoolName: admin.schoolName,
    );
  }

  /// Stream UIDs of rejected or deactivated students in [schoolName] so Guru views can exclude them.
  Stream<Set<String>> streamRejectedStudentUids(String schoolName) {
    final target = schoolName.trim().toLowerCase();
    if (target.isEmpty) return Stream.value(const <String>{});
    return _users.where('role', isEqualTo: UserRole.siswa).snapshots().map(
      (snapshot) {
        return snapshot.docs
            .map((doc) => UserModel.fromMap(doc.data()))
            .where((u) =>
                u.schoolName.trim().toLowerCase() == target &&
                (u.verificationStatus == VerificationAction.rejected ||
                    !u.isActive))
            .map((u) => u.uid)
            .toSet();
      },
    );
  }

  /// Admin Sekolah activates or deactivates a single student account.
  Future<void> setStudentActive({
    required UserModel student,
    required UserModel admin,
    required bool isActive,
  }) async {
    final now = DateTime.now();
    await _users.doc(student.uid).update({
      'isActive': isActive,
      'deactivatedByName': isActive ? '' : admin.name,
      'deactivatedAt': isActive ? null : Timestamp.fromDate(now),
    });
    await logActivity(
      category: ActivityCategory.studentStatus,
      action: isActive ? 'activate' : 'deactivate',
      title: isActive
          ? 'Aktifkan Siswa: ${student.name}'
          : 'Nonaktifkan Siswa: ${student.name}',
      detail: 'Kelas ${student.studentClass.isEmpty ? '-' : student.studentClass}',
      actorUid: admin.uid,
      actorName: admin.name,
      actorRole: admin.role,
      schoolName: student.schoolName,
    );
  }

  /// Admin Sekolah deactivates all active students in [graduatingGrade] (9 for SMP, 12 for SMA).
  /// Returns the number of deactivated accounts.
  Future<int> deactivateGraduatingStudents({
    required String schoolName,
    required int graduatingGrade,
    required UserModel admin,
  }) async {
    final targetSchool = schoolName.trim().toLowerCase();
    if (targetSchool.isEmpty) return 0;

    final snap = await _users.where('role', isEqualTo: UserRole.siswa).get();
    final matchingDocs = snap.docs.where((doc) {
      final user = UserModel.fromMap(doc.data());
      return user.schoolName.trim().toLowerCase() == targetSchool &&
          user.isActive &&
          user.gradeNumber == graduatingGrade;
    }).toList();

    if (matchingDocs.isEmpty) return 0;

    final now = Timestamp.fromDate(DateTime.now());
    const chunkSize = 400;
    for (var i = 0; i < matchingDocs.length; i += chunkSize) {
      final end = (i + chunkSize < matchingDocs.length)
          ? i + chunkSize
          : matchingDocs.length;
      final batch = _db.batch();
      for (final doc in matchingDocs.sublist(i, end)) {
        batch.update(doc.reference, {
          'isActive': false,
          'deactivatedByName': admin.name,
          'deactivatedAt': now,
        });
      }
      await batch.commit();
    }
    await logActivity(
      category: ActivityCategory.studentStatus,
      action: 'bulk_deactivate',
      title: 'Nonaktifkan Massal Kelas $graduatingGrade',
      detail: '${matchingDocs.length} akun siswa kelas $graduatingGrade dinonaktifkan',
      actorUid: admin.uid,
      actorName: admin.name,
      actorRole: admin.role,
      schoolName: schoolName,
    );
    return matchingDocs.length;
  }

  /// Update student's class (e.g. "8" for SMP or "11 RPL 1" for SMA).
  Future<void> updateStudentClass(String uid, String studentClass) async {
    await _users.doc(uid).update({
      'studentClass': studentClass.trim(),
    });
  }

  /// Update user's school name (resets teacher verification only for students)
  Future<void> updateUserSchool(
    String uid,
    String schoolName, {
    bool isGuru = false,
  }) async {
    await _users.doc(uid).update({
      'schoolName': schoolName.trim(),
      if (!isGuru) ...{
        'isVerifiedByTeacher': false,
        'verificationStatus': VerificationAction.pending,
        'verifiedByName': '',
        'verifiedByUid': '',
      },
    });
  }

  /// Guru verifies or rejects a student's data and records an audit log
  Future<void> setStudentVerification({
    required UserModel student,
    required UserModel guru,
    required String action,
    String note = '',
  }) async {
    final now = DateTime.now();
    await _users.doc(student.uid).update({
      'isVerifiedByTeacher': action == VerificationAction.verified,
      'verificationStatus': action,
      'verifiedByName': guru.name,
      'verifiedByUid': guru.uid,
      'verifiedAt': Timestamp.fromDate(now),
    });

    final logRef = _verificationLogs.doc();
    final log = VerificationLogModel(
      id: logRef.id,
      targetRole: UserRole.siswa,
      studentUid: student.uid,
      studentName: student.name,
      studentClass: student.studentClass,
      schoolName: student.schoolName,
      action: action,
      guruUid: guru.uid,
      guruName: guru.name,
      note: note.trim(),
      createdAt: now,
    );
    await logRef.set(log.toMap());
    await logActivity(
      category: ActivityCategory.verification,
      action: action,
      title: action == VerificationAction.verified
          ? 'Verifikasi Siswa: ${student.name}'
          : 'Tolak Siswa: ${student.name}',
      detail: note.trim().isEmpty
          ? 'Kelas ${student.studentClass}'
          : 'Kelas ${student.studentClass} · Catatan: ${note.trim()}',
      actorUid: guru.uid,
      actorName: guru.name,
      actorRole: guru.role,
      schoolName: student.schoolName,
    );
  }

  /// Admin / Super Admin verifies or rejects a Guru account and records an audit log
  Future<void> setGuruVerification({
    required UserModel guru,
    required UserModel superAdmin,
    required String action,
    String note = '',
  }) async {
    final now = DateTime.now();
    await _users.doc(guru.uid).update({
      'isVerifiedByTeacher': action == VerificationAction.verified,
      'verificationStatus': action,
      'verifiedByName': superAdmin.name,
      'verifiedByUid': superAdmin.uid,
      'verifiedAt': Timestamp.fromDate(now),
    });

    final logRef = _verificationLogs.doc();
    final log = VerificationLogModel(
      id: logRef.id,
      targetRole: UserRole.guru,
      studentUid: guru.uid,
      studentName: guru.name,
      studentClass: '',
      schoolName: guru.schoolName,
      action: action,
      guruUid: superAdmin.uid,
      guruName: superAdmin.name,
      note: note.trim(),
      createdAt: now,
    );
    await logRef.set(log.toMap());
    await logActivity(
      category: ActivityCategory.verification,
      action: action,
      title: action == VerificationAction.verified
          ? 'Verifikasi Guru: ${guru.name}'
          : 'Tolak Guru: ${guru.name}',
      detail: note.trim().isEmpty ? guru.email : '${guru.email} · Catatan: ${note.trim()}',
      actorUid: superAdmin.uid,
      actorName: superAdmin.name,
      actorRole: superAdmin.role,
      schoolName: guru.schoolName,
    );
  }

  /// Stream student verification & rejection history for [schoolName], newest first
  Stream<List<VerificationLogModel>> streamVerificationLogs(String schoolName) {
    final target = schoolName.trim().toLowerCase();
    if (target.isEmpty) return Stream.value(const []);
    return _verificationLogs.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => VerificationLogModel.fromMap(doc.data(), doc.id))
          .where((l) =>
              l.targetRole == UserRole.siswa &&
              l.schoolName.trim().toLowerCase() == target)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Stream Guru verification & rejection history (optionally scoped by [schoolName]), newest first
  Stream<List<VerificationLogModel>> streamGuruVerificationLogs({
    String? schoolName,
  }) {
    final targetSchool = schoolName?.trim().toLowerCase() ?? '';
    return _verificationLogs.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => VerificationLogModel.fromMap(doc.data(), doc.id))
          .where((l) =>
              l.targetRole == UserRole.guru &&
              (targetSchool.isEmpty ||
                  l.schoolName.trim().toLowerCase() == targetSchool))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // ─── ANNUAL DATABASE RESET (Super Admin) ──────────────────────────────────

  Stream<Map<String, dynamic>?> streamMaintenanceStatus() {
    return _maintenanceDoc.snapshots().map((doc) => doc.data());
  }

  Future<int> _deleteDocsInBatches(List<DocumentReference> refs) async {
    var deleted = 0;
    const chunkSize = 400;
    for (var i = 0; i < refs.length; i += chunkSize) {
      final end = (i + chunkSize < refs.length) ? i + chunkSize : refs.length;
      final batch = _db.batch();
      for (final ref in refs.sublist(i, end)) {
        batch.delete(ref);
      }
      await batch.commit();
      deleted += end - i;
    }
    return deleted;
  }

  /// Resets only bully reports (`bully_reports`) annually.
  /// Schools, user accounts, SOS sessions, and logs are preserved.
  Future<Map<String, int>> resetAnnualDatabase({
    required UserModel superAdmin,
  }) async {
    final reportsSnap = await _bullyReports.get();
    final deletedReports = await _deleteDocsInBatches(
      reportsSnap.docs.map((d) => d.reference).toList(),
    );

    final now = DateTime.now();
    await _maintenanceDoc.set({
      'lastResetYear': now.year,
      'lastResetAt': Timestamp.fromDate(now),
      'lastResetBy': superAdmin.name,
      'lastResetByUid': superAdmin.uid,
      'scope': 'reports_only',
      'deletedReports': deletedReports,
    });

    return {
      'reports': deletedReports,
    };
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

  // ─── BULLY REPORT OPERATIONS ───────────────────────────────────────────────

  Future<void> createBullyReport({
    required String reporterUid,
    required String reporterName,
    String reporterClass = '',
    String schoolName = '',
    required String category,
    required String what,
    required String who,
    required String whenOccurred,
    required String whereOccurred,
    required String why,
    required String how,
  }) async {
    final docRef = _bullyReports.doc();
    final summary =
        'Apa: ${what.trim()}\nSiapa: ${who.trim()}\nKapan: ${whenOccurred.trim()}\nDi mana: ${whereOccurred.trim()}\nMengapa: ${why.trim()}\nBagaimana: ${how.trim()}';
    final report = BullyReportModel(
      id: docRef.id,
      reporterUid: reporterUid,
      reporterName: reporterName,
      reporterClass: reporterClass,
      schoolName: schoolName,
      category: category,
      what: what.trim(),
      who: who.trim(),
      whenOccurred: whenOccurred.trim(),
      whereOccurred: whereOccurred.trim(),
      why: why.trim(),
      how: how.trim(),
      description: summary,
      createdAt: DateTime.now(),
    );
    await docRef.set(report.toMap());
  }

  /// Stream bully reports, optionally filtered by schoolName or reporterUid
  Stream<List<BullyReportModel>> streamBullyReports({
    String schoolName = '',
    String reporterUid = '',
  }) {
    return _bullyReports.snapshots().map((snapshot) {
      var list = snapshot.docs
          .map((doc) => BullyReportModel.fromMap(doc.data(), doc.id))
          .toList();
      if (schoolName.isNotEmpty) {
        final target = schoolName.toLowerCase();
        list = list.where((r) => r.schoolName.toLowerCase() == target).toList();
      }
      if (reporterUid.isNotEmpty) {
        list = list.where((r) => r.reporterUid == reporterUid).toList();
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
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
    String schoolName = '',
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
        schoolName: schoolName,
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

  /// Stream all SOS sessions (active and completed), sorted newest first
  Stream<List<SosSessionModel>> streamAllSosSessions() {
    return _sosSessions.snapshots().map((snapshot) {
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
