import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';

class TrailDirections {
  final LatLng destination;
  const TrailDirections(this.destination);

  static bool offerDriving(double meters) => meters > 5000;

  Uri androidNavigation(bool drive) => Uri.parse(
    'google.navigation:q=${destination.latitude},${destination.longitude}'
    '&mode=${drive ? 'd' : 'w'}',
  );

  Uri maps(bool drive) => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '${destination.latitude},${destination.longitude}',
    'travelmode': drive ? 'driving' : 'walking',
  });

  Future<List<LatLng>> walk(LatLng from, http.Client client) async {
    final uri = Uri.https('brouter.de', '/brouter', {
      'lonlats':
          '${from.longitude},${from.latitude}|${destination.longitude},${destination.latitude}',
      'profile': 'hiking-mountain',
      'alternativeidx': '0',
      'format': 'geojson',
    });
    final response = await client.get(uri).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw const FormatException();
    final geometry = jsonDecode(response.body)['features'][0]['geometry'];
    if (geometry['type'] != 'LineString') throw const FormatException();
    final points = <LatLng>[];
    for (final point in geometry['coordinates'] as List) {
      final lat = (point[1] as num).toDouble();
      final lon = (point[0] as num).toDouble();
      if (lat.abs() > 90 || lon.abs() > 180) throw const FormatException();
      points.add(LatLng(lat, lon));
    }
    if (points.length < 2) throw const FormatException();
    return points;
  }
}
