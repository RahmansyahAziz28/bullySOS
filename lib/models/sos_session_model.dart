import 'package:cloud_firestore/cloud_firestore.dart';

class SosSessionModel {
  final String sessionId;
  final String victimUid;
  final String victimName;
  final String victimPhone;
  final String victimParentPhone1;
  final String victimParentPhone2;
  final String victimClass;
  final String schoolName;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final bool isActive;

  const SosSessionModel({
    required this.sessionId,
    required this.victimUid,
    required this.victimName,
    this.victimPhone = '',
    this.victimParentPhone1 = '',
    this.victimParentPhone2 = '',
    this.victimClass = '',
    this.schoolName = '',
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.isActive,
  });

  factory SosSessionModel.fromMap(Map<String, dynamic> map, String docId) {
    return SosSessionModel(
      sessionId: docId,
      victimUid: map['victimUid'] as String? ?? '',
      victimName: map['victimName'] as String? ?? '',
      victimPhone: map['victimPhone'] as String? ?? '',
      victimParentPhone1: map['victimParentPhone1'] as String? ?? '',
      victimParentPhone2: map['victimParentPhone2'] as String? ?? '',
      victimClass: map['victimClass'] as String? ?? '',
      schoolName: map['schoolName'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      timestamp: map['timestamp'] is Timestamp
          ? (map['timestamp'] as Timestamp).toDate()
          : DateTime.now(),
      isActive: map['isActive'] as bool? ?? false,
    );
  }

  factory SosSessionModel.fromSnapshot(DocumentSnapshot snapshot) {
    final data = snapshot.data() as Map<String, dynamic>? ?? {};
    return SosSessionModel.fromMap(data, snapshot.id);
  }

  Map<String, dynamic> toMap() {
    return {
      'sessionId': sessionId,
      'victimUid': victimUid,
      'victimName': victimName,
      'victimPhone': victimPhone,
      'victimParentPhone1': victimParentPhone1,
      'victimParentPhone2': victimParentPhone2,
      'victimClass': victimClass,
      'schoolName': schoolName,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': Timestamp.fromDate(timestamp),
      'isActive': isActive,
    };
  }

  SosSessionModel copyWith({
    String? sessionId,
    String? victimUid,
    String? victimName,
    String? victimPhone,
    String? victimParentPhone1,
    String? victimParentPhone2,
    String? victimClass,
    String? schoolName,
    double? latitude,
    double? longitude,
    DateTime? timestamp,
    bool? isActive,
  }) {
    return SosSessionModel(
      sessionId: sessionId ?? this.sessionId,
      victimUid: victimUid ?? this.victimUid,
      victimName: victimName ?? this.victimName,
      victimPhone: victimPhone ?? this.victimPhone,
      victimParentPhone1: victimParentPhone1 ?? this.victimParentPhone1,
      victimParentPhone2: victimParentPhone2 ?? this.victimParentPhone2,
      victimClass: victimClass ?? this.victimClass,
      schoolName: schoolName ?? this.schoolName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timestamp: timestamp ?? this.timestamp,
      isActive: isActive ?? this.isActive,
    );
  }
}
