import 'package:flutter_test/flutter_test.dart';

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
}
