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
  final String what;
  final String who;
  final String whenOccurred;
  final String whereOccurred;
  final String why;
  final String how;
  final String description;
  final DateTime createdAt;

  const BullyReportModel({
    required this.id,
    required this.reporterUid,
    required this.reporterName,
    this.reporterClass = '',
    this.schoolName = '',
    required this.category,
    this.what = '',
    this.who = '',
    this.whenOccurred = '',
    this.whereOccurred = '',
    this.why = '',
    this.how = '',
    this.description = '',
    required this.createdAt,
  });

  bool get has5W1H =>
      what.isNotEmpty ||
      who.isNotEmpty ||
      whenOccurred.isNotEmpty ||
      whereOccurred.isNotEmpty ||
      why.isNotEmpty ||
      how.isNotEmpty;

  factory BullyReportModel.fromMap(Map<String, dynamic> map, String docId) {
    return BullyReportModel(
      id: docId,
      reporterUid: map['reporterUid'] as String? ?? '',
      reporterName: map['reporterName'] as String? ?? '',
      reporterClass: map['reporterClass'] as String? ?? '',
      schoolName: map['schoolName'] as String? ?? '',
      category: map['category'] as String? ?? BullyCategory.fisik,
      what: map['what'] as String? ?? '',
      who: map['who'] as String? ?? '',
      whenOccurred: map['whenOccurred'] as String? ?? '',
      whereOccurred: map['whereOccurred'] as String? ?? '',
      why: map['why'] as String? ?? '',
      how: map['how'] as String? ?? '',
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
      'what': what,
      'who': who,
      'whenOccurred': whenOccurred,
      'whereOccurred': whereOccurred,
      'why': why,
      'how': how,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
