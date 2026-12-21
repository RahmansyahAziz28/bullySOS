import 'package:cloud_firestore/cloud_firestore.dart';

class UserRole {
  static const String siswa = 'siswa';
  static const String guru = 'guru';
  static const String admin = 'admin';
  static const String superAdmin = 'super_admin';

  static String label(String role) {
    switch (role) {
      case superAdmin:
        return 'Super Admin';
      case admin:
        return 'Admin';
      case guru:
        return 'Guru';
      case siswa:
      default:
        return 'Siswa';
    }
  }
}

class SchoolLevel {
  static const String smp = 'SMP';
  static const String sma = 'SMA';

  static const List<String> all = [smp, sma];

  static String label(String level) {
    return level == smp ? 'SMP / Sederajat (Kelas 7–9)' : 'SMA / SMK / Sederajat (Kelas 10–12)';
  }

  static String shortLabel(String level) {
    return level == smp ? 'SMP' : 'SMA/SMK';
  }

  static String normalize(String? raw, {String schoolName = ''}) {
    final upper = (raw ?? '').trim().toUpperCase();
    if (upper == smp) return smp;
    if (upper == sma || upper == 'SMK' || upper == 'MA') return sma;
    final lowerName = schoolName.trim().toLowerCase();
    if (lowerName.contains('smp') || lowerName.contains('mts')) {
      return smp;
    }
    return sma;
  }

  static List<int> gradesFor(String level) {
    return level == smp ? const [7, 8, 9] : const [10, 11, 12];
  }

  static int graduatingGradeFor(String level) {
    return level == smp ? 9 : 12;
  }
}

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String schoolName;
  final String phone;
  final String parentPhone1;
  final String parentPhone2;
  final String studentClass;
  final bool isActive;
  final String deactivatedByName;
  final DateTime? deactivatedAt;
  final bool isVerifiedByTeacher;
  final String verificationStatus;
  final String verifiedByName;
  final String verifiedByUid;
  final DateTime? verifiedAt;
  final String fcmToken;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.role = UserRole.siswa,
    this.schoolName = '',
    this.phone = '',
    this.parentPhone1 = '',
    this.parentPhone2 = '',
    this.studentClass = '',
    this.isActive = true,
    this.deactivatedByName = '',
    this.deactivatedAt,
    this.isVerifiedByTeacher = false,
    this.verificationStatus = 'pending',
    this.verifiedByName = '',
    this.verifiedByUid = '',
    this.verifiedAt,
    required this.fcmToken,
    required this.createdAt,
  });

  /// Extracts numeric grade (7–12) from [studentClass], supporting both digits
  /// (e.g. "11 RPL 1", "9") and legacy Roman numerals (e.g. "X IPA 1", "XII").
  int? get gradeNumber {
    final trimmed = studentClass.trim().toUpperCase();
    if (trimmed.isEmpty) return null;
    final numMatch =
        RegExp(r'^(1[0-2]|[7-9])(?:\s|[A-Z]|$)').firstMatch(trimmed);
    if (numMatch != null) {
      return int.tryParse(numMatch.group(1)!);
    }
    final romanMatch =
        RegExp(r'^(XII|XI|X|IX|VIII|VII)\b').firstMatch(trimmed);
    if (romanMatch != null) {
      switch (romanMatch.group(1)) {
        case 'VII':
          return 7;
        case 'VIII':
          return 8;
        case 'IX':
          return 9;
        case 'X':
          return 10;
        case 'XI':
          return 11;
        case 'XII':
          return 12;
      }
    }
    return null;
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final verified = map['isVerifiedByTeacher'] as bool? ?? false;
    return UserModel(
      uid: map['uid'] as String? ?? '',
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      role: map['role'] as String? ?? UserRole.siswa,
      schoolName: map['schoolName'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      parentPhone1: map['parentPhone1'] as String? ?? '',
      parentPhone2: map['parentPhone2'] as String? ?? '',
      studentClass: map['studentClass'] as String? ?? '',
      isActive: map['isActive'] as bool? ?? true,
      deactivatedByName: map['deactivatedByName'] as String? ?? '',
      deactivatedAt: map['deactivatedAt'] is Timestamp
          ? (map['deactivatedAt'] as Timestamp).toDate()
          : null,
      isVerifiedByTeacher: verified,
      verificationStatus:
          map['verificationStatus'] as String? ?? (verified ? 'verified' : 'pending'),
      verifiedByName: map['verifiedByName'] as String? ?? '',
      verifiedByUid: map['verifiedByUid'] as String? ?? '',
      verifiedAt: map['verifiedAt'] is Timestamp
          ? (map['verifiedAt'] as Timestamp).toDate()
          : null,
      fcmToken: map['fcmToken'] as String? ?? '',
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'schoolName': schoolName,
      'phone': phone,
      'parentPhone1': parentPhone1,
      'parentPhone2': parentPhone2,
      'studentClass': studentClass,
      'isActive': isActive,
      'deactivatedByName': deactivatedByName,
      if (deactivatedAt != null)
        'deactivatedAt': Timestamp.fromDate(deactivatedAt!),
      'isVerifiedByTeacher': isVerifiedByTeacher,
      'verificationStatus': verificationStatus,
      'verifiedByName': verifiedByName,
      'verifiedByUid': verifiedByUid,
      if (verifiedAt != null) 'verifiedAt': Timestamp.fromDate(verifiedAt!),
      'fcmToken': fcmToken,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? role,
    String? schoolName,
    String? phone,
    String? parentPhone1,
    String? parentPhone2,
    String? studentClass,
    bool? isActive,
    String? deactivatedByName,
    DateTime? deactivatedAt,
    bool? isVerifiedByTeacher,
    String? verificationStatus,
    String? verifiedByName,
    String? verifiedByUid,
    DateTime? verifiedAt,
    String? fcmToken,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      schoolName: schoolName ?? this.schoolName,
      phone: phone ?? this.phone,
      parentPhone1: parentPhone1 ?? this.parentPhone1,
      parentPhone2: parentPhone2 ?? this.parentPhone2,
      studentClass: studentClass ?? this.studentClass,
      isActive: isActive ?? this.isActive,
      deactivatedByName: deactivatedByName ?? this.deactivatedByName,
      deactivatedAt: deactivatedAt ?? this.deactivatedAt,
      isVerifiedByTeacher: isVerifiedByTeacher ?? this.isVerifiedByTeacher,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      verifiedByName: verifiedByName ?? this.verifiedByName,
      verifiedByUid: verifiedByUid ?? this.verifiedByUid,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      fcmToken: fcmToken ?? this.fcmToken,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
