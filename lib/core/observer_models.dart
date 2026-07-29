import 'dart:math' as math;

/// WGS84 reference ellipsoid.
abstract final class Wgs84 {
  static const double semiMajorAxisMeters = 6378137.0;
  static const double inverseFlattening = 298.257223563;
  static const double flattening = 1 / inverseFlattening;
  static const double eccentricitySquared = flattening * (2 - flattening);

  static ({double x, double y, double z}) geodeticToEcef({
    required double longitudeRadians,
    required double latitudeRadians,
    required double heightMeters,
  }) {
    final sinLatitude = math.sin(latitudeRadians);
    final cosLatitude = math.cos(latitudeRadians);
    final primeVerticalRadius =
        semiMajorAxisMeters /
        math.sqrt(1 - eccentricitySquared * sinLatitude * sinLatitude);
    return (
      x:
          (primeVerticalRadius + heightMeters) *
          cosLatitude *
          math.cos(longitudeRadians),
      y:
          (primeVerticalRadius + heightMeters) *
          cosLatitude *
          math.sin(longitudeRadians),
      z:
          (primeVerticalRadius * (1 - eccentricitySquared) + heightMeters) *
          sinLatitude,
    );
  }
}
