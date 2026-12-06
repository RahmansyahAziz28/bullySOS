import 'package:flutter_test/flutter_test.dart';

import 'package:bullyfy/utils/distance_helper.dart';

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
}
