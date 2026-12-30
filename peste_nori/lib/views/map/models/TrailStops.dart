import 'package:maplibre_gl/maplibre_gl.dart';

import 'HikingRoute.dart';

typedef TrailStop = ({String name, LatLng point});

// © OpenStreetMap contributors, ODbL. Ordered by route, not by proximity.
// The stairs pin marks the entrance approached from Brașov.
const _intermediateStops = <String, List<TrailStop>>{
  'relation/1110961': [
    // way/66371390
    (name: 'Treptele lui Gabony', point: LatLng(45.6411338, 25.6051098)),
    // node/296454793
    (name: 'Vf. Tâmpa', point: LatLng(45.6341687, 25.5929100)),
    // node/3636273839
    (name: 'Șaua Tâmpa', point: LatLng(45.6306234, 25.5903966)),
  ],
};

List<TrailStop> trailStops(HikingRoute route) {
  final stops = _intermediateStops[route.id];
  if (stops == null) return const [];
  final coordinates = route.geometry['coordinates'] as List;
  final parts = route.geometry['type'] == 'MultiLineString'
      ? coordinates
      : [coordinates];
  final lines = parts.whereType<List>().where((line) => line.length >= 2);
  if (lines.isEmpty) return const [];
  LatLng position(List p) => LatLng(
    (p[1] as num).toDouble(),
    (p[0] as num).toDouble(),
  );
  return [
    if (route.from case final name?)
      (name: name, point: position(lines.first.first)),
    ...stops,
    if (route.to case final name?)
      (name: name, point: position(lines.last.last)),
  ];
}
