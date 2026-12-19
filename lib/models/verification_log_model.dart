import 'package:cloud_firestore/cloud_firestore.dart';

class VerificationAction {
  static const String verified = 'verified';
  static const String rejected = 'rejected';
  static const String pending = 'pending';
}

class VerificationLogModel {
  final String id;
  final String targetRole;
  final String studentUid;
  final String studentName;
  final String studentClass;
  final String schoolName;
  final String action;
  final String guruUid;
  final String guruName;
  final String note;
  final DateTime createdAt;

  const VerificationLogModel({
    required this.id,
    this.targetRole = 'siswa',
    required this.studentUid,
    required this.studentName,
    this.studentClass = '',
    this.schoolName = '',
    required this.action,
    required this.guruUid,
    required this.guruName,
    this.note = '',
    required this.createdAt,
  });

  factory VerificationLogModel.fromMap(Map<String, dynamic> map, String docId) {
    return VerificationLogModel(
      id: docId,
      targetRole: map['targetRole'] as String? ?? 'siswa',
      studentUid: map['studentUid'] as String? ?? '',
      studentName: map['studentName'] as String? ?? '',
      studentClass: map['studentClass'] as String? ?? '',
      schoolName: map['schoolName'] as String? ?? '',
      action: map['action'] as String? ?? VerificationAction.verified,
      guruUid: map['guruUid'] as String? ?? '',
      guruName: map['guruName'] as String? ?? '',
      note: map['note'] as String? ?? '',
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'targetRole': targetRole,
      'studentUid': studentUid,
      'studentName': studentName,
      'studentClass': studentClass,
      'schoolName': schoolName,
      'action': action,
      'guruUid': guruUid,
      'guruName': guruName,
      'note': note,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
