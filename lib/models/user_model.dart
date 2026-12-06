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

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String phone;
  final String parentPhone1;
  final String parentPhone2;
  final String studentClass;
  final String fcmToken;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.role = UserRole.siswa,
    this.phone = '',
    this.parentPhone1 = '',
    this.parentPhone2 = '',
    this.studentClass = '',
    required this.fcmToken,
    required this.createdAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] as String? ?? '',
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      role: map['role'] as String? ?? UserRole.siswa,
      phone: map['phone'] as String? ?? '',
      parentPhone1: map['parentPhone1'] as String? ?? '',
      parentPhone2: map['parentPhone2'] as String? ?? '',
      studentClass: map['studentClass'] as String? ?? '',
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
      'phone': phone,
      'parentPhone1': parentPhone1,
      'parentPhone2': parentPhone2,
      'studentClass': studentClass,
      'fcmToken': fcmToken,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? role,
    String? phone,
    String? parentPhone1,
    String? parentPhone2,
    String? studentClass,
    String? fcmToken,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      parentPhone1: parentPhone1 ?? this.parentPhone1,
      parentPhone2: parentPhone2 ?? this.parentPhone2,
      studentClass: studentClass ?? this.studentClass,
      fcmToken: fcmToken ?? this.fcmToken,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
