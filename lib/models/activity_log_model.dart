import 'package:cloud_firestore/cloud_firestore.dart';

class ActivityCategory {
  static const String school = 'school';
  static const String admin = 'admin';
  static const String studentStatus = 'student_status';
  static const String verification = 'verification';

  static String label(String category) {
    switch (category) {
      case school:
        return 'Sekolah';
      case admin:
        return 'Admin';
      case studentStatus:
        return 'Status Siswa';
      case verification:
        return 'Verifikasi';
      default:
        return 'Aktivitas';
    }
  }
}

/// Unified audit log entry for all CRUD (School, Admin), student deactivation,
/// and verification actions across SYLVA.
class ActivityLogModel {
  final String id;
  final String category; // school, admin, student_status, verification
  final String action; // create, update, deactivate, activate, bulk_deactivate, verified, rejected
  final String title;
  final String detail;
  final String actorUid;
  final String actorName;
  final String actorRole;
  final String schoolName;
  final DateTime createdAt;

  const ActivityLogModel({
    required this.id,
    required this.category,
    required this.action,
    required this.title,
    this.detail = '',
    this.actorUid = '',
    this.actorName = '',
    this.actorRole = '',
    this.schoolName = '',
    required this.createdAt,
  });

  factory ActivityLogModel.fromMap(Map<String, dynamic> map, String docId) {
    return ActivityLogModel(
      id: docId,
      category: map['category'] as String? ?? ActivityCategory.verification,
      action: map['action'] as String? ?? '',
      title: map['title'] as String? ?? '',
      detail: map['detail'] as String? ?? '',
      actorUid: map['actorUid'] as String? ?? '',
      actorName: map['actorName'] as String? ?? '',
      actorRole: map['actorRole'] as String? ?? '',
      schoolName: map['schoolName'] as String? ?? '',
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'category': category,
      'action': action,
      'title': title,
      'detail': detail,
      'actorUid': actorUid,
      'actorName': actorName,
      'actorRole': actorRole,
      'schoolName': schoolName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
