import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:peste_nori/views/map/services/TrailDirections.dart';

void main() {
  const directions = TrailDirections(LatLng(46, 26));
  const start = LatLng(45, 25);

  test('driving is offered only beyond 5 km', () {
    expect(TrailDirections.offerDriving(5000), isFalse);
    expect(TrailDirections.offerDriving(5001), isTrue);
  });

  test('external directions use latitude first and omit user coordinates', () {
    expect(directions.androidNavigation(false).toString(),
        'google.navigation:q=46.0,26.0&mode=w');
    expect(directions.androidNavigation(true).toString(),
        'google.navigation:q=46.0,26.0&mode=d');
    expect(directions.maps(true).queryParameters, {
      'api': '1',
      'destination': '46.0,26.0',
      'travelmode': 'driving',
    });
    expect(directions.maps(false).queryParameters['travelmode'], 'walking');
  });

  test(
    'walking converts longitude-first GeoJSON into map coordinates',
    () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['lonlats'], '25.0,45.0|26.0,46.0');
        return http.Response(
          '{"features":[{"geometry":{"type":"LineString","coordinates":[[25,45,300],[26,46,340]]}}]}',
          200,
        );
      });
      expect(await directions.walk(start, client), [
        start,
        directions.destination,
      ]);
    },
  );

  test('failed or empty routes cannot be shown as walkable paths', () async {
    for (final response in [
      http.Response('unavailable', 503),
      http.Response(
        '{"features":[{"geometry":{"type":"LineString","coordinates":[]}}]}',
        200,
      ),
    ]) {
      final client = MockClient((_) async => response);
      await expectLater(directions.walk(start, client), throwsFormatException);
    }
  });
}
