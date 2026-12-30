import 'package:flutter_test/flutter_test.dart';
import 'package:peste_nori/views/map/models/HikingRoute.dart';
import 'package:peste_nori/views/map/services/GpsNavigationService.dart';

void main() {
  final gps = GpsNavigationService();
  const route = HikingRoute(
    id: 'test',
    name: 'Test',
    routeType: 'hiking',
    tags: {},
    geometry: {
      'type': 'MultiLineString',
      'coordinates': [
        [
          [0, 0],
          [0, 0.01],
          [0.01, 0.01],
        ],
        [
          [0.02, 0.01],
          [0.03, 0.01],
        ],
      ],
    },
  );
  final start = gps.project(route, 0, 0);
  final bend = gps.project(route, 0.01, 0);
  final target = gps.project(route, 0.01, 0.01);

  test('distance follows bends and decreases with progress', () {
    expect(start.metersTo(target), closeTo(2224, 1));
    expect(bend.metersTo(target), closeTo(1112, 1));
    expect(target.metersTo(target), 0);
    expect(target.metersTo(bend), closeTo(-1112, 1));
  });

  test('no along-trail estimate across gaps or far from trail', () {
    expect(start.metersTo(gps.project(route, 0.01, 0.025)), isNull);
    expect(start.metersTo(gps.project(route, 0.005, 0.005)), isNull);
    expect(gps.project(route, 0.005, 0.005).metersTo(target), isNull);
  });
}
