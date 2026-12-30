import 'dart:async';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../models/HikingRoute.dart';

class TrailProgress {
  final int sectionIndex;
  final double sectionAlong;

  final double distanceFromTrailMeters;
  final double? remainingMeters;
  final double? routeLengthMeters;
  final double gpsAccuracyMeters;
  final bool offTrail;
  final bool progressAvailable;
  final double? forwardBearing;

  // Only compare chainage on the same continuous section. A point behind
  // the hiker still has a distance, even when walking in reverse.
  double? metersTo(TrailProgress target) {
    if (sectionIndex != target.sectionIndex ||
        offTrail ||
        gpsAccuracyMeters > 50 ||
        !gpsAccuracyMeters.isFinite ||
        distanceFromTrailMeters > 25 ||
        target.distanceFromTrailMeters > 25) {
      return null;
    }
    return target.sectionAlong - sectionAlong;
  }

  const TrailProgress({
    required this.sectionIndex,
    required this.sectionAlong,
    required this.distanceFromTrailMeters,
    required this.remainingMeters,
    required this.routeLengthMeters,
    required this.gpsAccuracyMeters,
    required this.offTrail,
    required this.progressAvailable,
    this.forwardBearing,
  });
}

class _Point {
  final double lat;
  final double lon;

  const _Point(this.lat, this.lon);
}

enum GpsNavigationStartError implements Exception {
  servicesDisabled,
  permissionRequired,
  invalidTrail,
  inaccurate,
}

class TrailStartTooFar implements Exception {
  final double meters;
  final ({double lat, double lon})? destination;
  final Position? origin;
  const TrailStartTooFar(this.meters, {this.destination, this.origin});
}

class GpsNavigationService {
  static const startRadiusMeters = 100;

  static void checkStart(double meters, double accuracy) {
    if (!accuracy.isFinite ||
        accuracy < 0 ||
        accuracy > 50 ||
        !meters.isFinite) {
      throw GpsNavigationStartError.inaccurate;
    }
    if (meters > startRadiusMeters) throw TrailStartTooFar(meters);
  }

  StreamSubscription<Position>? _subscription;

  Future<void> start({
    required HikingRoute route,
    required void Function(Position, TrailProgress) onUpdate,
    required void Function(Object) onError,
  }) async {
    await stop();

    if (!await Geolocator.isLocationServiceEnabled()) {
      throw GpsNavigationStartError.servicesDisabled;
    }

    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw GpsNavigationStartError.permissionRequired;
    }

    final parts = _extractParts(route.geometry);

    if (parts.isEmpty) {
      throw GpsNavigationStartError.invalidTrail;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    final start = parts.first.first;
    final distance = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      start.lat,
      start.lon,
    );
    try {
      checkStart(distance, position.accuracy);
    } on TrailStartTooFar {
      throw TrailStartTooFar(
        distance,
        origin: position,
        destination: (lat: start.lat, lon: start.lon),
      );
    }

    final settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      // Accept improved fixes while the hiker is standing still.
      distanceFilter: 0,
    );

    _subscription = Geolocator.getPositionStream(locationSettings: settings)
        .listen((position) {
          try {
            onUpdate(position, _calculate(parts, position));
          } catch (error) {
            onError(error);
          }
        }, onError: onError);
    // Populate the panel immediately from the fix used to validate the start.
    onUpdate(position, _calculate(parts, position));
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  List<List<_Point>> _extractParts(Map<String, dynamic> geometry) {
    final type = geometry['type'];
    final raw = geometry['coordinates'];

    if (raw is! List) return [];

    final coordinateGroups = type == 'LineString'
        ? [raw]
        : type == 'MultiLineString'
        ? raw
        : <dynamic>[];

    final parts = <List<_Point>>[];

    for (final group in coordinateGroups) {
      if (group is! List) continue;

      final points = <_Point>[];

      for (final coordinate in group) {
        if (coordinate is! List || coordinate.length < 2) {
          continue;
        }

        final lon = coordinate[0];
        final lat = coordinate[1];

        if (lat is! num || lon is! num) continue;

        points.add(_Point(lat.toDouble(), lon.toDouble()));
      }

      if (points.length >= 2) {
        parts.add(points);
      }
    }

    return parts;
  }

  TrailProgress project(HikingRoute route, double latitude, double longitude) =>
      _project(_extractParts(route.geometry), latitude, longitude, 0);

  TrailProgress _calculate(List<List<_Point>> parts, Position position) =>
      _project(parts, position.latitude, position.longitude, position.accuracy);

  TrailProgress _project(
    List<List<_Point>> parts,
    double latitude,
    double longitude,
    double accuracy,
  ) {
    // Local metric projection around the current GPS position.
    // Suitable for calculating nearby trail distances.
    const earthRadius = 6371000.0;

    final latitudeRadians = latitude * math.pi / 180;
    final cosLatitude = math.cos(latitudeRadians);

    double x(_Point point) =>
        (point.lon - longitude) * math.pi / 180 * earthRadius * cosLatitude;

    double y(_Point point) =>
        (point.lat - latitude) * math.pi / 180 * earthRadius;

    double bestDistance = double.infinity;
    double bestAlong = 0;
    double totalLength = 0;
    var closestSection = 0;
    double? trailBearing;
    double? approachBearing;

    // Progress is only unambiguous for a single ordered line.
    final canEstimateProgress = parts.length == 1;

    for (final (index, part) in parts.indexed) {
      double partLength = 0;

      for (var i = 0; i < part.length - 1; i++) {
        final ax = x(part[i]);
        final ay = y(part[i]);
        final bx = x(part[i + 1]);
        final by = y(part[i + 1]);

        final dx = bx - ax;
        final dy = by - ay;

        final lengthSquared = dx * dx + dy * dy;
        if (lengthSquared == 0) continue;

        final t = ((-ax * dx - ay * dy) / lengthSquared).clamp(0.0, 1.0);

        final closestX = ax + t * dx;
        final closestY = ay + t * dy;

        final distance = math.sqrt(closestX * closestX + closestY * closestY);

        // Keep marker positions fixed as the user's latitude changes.
        final meanLat = (part[i].lat + part[i + 1].lat) * math.pi / 360;
        final east =
            (part[i + 1].lon - part[i].lon) *
            math.pi /
            180 *
            earthRadius *
            math.cos(meanLat);
        final length = math.sqrt(east * east + dy * dy);

        if (distance < bestDistance) {
          bestDistance = distance;
          closestSection = index;
          bestAlong = partLength + length * t;
          trailBearing = math.atan2(dx, dy) * 180 / math.pi;
          approachBearing = math.atan2(closestX, closestY) * 180 / math.pi;
        }

        partLength += length;
      }

      totalLength += partLength;
    }

    // Only flag off-trail when GPS uncertainty does not
    // reasonably explain the measured displacement.
    final offTrail = accuracy <= 50 && bestDistance - accuracy > 40;

    return TrailProgress(
      sectionIndex: closestSection,
      sectionAlong: bestAlong,
      distanceFromTrailMeters: bestDistance,
      remainingMeters: canEstimateProgress
          ? math.max(0, totalLength - bestAlong)
          : null,
      routeLengthMeters: canEstimateProgress ? totalLength : null,
      gpsAccuracyMeters: accuracy,
      offTrail: offTrail,
      progressAvailable: canEstimateProgress,
      forwardBearing: offTrail ? approachBearing : trailBearing,
    );
  }
}
