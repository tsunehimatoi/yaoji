import 'dart:isolate';
import 'dart:math' as math;

import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/delta_t.dart' show dtT;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/math_utils.dart' show llrConv, pGst;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/nutation.dart' show hcjj, nutation2;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/solar_lunar_pos.dart'
    show eCoord, gxcMoonLon, gxcSunLon, mCoord, msALonT;

const _astronomicalUnitKm = 149597870.7;
const _earthEquatorialRadiusKm = 6378.1366;
const _earthPolarRatio = 0.99664719;
const _earthEccentricitySquared = 1 - _earthPolarRatio * _earthPolarRatio;
const _sunRadiusKm = 695700.0;
const _moonRadiusKm = 1737.4;
const _atmosphericShadowScale = 1.02;

enum EclipseKind { solar, lunar }

enum EclipseType { partial, total, annular, hybrid, penumbral }

enum EclipseContactKind {
  partialStart,
  centralStart,
  maximum,
  apparentNoon,
  centralEnd,
  partialEnd,
  penumbralStart,
  partialityStart,
  totalityStart,
  totalityEnd,
  partialityEnd,
  penumbralEnd,
}

class EclipseContact {
  const EclipseContact(
    this.code,
    this.kind,
    this.jdUt, {
    this.latitude,
    this.longitude,
  });

  final String code;
  final EclipseContactKind kind;
  final double jdUt;
  final double? latitude;
  final double? longitude;
}

class EclipseEvent {
  const EclipseEvent({
    required this.kind,
    required this.type,
    required this.maximumJdUt,
    required this.startJdUt,
    required this.endJdUt,
    required this.magnitude,
    required this.latitude,
    required this.longitude,
    required this.gamma,
    required this.sunDistanceKm,
    required this.moonDistanceKm,
    required this.contacts,
    this.typeCode = '',
    this.conjunctionJdUt = double.nan,
    this.pathWidthKm = 0,
    this.centralDurationSeconds = 0,
    this.sunAzimuthDegrees = 0,
    this.sunAltitudeDegrees = 0,
    this.besselX = 0,
    this.besselY = 0,
    this.besselDx = 0,
    this.besselDy = 0,
    this.besselPoleY = 0,
    this.besselEclipticAngle = 0,
    this.northPoleSunlit = true,
    this.penumbraRadiusEarths = 0,
    this.umbraRadiusEarths = 0,
    this.lunarPenumbralMagnitude = 0,
    this.lunarUmbralMagnitude = 0,
  });

  final EclipseKind kind;
  final EclipseType type;
  final double maximumJdUt;
  final double startJdUt;
  final double endJdUt;
  final double magnitude;
  final double latitude;
  final double longitude;
  final double gamma;
  final double sunDistanceKm;
  final double moonDistanceKm;
  final List<EclipseContact> contacts;
  final String typeCode;
  final double conjunctionJdUt;
  final double pathWidthKm;
  final double centralDurationSeconds;
  final double sunAzimuthDegrees;
  final double sunAltitudeDegrees;
  final double besselX;
  final double besselY;
  final double besselDx;
  final double besselDy;
  final double besselPoleY;
  final double besselEclipticAngle;
  final bool northPoleSunlit;
  final double penumbraRadiusEarths;
  final double umbraRadiusEarths;
  final double lunarPenumbralMagnitude;
  final double lunarUmbralMagnitude;

  double get maximumJde => maximumJdUt + dtT(maximumJdUt) + 2451545.0;
  double get conjunctionJde =>
      conjunctionJdUt + dtT(conjunctionJdUt) + 2451545.0;

  bool contains(double jdUt) =>
      jdUt >= startJdUt - 1 / 1440 && jdUt <= endJdUt + 1 / 1440;

  AstroDateTime localMaximum(double timezone) =>
      AstroDateTime.fromJ2000(maximumJdUt + timezone / 24);

  AstroDateTime localTime(double jdUt, double timezone) =>
      AstroDateTime.fromJ2000(jdUt + timezone / 24);
  AstroDateTime dynamicalTime(double jdUt) =>
      AstroDateTime.fromJ2000(jdUt + dtT(jdUt));
  double jde(double jdUt) => jdUt + dtT(jdUt) + 2451545.0;

  double get penumbralDurationSeconds => _contactSpanSeconds(
    EclipseContactKind.penumbralStart,
    EclipseContactKind.penumbralEnd,
  );
  double get partialDurationSeconds => _contactSpanSeconds(
    EclipseContactKind.partialityStart,
    EclipseContactKind.partialityEnd,
  );
  double get totalityDurationSeconds => _contactSpanSeconds(
    EclipseContactKind.totalityStart,
    EclipseContactKind.totalityEnd,
  );
  double get shadowAxisDistanceKm => gamma.abs() * _earthEquatorialRadiusKm;
  double get penumbraRadiusKm =>
      penumbraRadiusEarths * _earthEquatorialRadiusKm;
  double get umbraRadiusKm => umbraRadiusEarths * _earthEquatorialRadiusKm;

  double _contactSpanSeconds(
    EclipseContactKind startKind,
    EclipseContactKind endKind,
  ) {
    EclipseContact? start;
    EclipseContact? end;
    for (final contact in contacts) {
      if (contact.kind == startKind) start = contact;
      if (contact.kind == endKind) end = contact;
    }
    if (start == null || end == null) return 0;
    return math.max(0, (end.jdUt - start.jdUt) * 86400);
  }

  @override
  bool operator ==(Object other) =>
      other is EclipseEvent &&
      other.kind == kind &&
      (other.maximumJdUt - maximumJdUt).abs() < 1e-8;

  @override
  int get hashCode => Object.hash(kind, (maximumJdUt * 100000).round());
}

class SolarVisibility {
  const SolarVisibility({
    required this.magnitude,
    required this.obscuration,
    required this.altitude,
    required this.azimuth,
    required this.separation,
    required this.sunAngularRadius,
    required this.moonAngularRadius,
  });

  final double magnitude;
  final double obscuration;
  final double altitude;
  final double azimuth;
  final double separation;
  final double sunAngularRadius;
  final double moonAngularRadius;
}

class LunarVisibility {
  const LunarVisibility({
    required this.altitude,
    required this.azimuth,
    required this.distanceKm,
  });

  final double altitude;
  final double azimuth;
  final double distanceKm;

  bool get isVisible => altitude >= -0.015;
}

class EclipseMapState {
  const EclipseMapState._({
    required this.event,
    required this.jdUt,
    required this._sun,
    required this._moon,
    required this.gast,
    required this.subLunarLatitude,
    required this.subLunarLongitude,
    required this.shadowLatitude,
    required this.shadowLongitude,
    required this.subsolarLatitude,
    required this.subsolarLongitude,
    required this.instantMagnitude,
    this.instantPenumbralMagnitude = 0,
    this.instantUmbralMagnitude = 0,
    this.lunarShadowSeparationKm = 0,
    this.lunarPenumbraRadiusKm = 0,
    this.lunarUmbraRadiusKm = 0,
  });

  final EclipseEvent event;
  final double jdUt;
  final _BodyVectors _sun;
  final _BodyVectors _moon;
  final double gast;
  final double subLunarLatitude;
  final double subLunarLongitude;
  final double shadowLatitude;
  final double shadowLongitude;
  final double subsolarLatitude;
  final double subsolarLongitude;
  final double instantMagnitude;
  final double instantPenumbralMagnitude;
  final double instantUmbralMagnitude;
  final double lunarShadowSeparationKm;
  final double lunarPenumbraRadiusKm;
  final double lunarUmbraRadiusKm;

  double get _sinSubsolarLat => math.sin(subsolarLatitude * math.pi / 180);
  double get _cosSubsolarLat => math.cos(subsolarLatitude * math.pi / 180);
  double get _subsolarLonRad => subsolarLongitude * math.pi / 180;
  double get _sinShadowLat => math.sin(shadowLatitude * math.pi / 180);
  double get _cosShadowLat => math.cos(shadowLatitude * math.pi / 180);
  double get _shadowLonRad => shadowLongitude * math.pi / 180;
  double get _sinSubLunarLat => math.sin(subLunarLatitude * math.pi / 180);
  double get _cosSubLunarLat => math.cos(subLunarLatitude * math.pi / 180);
  double get _subLunarLonRad => subLunarLongitude * math.pi / 180;

  /// Fast spatial check to reject points outside the penumbra envelope or on the night side.
  bool mayHaveSolarObscuration(double latitude, double longitude) {
    final latRad = latitude * (math.pi / 180);
    final lonRad = longitude * (math.pi / 180);
    final sinLat = math.sin(latRad);
    final cosLat = math.cos(latRad);

    final cosSunDist =
        sinLat * _sinSubsolarLat +
        cosLat * _cosSubsolarLat * math.cos(lonRad - _subsolarLonRad);
    if (cosSunDist < -0.02) return false;

    final cosShadowDist =
        sinLat * _sinShadowLat +
        cosLat * _cosShadowLat * math.cos(lonRad - _shadowLonRad);
    return cosShadowDist >=
        0.72; // Distance within ~44 degrees of shadow center
  }

  /// Optimized solar obscuration calculation with O(1) fast rejection.
  double solarObscuration(double latitude, double longitude) {
    if (!mayHaveSolarObscuration(latitude, longitude)) return 0.0;
    return solarVisibility(latitude, longitude).obscuration;
  }

  /// Optimized solar magnitude calculation with O(1) fast rejection.
  double solarMagnitude(double latitude, double longitude) {
    if (!mayHaveSolarObscuration(latitude, longitude)) return 0.0;
    return solarVisibility(latitude, longitude).magnitude;
  }

  SolarVisibility solarVisibility(double latitude, double longitude) {
    final latRad = latitude * (math.pi / 180);
    final lonRad = longitude * (math.pi / 180);
    final sinLat = math.sin(latRad);
    final cosLat = math.cos(latRad);

    final cosSunDist =
        sinLat * _sinSubsolarLat +
        cosLat * _cosSubsolarLat * math.cos(lonRad - _subsolarLonRad);
    final cosShadowDist =
        sinLat * _sinShadowLat +
        cosLat * _cosShadowLat * math.cos(lonRad - _shadowLonRad);

    if (cosSunDist < -0.02 || cosShadowDist < 0.72) {
      // Calculate topocentric sun direction only if needed for exact altitude/azimuth,
      // but if solar magnitude/obscuration is 0, return early if outside candidate range.
      final observer = _observerVector(latitude, longitude, gast);
      final topocentricSun = _sun.vector - observer.position;
      final topocentricMoon = _moon.vector - observer.position;
      final sunDistance = topocentricSun.length;
      final moonDistance = topocentricMoon.length;
      final sunDirection = topocentricSun / sunDistance;
      final moonDirection = topocentricMoon / moonDistance;
      final separation = math.acos(
        sunDirection.dot(moonDirection).clamp(-1.0, 1.0),
      );
      final sunRadius = math.asin(_sunRadiusKm / sunDistance);
      final moonRadius = math.asin(_moonRadiusKm / moonDistance);
      final altitude = math.asin(
        sunDirection.dot(observer.normal).clamp(-1.0, 1.0),
      );
      final east = _Vector3(
        -math.sin(observer.theta),
        math.cos(observer.theta),
        0,
      );
      final north = _Vector3(
        -math.sin(observer.latitude) * math.cos(observer.theta),
        -math.sin(observer.latitude) * math.sin(observer.theta),
        math.cos(observer.latitude),
      );
      var azimuth = math.atan2(sunDirection.dot(east), sunDirection.dot(north));
      if (azimuth < 0) azimuth += math.pi * 2;
      return SolarVisibility(
        magnitude: 0,
        obscuration: 0,
        altitude: altitude,
        azimuth: azimuth,
        separation: separation,
        sunAngularRadius: sunRadius,
        moonAngularRadius: moonRadius,
      );
    }

    final observer = _observerVector(latitude, longitude, gast);
    final topocentricSun = _sun.vector - observer.position;
    final topocentricMoon = _moon.vector - observer.position;
    final sunDistance = topocentricSun.length;
    final moonDistance = topocentricMoon.length;
    final sunDirection = topocentricSun / sunDistance;
    final moonDirection = topocentricMoon / moonDistance;
    final separation = math.acos(
      sunDirection.dot(moonDirection).clamp(-1.0, 1.0),
    );
    final sunRadius = math.asin(_sunRadiusKm / sunDistance);
    final moonRadius = math.asin(_moonRadiusKm / moonDistance);
    final altitude = math.asin(
      sunDirection.dot(observer.normal).clamp(-1.0, 1.0),
    );
    final east = _Vector3(
      -math.sin(observer.theta),
      math.cos(observer.theta),
      0,
    );
    final north = _Vector3(
      -math.sin(observer.latitude) * math.cos(observer.theta),
      -math.sin(observer.latitude) * math.sin(observer.theta),
      math.cos(observer.latitude),
    );
    var azimuth = math.atan2(sunDirection.dot(east), sunDirection.dot(north));
    if (azimuth < 0) azimuth += math.pi * 2;
    final magnitude = (sunRadius + moonRadius - separation) / (2 * sunRadius);
    return SolarVisibility(
      magnitude: altitude < -0.015 || magnitude <= 0 ? 0 : magnitude,
      obscuration: altitude < -0.015
          ? 0
          : _circleOverlapFraction(sunRadius, moonRadius, separation),
      altitude: altitude,
      azimuth: azimuth,
      separation: separation,
      sunAngularRadius: sunRadius,
      moonAngularRadius: moonRadius,
    );
  }

  double lunarAltitude(double latitude, double longitude) {
    return lunarVisibility(latitude, longitude).altitude;
  }

  LunarVisibility lunarVisibility(double latitude, double longitude) {
    final latRad = latitude * (math.pi / 180);
    final lonRad = longitude * (math.pi / 180);
    final cosMoonDist =
        math.sin(latRad) * _sinSubLunarLat +
        math.cos(latRad) * _cosSubLunarLat * math.cos(lonRad - _subLunarLonRad);
    final observer = _observerVector(latitude, longitude, gast);
    final topocentricMoon = _moon.vector - observer.position;
    final distance = topocentricMoon.length;
    final direction = topocentricMoon / distance;
    final altitude = cosMoonDist < -0.05
        ? -0.1
        : math.asin(direction.dot(observer.normal).clamp(-1.0, 1.0));
    final east = _Vector3(
      -math.sin(observer.theta),
      math.cos(observer.theta),
      0,
    );
    final north = _Vector3(
      -math.sin(observer.latitude) * math.cos(observer.theta),
      -math.sin(observer.latitude) * math.sin(observer.theta),
      math.cos(observer.latitude),
    );
    var azimuth = math.atan2(direction.dot(east), direction.dot(north));
    if (azimuth < 0) azimuth += math.pi * 2;
    return LunarVisibility(
      altitude: altitude,
      azimuth: azimuth,
      distanceKm: distance,
    );
  }
}

class EclipseEngine {
  const EclipseEngine();

  List<EclipseEvent> searchEclipses(
    AstroDateTime start,
    int lunations, {
    double timezone = 0,
    EclipseKind? kind,
  }) {
    final count = lunations.clamp(1, 1200);
    final jdUt = start.toJ2000() - timezone / 24;
    final endJdUt = jdUt + count * 29.530588853;
    final startK = ((jdUt + 8) / 29.530588853).floor() - 1;
    final result = <EclipseEvent>[];
    for (var offset = 0; offset < count + 2; offset++) {
      final k = startK + offset;
      final candidates = <EclipseEvent?>[
        if (kind != EclipseKind.lunar) _solarEvent(k),
        if (kind != EclipseKind.solar) _lunarEvent(k),
      ];
      for (final event in candidates.whereType<EclipseEvent>()) {
        if (event.maximumJdUt >= jdUt && event.maximumJdUt < endJdUt) {
          result.add(event);
        }
      }
    }
    result.sort((a, b) => a.maximumJdUt.compareTo(b.maximumJdUt));
    return result;
  }

  Future<List<EclipseEvent>> searchEclipsesParallel(
    AstroDateTime start,
    int lunations, {
    double timezone = 0,
    EclipseKind? kind,
  }) async {
    final count = lunations.clamp(1, 1200);
    if (count <= 36) {
      return searchEclipses(start, count, timezone: timezone, kind: kind);
    }
    final jdUt = start.toJ2000() - timezone / 24;
    final endJdUt = jdUt + count * 29.530588853;
    final startK = ((jdUt + 8) / 29.530588853).floor() - 1;
    const chunkSize = 60;
    final futures = <Future<List<EclipseEvent>>>[];
    for (var offset = 0; offset < count + 2; offset += chunkSize) {
      final chunkCount = math.min(chunkSize, count + 2 - offset);
      final chunkStartK = startK + offset;
      futures.add(
        Isolate.run(() {
          const engine = EclipseEngine();
          final chunkResult = <EclipseEvent>[];
          for (var i = 0; i < chunkCount; i++) {
            final k = chunkStartK + i;
            final candidates = <EclipseEvent?>[
              if (kind != EclipseKind.lunar) engine._solarEvent(k),
              if (kind != EclipseKind.solar) engine._lunarEvent(k),
            ];
            for (final event in candidates.whereType<EclipseEvent>()) {
              if (event.maximumJdUt >= jdUt && event.maximumJdUt < endJdUt) {
                chunkResult.add(event);
              }
            }
          }
          return chunkResult;
        }),
      );
    }
    final results =
        (await Future.wait(futures)).expand((items) => items).toList()
          ..sort((a, b) => a.maximumJdUt.compareTo(b.maximumJdUt));
    return results;
  }

  List<EclipseEvent> searchSolarEclipses(
    AstroDateTime start,
    int lunations, {
    double timezone = 0,
  }) {
    final count = lunations.clamp(1, 1200);
    final jdUt = start.toJ2000() - timezone / 24;
    final endJdUt = jdUt + count * 29.530588853;
    final startK = ((jdUt + 8) / 29.530588853).floor() - 1;
    final result = <EclipseEvent>[];
    for (var offset = 0; offset < count + 2; offset++) {
      final event = _solarEvent(startK + offset);
      if (event != null &&
          event.maximumJdUt >= jdUt &&
          event.maximumJdUt < endJdUt) {
        result.add(event);
      }
    }
    return result;
  }

  Future<List<EclipseEvent>> searchSolarEclipsesParallel(
    AstroDateTime start,
    int lunations, {
    double timezone = 0,
  }) async {
    final count = lunations.clamp(1, 1200);
    if (count <= 36) {
      return searchSolarEclipses(start, count, timezone: timezone);
    }
    final jdUt = start.toJ2000() - timezone / 24;
    final endJdUt = jdUt + count * 29.530588853;
    final startK = ((jdUt + 8) / 29.530588853).floor() - 1;

    const chunkSize = 60;
    final futures = <Future<List<EclipseEvent>>>[];
    for (var offset = 0; offset < count + 2; offset += chunkSize) {
      final chunkCount = math.min(chunkSize, count + 2 - offset);
      final chunkStartK = startK + offset;
      futures.add(
        Isolate.run(() {
          const engine = EclipseEngine();
          final chunkResult = <EclipseEvent>[];
          for (var i = 0; i < chunkCount; i++) {
            final event = engine._solarEvent(chunkStartK + i);
            if (event != null &&
                event.maximumJdUt >= jdUt &&
                event.maximumJdUt < endJdUt) {
              chunkResult.add(event);
            }
          }
          return chunkResult;
        }),
      );
    }
    final results = await Future.wait(futures);
    return results.expand((element) => element).toList();
  }

  EclipseEvent? activeEclipse(AstroDateTime local, double timezone) {
    final jdUt = local.toJ2000() - timezone / 24;
    final k = ((jdUt + 8) / 29.530588853).floor();
    final candidates = <EclipseEvent>[];
    for (var offset = -1; offset <= 1; offset++) {
      final solar = _solarEvent(k + offset);
      final lunar = _lunarEvent(k + offset);
      if (solar != null) candidates.add(solar);
      if (lunar != null) candidates.add(lunar);
    }
    return candidates.where((event) => event.contains(jdUt)).firstOrNull;
  }

  EclipseEvent? nextEclipse(
    AstroDateTime local,
    double timezone, {
    EclipseKind? kind,
    bool includeActive = true,
  }) {
    final jdUt = local.toJ2000() - timezone / 24;
    final startK = ((jdUt + 8) / 29.530588853).floor() - 1;
    EclipseEvent? best;
    for (var offset = 0; offset < 30; offset++) {
      final k = startK + offset;
      final candidates = <EclipseEvent?>[
        if (kind != EclipseKind.lunar) _solarEvent(k),
        if (kind != EclipseKind.solar) _lunarEvent(k),
      ];
      for (final event in candidates.whereType<EclipseEvent>()) {
        final allowed = includeActive
            ? event.endJdUt >= jdUt
            : event.maximumJdUt > jdUt + 1 / 1440;
        if (allowed && (best == null || event.maximumJdUt < best.maximumJdUt)) {
          best = event;
        }
      }
      if (best != null && best.maximumJdUt < jdUt + 45) break;
    }
    return best;
  }

  EclipseEvent? previousEclipse(
    AstroDateTime local,
    double timezone, {
    EclipseKind? kind,
  }) {
    final jdUt = local.toJ2000() - timezone / 24;
    final startK = ((jdUt + 8) / 29.530588853).floor() + 1;
    EclipseEvent? best;
    for (var offset = 0; offset < 30; offset++) {
      final k = startK - offset;
      final candidates = <EclipseEvent?>[
        if (kind != EclipseKind.lunar) _solarEvent(k),
        if (kind != EclipseKind.solar) _lunarEvent(k),
      ];
      for (final event in candidates.whereType<EclipseEvent>()) {
        if (event.maximumJdUt < jdUt - 1 / 1440 &&
            (best == null || event.maximumJdUt > best.maximumJdUt)) {
          best = event;
        }
      }
      if (best != null && best.maximumJdUt > jdUt - 45) break;
    }
    return best;
  }

  EclipseMapState? mapState(
    AstroDateTime local,
    double timezone,
    EclipseEvent? event,
  ) {
    if (event == null) return null;
    final jdUt = local.toJ2000() - timezone / 24;
    if (!event.contains(jdUt)) return null;
    final bodies = _bodyVectors(jdUt);
    final gast = _gast(jdUt);
    final moonGeo = _toGeographic(bodies.moon.vector, gast);
    final sunGeo = _toGeographic(bodies.sun.vector, gast);
    var shadowGeo = moonGeo;
    var magnitude = event.magnitude;
    var penumbralMagnitude = 0.0;
    var umbralMagnitude = 0.0;
    var lunarSeparation = 0.0;
    var lunarPenumbraRadius = 0.0;
    var lunarUmbraRadius = 0.0;
    if (event.kind == EclipseKind.solar) {
      final axis = _solarAxis(bodies);
      final point = _shadowSurfacePoint(bodies.moon.vector, axis);
      shadowGeo = _toGeographic(point, gast);
      final temporary = EclipseMapState._(
        event: event,
        jdUt: jdUt,
        sun: bodies.sun,
        moon: bodies.moon,
        gast: gast,
        subLunarLatitude: moonGeo.$1,
        subLunarLongitude: moonGeo.$2,
        shadowLatitude: shadowGeo.$1,
        shadowLongitude: shadowGeo.$2,
        subsolarLatitude: sunGeo.$1,
        subsolarLongitude: sunGeo.$2,
        instantMagnitude: 0,
      );
      magnitude = temporary
          .solarVisibility(shadowGeo.$1, shadowGeo.$2)
          .magnitude;
    } else {
      final magnitudeInfo = _lunarMagnitude(bodies);
      final shadow = _lunarShadow(bodies);
      magnitude = magnitudeInfo.magnitude;
      penumbralMagnitude = magnitudeInfo.penumbral;
      umbralMagnitude = magnitudeInfo.umbral;
      lunarSeparation = shadow.separation;
      lunarPenumbraRadius = shadow.penumbraRadius;
      lunarUmbraRadius = shadow.umbraRadius;
    }
    return EclipseMapState._(
      event: event,
      jdUt: jdUt,
      sun: bodies.sun,
      moon: bodies.moon,
      gast: gast,
      subLunarLatitude: moonGeo.$1,
      subLunarLongitude: moonGeo.$2,
      shadowLatitude: shadowGeo.$1,
      shadowLongitude: shadowGeo.$2,
      subsolarLatitude: sunGeo.$1,
      subsolarLongitude: sunGeo.$2,
      instantMagnitude: magnitude.clamp(0, 2),
      instantPenumbralMagnitude: penumbralMagnitude,
      instantUmbralMagnitude: umbralMagnitude,
      lunarShadowSeparationKm: lunarSeparation,
      lunarPenumbraRadiusKm: lunarPenumbraRadius,
      lunarUmbraRadiusKm: lunarUmbraRadius,
    );
  }

  /// Returns the physical eclipse state at an arbitrary UT instant inside
  /// [event]. This is the time-domain interface used by scientific
  /// visualizations and avoids a local-time round trip.
  EclipseMapState? mapStateAtJdUt(EclipseEvent event, double jdUt) {
    if (!event.contains(jdUt)) return null;
    return mapState(AstroDateTime.fromJ2000(jdUt), 0, event);
  }

  EclipseEvent? _solarEvent(int lunation) {
    final conjunction = _phaseUt(lunation.toDouble());
    final phaseBodies = _bodyVectors(conjunction);
    if (phaseBodies.moon.eclipticLatitude.abs() > 0.035) return null;
    final maximum = _minimize(
      conjunction - 0.22,
      conjunction + 0.22,
      (jd) => math.pow(_solarAxis(_bodyVectors(jd)).distance, 2).toDouble(),
    );
    final bodies = _bodyVectors(maximum);
    final axis = _solarAxis(bodies);
    final earthRadius = _effectiveEarthRadius(axis.closest.normalized);
    if (axis.distance > earthRadius + axis.penumbraRadius) return null;

    final central = axis.distance < earthRadius;

    double partialBoundary(double jd) {
      final value = _solarAxis(_bodyVectors(jd));
      return value.distance -
          (_effectiveEarthRadius(value.closest.normalized) +
              value.penumbraRadius);
    }

    final start = _findContact(maximum, -1, partialBoundary, 0.45);
    final end = _findContact(maximum, 1, partialBoundary, 0.45);
    if (start == null || end == null) return null;
    double? centralStart;
    double? centralEnd;
    if (central) {
      double centralBoundary(double jd) {
        final value = _solarAxis(_bodyVectors(jd));
        return value.distance - _effectiveEarthRadius(value.closest.normalized);
      }

      centralStart = _findContact(maximum, -1, centralBoundary, 0.3);
      centralEnd = _findContact(maximum, 1, centralBoundary, 0.3);
    }

    EclipseType type;
    late String typeCode;
    if (!central) {
      final umbraTouches =
          axis.distance <= earthRadius + axis.umbraRadius.abs();
      if (!umbraTouches) {
        type = EclipseType.partial;
        typeCode = 'P';
      } else if (axis.umbraRadius >= 0) {
        type = EclipseType.total;
        typeCode = 'T0';
      } else {
        type = EclipseType.annular;
        typeCode = 'A0';
      }
    } else {
      final startUmbra = centralStart == null
          ? axis.umbraRadius
          : _solarAxis(_bodyVectors(centralStart)).umbraRadius;
      final endUmbra = centralEnd == null
          ? axis.umbraRadius
          : _solarAxis(_bodyVectors(centralEnd)).umbraRadius;
      final hybrid =
          startUmbra.sign != endUmbra.sign ||
          (startUmbra < 0 && endUmbra < 0 && axis.umbraRadius > 0);
      if (hybrid) {
        type = EclipseType.hybrid;
        if (startUmbra > 0 && endUmbra < 0) {
          typeCode = 'H2';
        } else if (startUmbra < 0 && endUmbra > 0) {
          typeCode = 'H3';
        } else {
          typeCode = 'H';
        }
      } else {
        type = axis.umbraRadius >= 0 ? EclipseType.total : EclipseType.annular;
        final fullyInside =
            axis.distance <= earthRadius - axis.umbraRadius.abs();
        typeCode = axis.umbraRadius >= 0
            ? (fullyInside ? 'T' : 'T1')
            : (fullyInside ? 'A' : 'A1');
      }
    }

    final gast = _gast(maximum);
    final maximumPoint = _shadowSurfacePoint(bodies.moon.vector, axis);
    final geo = _toGeographic(maximumPoint, gast);

    EclipseContact locatedContact(
      String code,
      EclipseContactKind kind,
      double jdUt,
    ) {
      final contactBodies = _bodyVectors(jdUt);
      final contactAxis = _solarAxis(contactBodies);
      final point = _shadowSurfacePoint(contactBodies.moon.vector, contactAxis);
      final location = _toGeographic(point, _gast(jdUt));
      return EclipseContact(
        code,
        kind,
        jdUt,
        latitude: location.$1,
        longitude: location.$2,
      );
    }

    double noonDistance(double jdUt) {
      final valueBodies = _bodyVectors(jdUt);
      final valueAxis = _solarAxis(valueBodies);
      final valueGast = _gast(jdUt);
      final shadow = _toGeographic(
        _shadowSurfacePoint(valueBodies.moon.vector, valueAxis),
        valueGast,
      );
      final subsolar = _toGeographic(valueBodies.sun.vector, valueGast);
      final delta = _wrapRadians((shadow.$2 - subsolar.$2) * math.pi / 180);
      return delta * delta;
    }

    final apparentNoon = _minimize(start, end, noonDistance);
    final contacts = <EclipseContact>[
      locatedContact('P1', EclipseContactKind.partialStart, start),
      if (centralStart != null)
        locatedContact('C1', EclipseContactKind.centralStart, centralStart),
      locatedContact('MAX', EclipseContactKind.maximum, maximum),
      locatedContact('NOON', EclipseContactKind.apparentNoon, apparentNoon),
      if (centralEnd != null)
        locatedContact('C2', EclipseContactKind.centralEnd, centralEnd),
      locatedContact('P4', EclipseContactKind.partialEnd, end),
    ]..sort((a, b) => a.jdUt.compareTo(b.jdUt));

    final direction = axis.direction;
    var planeNorth =
        const _Vector3(0, 0, 1) -
        direction * const _Vector3(0, 0, 1).dot(direction);
    if (planeNorth.length < 1e-8) {
      planeNorth =
          const _Vector3(0, 1, 0) -
          direction * const _Vector3(0, 1, 0).dot(direction);
    }
    planeNorth = planeNorth.normalized;
    final planeEast = direction.cross(planeNorth).normalized;
    final beforeAxis = _solarAxis(_bodyVectors(maximum - 0.02));
    final afterAxis = _solarAxis(_bodyVectors(maximum + 0.02));
    final besselX = axis.closest.dot(planeEast) / _earthEquatorialRadiusKm;
    final besselY = axis.closest.dot(planeNorth) / _earthEquatorialRadiusKm;
    final besselDx =
        (afterAxis.closest.dot(planeEast) - beforeAxis.closest.dot(planeEast)) /
        0.04 /
        _earthEquatorialRadiusKm;
    final besselDy =
        (afterAxis.closest.dot(planeNorth) -
            beforeAxis.closest.dot(planeNorth)) /
        0.04 /
        _earthEquatorialRadiusKm;
    final besselPoleY = const _Vector3(0, 0, 1).dot(planeNorth);
    final t = (maximum + dtT(maximum)) / 36525;
    final obliquity = hcjj(t) + nutation2(t)[1];
    final axisRightAscension = math.atan2(direction.y, direction.x);
    final besselEclipticAngle = -math.atan(
      math.tan(obliquity) * math.sin(axisRightAscension),
    );
    final northPoleSunlit = bodies.sun.vector.z >= 0;
    final signedGamma =
        axis.distance / _earthEquatorialRadiusKm * (besselY < 0 ? -1 : 1);

    final temporaryEvent = EclipseEvent(
      kind: EclipseKind.solar,
      type: type,
      maximumJdUt: maximum,
      startJdUt: start,
      endJdUt: end,
      magnitude: 0,
      latitude: geo.$1,
      longitude: geo.$2,
      gamma: signedGamma,
      sunDistanceKm: bodies.sun.distance,
      moonDistanceKm: bodies.moon.distance,
      contacts: contacts,
      typeCode: typeCode,
      conjunctionJdUt: conjunction,
      besselX: besselX,
      besselY: besselY,
      besselDx: besselDx,
      besselDy: besselDy,
      besselPoleY: besselPoleY,
      besselEclipticAngle: besselEclipticAngle,
      northPoleSunlit: northPoleSunlit,
      penumbraRadiusEarths: axis.penumbraRadius / _earthEquatorialRadiusKm,
      umbraRadiusEarths: axis.umbraRadius / _earthEquatorialRadiusKm,
    );
    final map = mapState(AstroDateTime.fromJ2000(maximum), 0, temporaryEvent);
    final visibility = map?.solarVisibility(geo.$1, geo.$2);
    final magnitude = visibility?.magnitude ?? (central ? 1.0 : 0.0);
    var pathWidthKm = 0.0;
    var centralDurationSeconds = 0.0;
    if (visibility != null && visibility.altitude > 0 && typeCode != 'P') {
      final surfaceHalfChord = central
          ? math.sqrt(
              math.max(
                0,
                earthRadius * earthRadius - axis.distance * axis.distance,
              ),
            )
          : 0.0;
      final surfaceUmbraRadius =
          _moonRadiusKm -
          (axis.distanceFromMoon - surfaceHalfChord) *
              (_sunRadiusKm - _moonRadiusKm) /
              axis.sunMoonDistance;
      pathWidthKm =
          2 *
          surfaceUmbraRadius.abs() /
          math.max(0.05, math.sin(visibility.altitude));

      double innerContactBoundary(double jdUt) {
        final state = mapState(
          AstroDateTime.fromJ2000(jdUt),
          0,
          temporaryEvent,
        );
        if (state == null) return 1;
        final local = state.solarVisibility(geo.$1, geo.$2);
        return local.separation -
            (local.moonAngularRadius - local.sunAngularRadius).abs();
      }

      final innerStart = _findContact(maximum, -1, innerContactBoundary, 0.04);
      final innerEnd = _findContact(maximum, 1, innerContactBoundary, 0.04);
      if (innerStart != null && innerEnd != null) {
        centralDurationSeconds = (innerEnd - innerStart) * 86400;
      }
    }
    return EclipseEvent(
      kind: EclipseKind.solar,
      type: type,
      maximumJdUt: maximum,
      startJdUt: start,
      endJdUt: end,
      magnitude: magnitude,
      latitude: geo.$1,
      longitude: geo.$2,
      gamma: signedGamma,
      sunDistanceKm: bodies.sun.distance,
      moonDistanceKm: bodies.moon.distance,
      contacts: contacts,
      typeCode: typeCode,
      conjunctionJdUt: conjunction,
      pathWidthKm: pathWidthKm,
      centralDurationSeconds: centralDurationSeconds,
      sunAzimuthDegrees: (visibility?.azimuth ?? 0) * 180 / math.pi,
      sunAltitudeDegrees: (visibility?.altitude ?? 0) * 180 / math.pi,
      besselX: besselX,
      besselY: besselY,
      besselDx: besselDx,
      besselDy: besselDy,
      besselPoleY: besselPoleY,
      besselEclipticAngle: besselEclipticAngle,
      northPoleSunlit: northPoleSunlit,
      penumbraRadiusEarths: axis.penumbraRadius / _earthEquatorialRadiusKm,
      umbraRadiusEarths: axis.umbraRadius / _earthEquatorialRadiusKm,
    );
  }

  EclipseEvent? _lunarEvent(int lunation) {
    final phase = _phaseUt(lunation + 0.5);
    final phaseBodies = _bodyVectors(phase);
    if (phaseBodies.moon.eclipticLatitude.abs() > 0.035) return null;
    final maximum = _minimize(phase - 0.22, phase + 0.22, (jd) {
      final value = _lunarShadow(_bodyVectors(jd));
      return value.separation * value.separation;
    });
    final bodies = _bodyVectors(maximum);
    final shadow = _lunarShadow(bodies);
    if (shadow.separation > shadow.penumbraRadius + _moonRadiusKm) return null;

    final type = shadow.separation + _moonRadiusKm <= shadow.umbraRadius
        ? EclipseType.total
        : shadow.separation < shadow.umbraRadius + _moonRadiusKm
        ? EclipseType.partial
        : EclipseType.penumbral;
    final magnitudeInfo = _lunarMagnitude(bodies);

    double penumbralBoundary(double jd) {
      final value = _lunarShadow(_bodyVectors(jd));
      return value.separation - (value.penumbraRadius + _moonRadiusKm);
    }

    final start = _findContact(maximum, -1, penumbralBoundary, 0.45);
    final end = _findContact(maximum, 1, penumbralBoundary, 0.45);
    if (start == null || end == null) return null;
    final contacts = <EclipseContact>[
      EclipseContact('P1', EclipseContactKind.penumbralStart, start),
    ];
    if (type != EclipseType.penumbral) {
      double umbralBoundary(double jd) {
        final value = _lunarShadow(_bodyVectors(jd));
        return value.separation - (value.umbraRadius + _moonRadiusKm);
      }

      final u1 = _findContact(maximum, -1, umbralBoundary, 0.35);
      final u4 = _findContact(maximum, 1, umbralBoundary, 0.35);
      if (u1 != null) {
        contacts.add(
          EclipseContact('U1', EclipseContactKind.partialityStart, u1),
        );
      }
      if (type == EclipseType.total) {
        double totalBoundary(double jd) {
          final value = _lunarShadow(_bodyVectors(jd));
          return value.separation - (value.umbraRadius - _moonRadiusKm);
        }

        final u2 = _findContact(maximum, -1, totalBoundary, 0.2);
        final u3 = _findContact(maximum, 1, totalBoundary, 0.2);
        if (u2 != null) {
          contacts.add(
            EclipseContact('U2', EclipseContactKind.totalityStart, u2),
          );
        }
        contacts.add(
          EclipseContact('MAX', EclipseContactKind.maximum, maximum),
        );
        if (u3 != null) {
          contacts.add(
            EclipseContact('U3', EclipseContactKind.totalityEnd, u3),
          );
        }
      } else {
        contacts.add(
          EclipseContact('MAX', EclipseContactKind.maximum, maximum),
        );
      }
      if (u4 != null) {
        contacts.add(
          EclipseContact('U4', EclipseContactKind.partialityEnd, u4),
        );
      }
    } else {
      contacts.add(EclipseContact('MAX', EclipseContactKind.maximum, maximum));
    }
    contacts.add(EclipseContact('P4', EclipseContactKind.penumbralEnd, end));

    final gast = _gast(maximum);
    final geo = _toGeographic(bodies.moon.vector, gast);
    return EclipseEvent(
      kind: EclipseKind.lunar,
      type: type,
      maximumJdUt: maximum,
      startJdUt: start,
      endJdUt: end,
      magnitude: magnitudeInfo.magnitude,
      latitude: geo.$1,
      longitude: geo.$2,
      gamma: shadow.separation / _earthEquatorialRadiusKm,
      sunDistanceKm: bodies.sun.distance,
      moonDistanceKm: bodies.moon.distance,
      contacts: contacts,
      typeCode: switch (type) {
        EclipseType.total => 'T',
        EclipseType.partial => 'P',
        EclipseType.penumbral => 'N',
        _ => '',
      },
      penumbraRadiusEarths: shadow.penumbraRadius / _earthEquatorialRadiusKm,
      umbraRadiusEarths: shadow.umbraRadius / _earthEquatorialRadiusKm,
      lunarPenumbralMagnitude: magnitudeInfo.penumbral,
      lunarUmbralMagnitude: magnitudeInfo.umbral,
    );
  }
}

double _phaseUt(double lunation) {
  final tt = msALonT(lunation * math.pi * 2) * 36525;
  return tt - dtT(tt);
}

_CelestialBodies _bodyVectors(double jdUt) {
  final deltaT = dtT(jdUt);
  final t = (jdUt + deltaT) / 36525;
  final nutation = nutation2(t);
  final obliquity = hcjj(t) + nutation[1];
  final earth = eCoord(t, -1, -1, -1);
  final moon = mCoord(t, -1, -1, -1);
  final sunEquatorial = llrConv([
    earth[0] + math.pi + gxcSunLon(t) + nutation[0],
    -earth[1],
    earth[2] * _astronomicalUnitKm,
  ], obliquity);
  final moonEquatorial = llrConv([
    moon[0] + gxcMoonLon(t) + nutation[0],
    moon[1],
    moon[2],
  ], obliquity);
  return _CelestialBodies(
    sun: _BodyVectors(
      vector: _Vector3.fromSpherical(sunEquatorial),
      eclipticLatitude: -earth[1],
    ),
    moon: _BodyVectors(
      vector: _Vector3.fromSpherical(moonEquatorial),
      eclipticLatitude: moon[1],
    ),
  );
}

double _gast(double jdUt) {
  final deltaT = dtT(jdUt);
  final t = (jdUt + deltaT) / 36525;
  final nutation = nutation2(t);
  return pGst(jdUt, deltaT) + nutation[0] * math.cos(hcjj(t) + nutation[1]);
}

_SolarAxis _solarAxis(_CelestialBodies bodies) {
  final direction = (bodies.moon.vector - bodies.sun.vector).normalized;
  final distanceFromMoon = -bodies.moon.vector.dot(direction);
  final closest = bodies.moon.vector + direction * distanceFromMoon;
  final sunMoonDistance = (bodies.sun.vector - bodies.moon.vector).length;
  return _SolarAxis(
    direction: direction,
    closest: closest,
    distance: closest.length,
    distanceFromMoon: distanceFromMoon,
    sunMoonDistance: sunMoonDistance,
    penumbraRadius:
        _moonRadiusKm +
        distanceFromMoon * (_sunRadiusKm + _moonRadiusKm) / sunMoonDistance,
    umbraRadius:
        _moonRadiusKm -
        distanceFromMoon * (_sunRadiusKm - _moonRadiusKm) / sunMoonDistance,
  );
}

_LunarShadow _lunarShadow(_CelestialBodies bodies) {
  final axis = -bodies.sun.vector.normalized;
  final axialDistance = math.max(0.0, bodies.moon.vector.dot(axis));
  final closest = axis * axialDistance;
  final separation = (bodies.moon.vector - closest).length;
  final sunDistance = bodies.sun.distance;
  return _LunarShadow(
    separation: separation,
    umbraRadius:
        _earthEquatorialRadiusKm * _atmosphericShadowScale -
        axialDistance * (_sunRadiusKm - _earthEquatorialRadiusKm) / sunDistance,
    penumbraRadius:
        _earthEquatorialRadiusKm * _atmosphericShadowScale +
        axialDistance * (_sunRadiusKm + _earthEquatorialRadiusKm) / sunDistance,
  );
}

({double magnitude, double umbral, double penumbral}) _lunarMagnitude(
  _CelestialBodies bodies,
) {
  final shadow = _lunarShadow(bodies);
  final umbral =
      (shadow.umbraRadius + _moonRadiusKm - shadow.separation) /
      (2 * _moonRadiusKm);
  final penumbral =
      (shadow.penumbraRadius + _moonRadiusKm - shadow.separation) /
      (2 * _moonRadiusKm);
  return (
    magnitude: umbral > 0 ? umbral : penumbral,
    umbral: umbral,
    penumbral: penumbral,
  );
}

_Vector3 _shadowSurfacePoint(_Vector3 moon, _SolarAxis axis) {
  final b = moon.dot(axis.direction);
  final c =
      moon.dot(moon) - _earthEquatorialRadiusKm * _earthEquatorialRadiusKm;
  final discriminant = b * b - c;
  if (discriminant >= 0) {
    final root1 = -b - math.sqrt(discriminant);
    final root2 = -b + math.sqrt(discriminant);
    final positive = [root1, root2].where((root) => root >= 0).toList()..sort();
    if (positive.isNotEmpty) return moon + axis.direction * positive.first;
  }
  if (axis.closest.length > 1) {
    return axis.closest.normalized * _earthEquatorialRadiusKm;
  }
  return -axis.direction * _earthEquatorialRadiusKm;
}

double _effectiveEarthRadius(_Vector3 direction) {
  final z = direction.z;
  final equatorial = math.sqrt(math.max(0, 1 - z * z));
  return 1 /
      math.sqrt(
        equatorial *
                equatorial /
                (_earthEquatorialRadiusKm * _earthEquatorialRadiusKm) +
            z * z / math.pow(_earthEquatorialRadiusKm * _earthPolarRatio, 2),
      );
}

_ObserverVector _observerVector(
  double latitudeDegrees,
  double longitudeDegrees,
  double gast,
) {
  final latitude = latitudeDegrees * math.pi / 180;
  final theta = longitudeDegrees * math.pi / 180 + gast;
  final sinLat = math.sin(latitude);
  final cosLat = math.cos(latitude);
  final n =
      _earthEquatorialRadiusKm /
      math.sqrt(1 - _earthEccentricitySquared * sinLat * sinLat);
  return _ObserverVector(
    position: _Vector3(
      n * cosLat * math.cos(theta),
      n * cosLat * math.sin(theta),
      n * (1 - _earthEccentricitySquared) * sinLat,
    ),
    normal: _Vector3(
      cosLat * math.cos(theta),
      cosLat * math.sin(theta),
      sinLat,
    ),
    latitude: latitude,
    theta: theta,
  );
}

(double, double) _toGeographic(_Vector3 inertial, double gast) {
  final longitude = _wrapRadians(math.atan2(inertial.y, inertial.x) - gast);
  final rho = math.sqrt(inertial.x * inertial.x + inertial.y * inertial.y);
  final geocentric = math.atan2(inertial.z, rho);
  final latitude = math.atan(
    math.tan(geocentric) / (_earthPolarRatio * _earthPolarRatio),
  );
  return (latitude * 180 / math.pi, longitude * 180 / math.pi);
}

double _circleOverlapFraction(double r1, double r2, double distance) {
  if (distance >= r1 + r2) return 0;
  if (distance <= (r1 - r2).abs()) {
    final covered = math.pi * math.min(r1, r2) * math.min(r1, r2);
    return (covered / (math.pi * r1 * r1)).clamp(0, 1);
  }
  final alpha = math.acos(
    ((distance * distance + r1 * r1 - r2 * r2) / (2 * distance * r1)).clamp(
      -1.0,
      1.0,
    ),
  );
  final beta = math.acos(
    ((distance * distance + r2 * r2 - r1 * r1) / (2 * distance * r2)).clamp(
      -1.0,
      1.0,
    ),
  );
  final area =
      r1 * r1 * alpha +
      r2 * r2 * beta -
      0.5 *
          math.sqrt(
            math.max(
              0,
              (-distance + r1 + r2) *
                  (distance + r1 - r2) *
                  (distance - r1 + r2) *
                  (distance + r1 + r2),
            ),
          );
  return (area / (math.pi * r1 * r1)).clamp(0, 1);
}

double _minimize(double left, double right, double Function(double) value) {
  const goldenRatio = 0.38196601125010515; // 1 - 0.6180339887498949
  var a = left;
  var b = right;
  var x = a + goldenRatio * (b - a);
  var w = x;
  var v = x;
  var fx = value(x);
  var fw = fx;
  var fv = fx;
  var d = 0.0;
  var e = 0.0;

  for (var iter = 0; iter < 40; iter++) {
    final xm = 0.5 * (a + b);
    final tol1 = 1e-9 * x.abs() + 1e-10;
    final tol2 = 2.0 * tol1;

    if ((x - xm).abs() <= (tol2 - 0.5 * (b - a))) {
      return x;
    }

    if (e.abs() > tol1) {
      var r = (x - w) * (fx - fv);
      var q = (x - v) * (fx - fw);
      var p = (x - v) * q - (x - w) * r;
      q = 2.0 * (q - r);
      if (q > 0.0) p = -p;
      q = q.abs();
      final td = e;
      e = d;
      if (p.abs() < (0.5 * q * td).abs() &&
          p > q * (a - x) &&
          p < q * (b - x)) {
        d = p / q;
        final u = x + d;
        if ((u - a) < tol2 || (b - u) < tol2) {
          d = (xm - x).sign * tol1;
        }
      } else {
        e = x >= xm ? a - x : b - x;
        d = goldenRatio * e;
      }
    } else {
      e = x >= xm ? a - x : b - x;
      d = goldenRatio * e;
    }

    final u = d.abs() >= tol1 ? x + d : x + (d >= 0 ? tol1 : -tol1);
    final fu = value(u);

    if (fu <= fx) {
      if (u >= x) {
        a = x;
      } else {
        b = x;
      }
      v = w;
      fv = fw;
      w = x;
      fw = fx;
      x = u;
      fx = fu;
    } else {
      if (u < x) {
        a = u;
      } else {
        b = u;
      }
      if (fu <= fw || w == x) {
        v = w;
        fv = fw;
        w = u;
        fw = fu;
      } else if (fu <= fv || v == x || v == w) {
        v = u;
        fv = fu;
      }
    }
  }
  return x;
}

double? _findContact(
  double maximum,
  int direction,
  double Function(double) value,
  double limit,
) {
  var inner = maximum;
  var innerValue = value(inner);
  if (innerValue > 0) return null;
  const step = 1 / 288.0;
  for (var distance = step; distance <= limit; distance += step) {
    final outer = maximum + direction * distance;
    final outerValue = value(outer);
    if (outerValue >= 0) {
      var a = inner;
      var fa = innerValue;
      var b = outer;
      var fb = outerValue;

      if (fa.abs() < fb.abs()) {
        final tmpVal = a;
        a = b;
        b = tmpVal;
        final tmpF = fa;
        fa = fb;
        fb = tmpF;
      }

      var c = a;
      var fc = fa;
      var d = b - a;
      var e = d;

      for (var iter = 0; iter < 24; iter++) {
        if (fb == 0.0 || (b - a).abs() < 1e-9) {
          return b;
        }

        if ((fa > 0 && fb > 0) || (fa < 0 && fb < 0)) {
          a = c;
          fa = fc;
          d = b - a;
          e = d;
        }

        if (fa.abs() < fb.abs()) {
          c = b;
          fc = fb;
          b = a;
          fb = fa;
          a = c;
          fa = fc;
        }

        final tol1 = 2.0 * 1e-12 * b.abs() + 0.5 * 1e-9;
        final xm = 0.5 * (a - b);

        if (xm.abs() <= tol1 || fb == 0.0) {
          return b;
        }

        if (e.abs() >= tol1 && fa.abs() > fb.abs()) {
          var s = fb / fa;
          var p = 0.0;
          var q = 0.0;
          if (a == c) {
            p = 2.0 * xm * s;
            q = 1.0 - s;
          } else {
            q = fa / fc;
            final r = fb / fc;
            p = s * (2.0 * xm * q * (q - r) - (b - a) * (r - 1.0));
            q = (q - 1.0) * (r - 1.0) * (s - 1.0);
          }
          if (p > 0.0) q = -q;
          p = p.abs();
          final min1 = 3.0 * xm * q - (tol1 * q).abs();
          final min2 = (e * q).abs();
          if (2.0 * p < math.min(min1, min2)) {
            e = d;
            d = p / q;
          } else {
            d = xm;
            e = d;
          }
        } else {
          d = xm;
          e = d;
        }

        c = b;
        fc = fb;
        if (d.abs() > tol1) {
          b += d;
        } else {
          b += (xm >= 0 ? tol1 : -tol1);
        }
        fb = value(b);
      }
      return b;
    }
    inner = outer;
    innerValue = outerValue;
  }
  return null;
}

double _wrapRadians(double value) {
  value %= math.pi * 2;
  if (value > math.pi) value -= math.pi * 2;
  if (value < -math.pi) value += math.pi * 2;
  return value;
}

class _CelestialBodies {
  const _CelestialBodies({required this.sun, required this.moon});

  final _BodyVectors sun;
  final _BodyVectors moon;
}

class _BodyVectors {
  const _BodyVectors({required this.vector, required this.eclipticLatitude});

  final _Vector3 vector;
  final double eclipticLatitude;
  double get distance => vector.length;
}

class _SolarAxis {
  const _SolarAxis({
    required this.direction,
    required this.closest,
    required this.distance,
    required this.distanceFromMoon,
    required this.sunMoonDistance,
    required this.penumbraRadius,
    required this.umbraRadius,
  });

  final _Vector3 direction;
  final _Vector3 closest;
  final double distance;
  final double distanceFromMoon;
  final double sunMoonDistance;
  final double penumbraRadius;
  final double umbraRadius;
}

class _LunarShadow {
  const _LunarShadow({
    required this.separation,
    required this.umbraRadius,
    required this.penumbraRadius,
  });

  final double separation;
  final double umbraRadius;
  final double penumbraRadius;
}

class _ObserverVector {
  const _ObserverVector({
    required this.position,
    required this.normal,
    required this.latitude,
    required this.theta,
  });

  final _Vector3 position;
  final _Vector3 normal;
  final double latitude;
  final double theta;
}

class _Vector3 {
  const _Vector3(this.x, this.y, this.z);

  factory _Vector3.fromSpherical(List<double> coordinates) {
    final cosLatitude = math.cos(coordinates[1]);
    return _Vector3(
      coordinates[2] * cosLatitude * math.cos(coordinates[0]),
      coordinates[2] * cosLatitude * math.sin(coordinates[0]),
      coordinates[2] * math.sin(coordinates[1]),
    );
  }

  final double x;
  final double y;
  final double z;

  double get length => math.sqrt(x * x + y * y + z * z);
  _Vector3 get normalized => this / length;

  double dot(_Vector3 other) => x * other.x + y * other.y + z * other.z;
  _Vector3 cross(_Vector3 other) => _Vector3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  _Vector3 operator -(_Vector3 other) =>
      _Vector3(x - other.x, y - other.y, z - other.z);
  _Vector3 operator -() => _Vector3(-x, -y, -z);
  _Vector3 operator +(_Vector3 other) =>
      _Vector3(x + other.x, y + other.y, z + other.z);
  _Vector3 operator *(double scale) =>
      _Vector3(x * scale, y * scale, z * scale);
  _Vector3 operator /(double scale) =>
      _Vector3(x / scale, y / scale, z / scale);
}
