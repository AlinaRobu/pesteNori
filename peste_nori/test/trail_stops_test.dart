import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:peste_nori/views/map/models/HikingRoute.dart';
import 'package:peste_nori/views/map/models/TrailStops.dart';
import 'package:peste_nori/views/map/services/GpsNavigationService.dart';

void main() {
  test('Gabony stops follow the bundled trail in hiking order', () {
    final data = jsonDecode(
      File('assets/hiking_routes.geojson').readAsStringSync(),
    );
    final routes = (data['features'] as List)
        .cast<Map<String, dynamic>>()
        .map(HikingRoute.fromFeature);
    final route = routes.firstWhere((r) => r.id == 'relation/1110961');
    final stops = trailStops(route);
    expect(stops.map((s) => s.name), route.name.split(' - '));
    expect(trailStops(routes.firstWhere((r) => r.id != route.id)), isEmpty);
    final gps = GpsNavigationService();
    final positions = [
      for (final s in stops)
        gps.project(route, s.point.latitude, s.point.longitude),
    ];
    for (final p in positions) {
      expect(p.distanceFromTrailMeters, lessThan(60));
    }
    for (var i = 1; i < positions.length; i++) {
      final a = positions[i - 1];
      final b = positions[i];
      expect(
        b.sectionIndex > a.sectionIndex ||
            (b.sectionIndex == a.sectionIndex && b.sectionAlong > a.sectionAlong),
        isTrue,
        reason: stops[i].name,
      );
    }
  });
}
