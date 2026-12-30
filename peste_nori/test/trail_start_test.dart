import 'package:flutter_test/flutter_test.dart';
import 'package:peste_nori/views/map/services/GpsNavigationService.dart';

void main() {
  test('allows the exact distance and accuracy limits', () {
    GpsNavigationService.checkStart(100, 50);
  });

  test('rejects starts outside the radius and reports distance', () {
    expect(
      () => GpsNavigationService.checkStart(100.1, 5),
      throwsA(isA<TrailStartTooFar>().having((e) => e.meters, 'meters', 100.1)),
    );
  });

  test('rejects unreliable fixes even near the start', () {
    for (final accuracy in [50.1, double.nan, -1.0]) {
      expect(
        () => GpsNavigationService.checkStart(5, accuracy),
        throwsA(GpsNavigationStartError.inaccurate),
      );
    }
  });
}
