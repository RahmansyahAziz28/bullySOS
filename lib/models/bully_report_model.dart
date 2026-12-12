import 'package:cloud_firestore/cloud_firestore.dart';

class BullyCategory {
  static const String fisik = 'Kekerasan Fisik';
  static const String verbal = 'Kekerasan Verbal';
  static const String asusila = 'Tindak Asusila';

  static const List<String> all = [fisik, verbal, asusila];
}

class BullyReportModel {
  final String id;
  final String reporterUid;
  final String reporterName;
  final String reporterClass;
  final String schoolName;
  final String category;
  final String description;
  final DateTime createdAt;

  const BullyReportModel({
    required this.id,
    required this.reporterUid,
    required this.reporterName,
    this.reporterClass = '',
    this.schoolName = '',
    required this.category,
    required this.description,
    required this.createdAt,
  });

  factory BullyReportModel.fromMap(Map<String, dynamic> map, String docId) {
    return BullyReportModel(
      id: docId,
      reporterUid: map['reporterUid'] as String? ?? '',
      reporterName: map['reporterName'] as String? ?? '',
      reporterClass: map['reporterClass'] as String? ?? '',
      schoolName: map['schoolName'] as String? ?? '',
      category: map['category'] as String? ?? BullyCategory.fisik,
      description: map['description'] as String? ?? '',
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reporterUid': reporterUid,
      'reporterName': reporterName,
      'reporterClass': reporterClass,
      'schoolName': schoolName,
      'category': category,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
