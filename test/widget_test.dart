import 'package:flutter_test/flutter_test.dart';

import 'package:bullyfy/models/user_model.dart';
import 'package:bullyfy/services/email_otp_service.dart';
import 'package:bullyfy/utils/distance_helper.dart';
import 'package:bullyfy/utils/validators.dart';

void main() {
  test('formatDistance shows meters below 1 km', () {
    expect(DistanceHelper.formatDistance(0.25), '250 m');
  });

  test('formatDistance shows km at or above 1 km', () {
    expect(DistanceHelper.formatDistance(2.345), '2.3 km');
  });

  test('calculateDistanceKm returns 0 for identical points', () {
    expect(DistanceHelper.calculateDistanceKm(-6.2, 106.8, -6.2, 106.8), 0);
  });

  test('validateEmail accepts valid emails and rejects invalid ones', () {
    expect(Validators.validateEmail('siswa@gmail.com'), isNull);
    expect(Validators.validateEmail(''), isNotNull);
    expect(Validators.validateEmail('bukan-email'), isNotNull);
    expect(Validators.validateEmail('a@b.c'), isNotNull);
  });

  test('isTeacherBelajarEmail detects SD, SMP, SMA teacher belajar.id domains', () {
    expect(Validators.isTeacherBelajarEmail('budi@guru.sd.belajar.id'), isTrue);
    expect(Validators.isTeacherBelajarEmail('siti@guru.smp.belajar.id'), isTrue);
    expect(Validators.isTeacherBelajarEmail('andi@guru.sma.belajar.id'), isTrue);
    expect(Validators.isTeacherBelajarEmail('siswa@sma.belajar.id'), isFalse);
    expect(Validators.isTeacherBelajarEmail('guru@gmail.com'), isFalse);
  });

  test('generateOtp produces a 6-digit numeric code', () {
    final otp = EmailOtpService.generateOtp();
    expect(otp.length, 6);
    expect(int.tryParse(otp), isNotNull);
  });

  test('validatePhone enforces 08/+62 prefix and 10-15 digits', () {
    expect(Validators.validatePhone('081234567890'), isNull);
    expect(Validators.validatePhone('+6281234567890'), isNull);
    expect(Validators.validatePhone(''), isNotNull);
    expect(Validators.validatePhone('1234567890'), isNotNull);
    expect(Validators.validatePhone('08123'), isNotNull);
    expect(Validators.validatePhone('081234abcd'), isNotNull);
    expect(
      Validators.normalizePhone('+6281234567890'),
      Validators.normalizePhone('081234567890'),
    );
  });

  test('validateName and validatePassword enforce minimum rules', () {
    expect(Validators.validateName('Budi Santoso'), isNull);
    expect(Validators.validateName('12345'), isNotNull);
    expect(Validators.validateName('Ab'), isNotNull);
    expect(Validators.validatePassword('123456'), isNull);
    expect(Validators.validatePassword('   '), isNotNull);
    expect(Validators.validatePassword('123'), isNotNull);
  });

  test('validateNpsn enforces exactly 8 numeric digits', () {
    expect(Validators.validateNpsn('20100001'), isNull);
    expect(Validators.validateNpsn(''), isNotNull);
    expect(Validators.validateNpsn('1234567'), isNotNull);
    expect(Validators.validateNpsn('2010000a'), isNotNull);
  });

  test('SchoolLevel normalizes SMP/SMA and graduating grades', () {
    expect(SchoolLevel.normalize('SMP'), SchoolLevel.smp);
    expect(SchoolLevel.normalize(null, schoolName: 'SMP Negeri 1'), SchoolLevel.smp);
    expect(SchoolLevel.normalize(null, schoolName: 'SMK Negeri 2'), SchoolLevel.sma);
    expect(SchoolLevel.gradesFor(SchoolLevel.smp), [7, 8, 9]);
    expect(SchoolLevel.gradesFor(SchoolLevel.sma), [10, 11, 12]);
    expect(SchoolLevel.graduatingGradeFor(SchoolLevel.smp), 9);
    expect(SchoolLevel.graduatingGradeFor(SchoolLevel.sma), 12);
  });

  test('UserModel.gradeNumber parses numeric and Roman grades 7-12', () {
    UserModel make(String cls) => UserModel(
          uid: 'u1',
          name: 'Siswa',
          email: 's@test.com',
          studentClass: cls,
          fcmToken: '',
          createdAt: DateTime(2026),
        );
    expect(make('7').gradeNumber, 7);
    expect(make('9A').gradeNumber, 9);
    expect(make('9 A').gradeNumber, 9);
    expect(make('11 RPL 1').gradeNumber, 11);
    expect(make('12 IPA 2').gradeNumber, 12);
    expect(make('X IPA 1').gradeNumber, 10);
    expect(make('XI MTK 3').gradeNumber, 11);
    expect(make('XII IPS 1').gradeNumber, 12);
    expect(make('IX B').gradeNumber, 9);
  });
}
