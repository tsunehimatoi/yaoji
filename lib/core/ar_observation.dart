import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import 'atmospheric_conditions.dart';
import 'calendar_engine.dart';

enum CelestialBody { sun, moon }

int arContentQuarterTurns({
  required bool uiIsPortrait,
  required DeviceOrientation deviceOrientation,
}) {
  final deviceIsPortrait =
      deviceOrientation == DeviceOrientation.portraitUp ||
      deviceOrientation == DeviceOrientation.portraitDown;
  if (uiIsPortrait == deviceIsPortrait) {
    return deviceOrientation == DeviceOrientation.portraitDown ? 2 : 0;
  }
  if (!uiIsPortrait) return 0;
  return switch (deviceOrientation) {
    DeviceOrientation.landscapeLeft => 1,
    DeviceOrientation.landscapeRight => 3,
    DeviceOrientation.portraitDown => 2,
    DeviceOrientation.portraitUp => 0,
  };
}

DeviceOrientation deviceOrientationFromPose(
  DevicePose pose, {
  required DeviceOrientation fallback,
  double minimumPlaneMagnitude = 0.35,
}) {
  final (:deviceUpX, :deviceUpY) = _deviceUpInPlane(pose);
  final planeMagnitude = math.sqrt(
    deviceUpX * deviceUpX + deviceUpY * deviceUpY,
  );
  if (planeMagnitude < minimumPlaneMagnitude) return fallback;
  if (deviceUpX.abs() > deviceUpY.abs()) {
    return deviceUpX > 0
        ? DeviceOrientation.landscapeLeft
        : DeviceOrientation.landscapeRight;
  }
  return deviceUpY > 0
      ? DeviceOrientation.portraitUp
      : DeviceOrientation.portraitDown;
}

double deviceReadingAngleFromPose(
  DevicePose pose, {
  double fallback = 0,
  double minimumPlaneMagnitude = 0.1,
}) {
  final (:deviceUpX, :deviceUpY) = _deviceUpInPlane(pose);
  final planeMagnitude = math.sqrt(
    deviceUpX * deviceUpX + deviceUpY * deviceUpY,
  );
  if (planeMagnitude < minimumPlaneMagnitude) return fallback;
  return math.atan2(deviceUpX, deviceUpY);
}

({double deviceUpX, double deviceUpY}) _deviceUpInPlane(DevicePose pose) {
  final q = pose.normalized();
  // Rotate world-up into device coordinates. Device x points right and y
  // points toward the top edge of the screen.
  final qx = -q.x;
  final qy = -q.y;
  final qz = -q.z;
  final tx = 2 * qy;
  final ty = -2 * qx;
  return (deviceUpX: q.w * tx - qz * ty, deviceUpY: q.w * ty + qz * tx);
}

double readableLineAngle(double angle) {
  var result = angle;
  while (result > math.pi / 2) {
    result -= math.pi;
  }
  while (result < -math.pi / 2) {
    result += math.pi;
  }
  return result;
}

double orientLineAngleForReading({
  required double lineAngle,
  required double readingAngle,
}) {
  var result = lineAngle;
  while (result - readingAngle > math.pi / 2) {
    result -= math.pi;
  }
  while (result - readingAngle < -math.pi / 2) {
    result += math.pi;
  }
  return result;
}

double horizonAnnotationAngle({
  required double horizonAngle,
  required double trajectoryAngle,
  double parallelThreshold = math.pi / 10,
  double maximumDeflection = math.pi / 18,
}) {
  final horizon = readableLineAngle(horizonAngle);
  final trajectory = readableLineAngle(trajectoryAngle);
  final difference = readableLineAngle(trajectory - horizon).abs();
  if (difference >= parallelThreshold || parallelThreshold <= 0) {
    return horizon;
  }
  final deflection = maximumDeflection * (1 - difference / parallelThreshold);
  final clockwise = readableLineAngle(horizon + deflection);
  final counterClockwise = readableLineAngle(horizon - deflection);
  final clockwiseSeparation = readableLineAngle(trajectory - clockwise).abs();
  final counterClockwiseSeparation = readableLineAngle(
    trajectory - counterClockwise,
  ).abs();
  return clockwiseSeparation > counterClockwiseSeparation
      ? clockwise
      : counterClockwise;
}

Offset annotationTopLeftFromAnchor({
  required double width,
  required double height,
  required double angle,
  required Offset outward,
}) {
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  final localX = cosine * outward.dx + sine * outward.dy;
  final localY = -sine * outward.dx + cosine * outward.dy;
  return Offset(localX >= 0 ? 0 : -width, localY >= 0 ? 0 : -height);
}

List<double> normalizeOpticalZoomStops(
  Iterable<double> values, {
  double tolerance = 0.08,
}) {
  final sorted = values.where((value) => value > 0).toList()..sort();
  return sorted.fold(<double>[], (result, value) {
    if (!result.any((existing) => (existing - value).abs() < tolerance)) {
      result.add(value);
    }
    return result;
  });
}

enum ZoomDialTickLevel { minor, medium, major }

class ZoomDialTick {
  const ZoomDialTick({required this.value, required this.level});

  final double value;
  final ZoomDialTickLevel level;
}

double zoomFromDialDrag({
  required double minZoom,
  required double maxZoom,
  required double startZoom,
  required double horizontalDelta,
  required double radius,
  double radiansPerUnit = 2.72,
}) {
  if (minZoom <= 0 ||
      maxZoom <= minZoom ||
      radius <= 0 ||
      radiansPerUnit <= 0) {
    return startZoom;
  }
  final range = math.log(maxZoom / minZoom);
  final startUnit =
      math.log(startZoom.clamp(minZoom, maxZoom) / minZoom) / range;
  final unit = (startUnit - horizontalDelta / (radius * radiansPerUnit)).clamp(
    0.0,
    1.0,
  );
  return minZoom * math.exp(range * unit);
}

double zoomDialRadius({
  required double width,
  required double height,
  double sagFraction = 0.62,
}) {
  if (width <= 0 || height <= 0 || sagFraction <= 0 || sagFraction >= 1) {
    return 0;
  }
  final halfWidth = width / 2;
  final sag = height * sagFraction;
  return (halfWidth * halfWidth + sag * sag) / (2 * sag);
}

List<ZoomDialTick> buildZoomDialTicks({
  required double minZoom,
  required double maxZoom,
  Iterable<double> opticalStops = const [],
}) {
  if (minZoom <= 0 || maxZoom <= minZoom) return const [];
  const segments = <({double from, double to, double step})>[
    (from: 0.1, to: 2, step: 0.1),
    (from: 2, to: 5, step: 0.25),
    (from: 5, to: 10, step: 0.5),
    (from: 10, to: 20, step: 1),
    (from: 20, to: 50, step: 2),
    (from: 50, to: 100, step: 5),
  ];
  final optical = opticalStops
      .where((value) => value >= minZoom && value <= maxZoom)
      .toList();
  final values = <double>{minZoom, maxZoom, ...optical};
  final mediumValues = <double>{};
  for (final segment in segments) {
    final lower = math.max(minZoom, segment.from);
    final upper = math.min(maxZoom, segment.to);
    if (lower > upper) continue;
    final first = (lower / segment.step).ceil();
    final last = (upper / segment.step).floor();
    for (var index = first; index <= last; index++) {
      final value = double.parse((index * segment.step).toStringAsFixed(4));
      values.add(value);
      if (index % 5 == 0) mediumValues.add(value);
    }
  }
  const canonicalMajor = [0.5, 1.0, 2.0, 3.0, 5.0, 10.0, 20.0, 50.0, 100.0];
  final majors = <double>{minZoom, maxZoom, ...optical};
  for (final value in canonicalMajor) {
    if (value < minZoom || value > maxZoom) continue;
    final crowdedByOptical = optical.any(
      (stop) => (stop - value).abs() / value < 0.12,
    );
    if (!crowdedByOptical) majors.add(value);
  }
  final sorted = values.toList()..sort();
  return [
    for (final value in sorted)
      ZoomDialTick(
        value: value,
        level: majors.any((major) => (major - value).abs() < 0.001)
            ? ZoomDialTickLevel.major
            : mediumValues.any((medium) => (medium - value).abs() < 0.001)
            ? ZoomDialTickLevel.medium
            : ZoomDialTickLevel.minor,
      ),
  ];
}

class DevicePose {
  const DevicePose({
    required this.x,
    required this.y,
    required this.z,
    required this.w,
    required this.timestampMicros,
    this.headingAccuracy = -1,
    this.sensorAccuracy = 0,
  });

  final double x;
  final double y;
  final double z;
  final double w;
  final int timestampMicros;
  final double headingAccuracy;
  final int sensorAccuracy;

  bool get isValid =>
      [x, y, z, w].every((value) => value.isFinite) &&
      x * x + y * y + z * z + w * w > 0.5;

  bool get isLowAccuracy =>
      sensorAccuracy <= 1 || (headingAccuracy >= 0 && headingAccuracy > 20);

  DevicePose normalized() {
    final length = math.sqrt(x * x + y * y + z * z + w * w);
    if (length == 0) return this;
    return DevicePose(
      x: x / length,
      y: y / length,
      z: z / length,
      w: w / length,
      timestampMicros: timestampMicros,
      headingAccuracy: headingAccuracy,
      sensorAccuracy: sensorAccuracy,
    );
  }

  DevicePose slerp(DevicePose other, double amount) {
    var ox = other.x;
    var oy = other.y;
    var oz = other.z;
    var ow = other.w;
    var dot = x * ox + y * oy + z * oz + w * ow;
    if (dot < 0) {
      dot = -dot;
      ox = -ox;
      oy = -oy;
      oz = -oz;
      ow = -ow;
    }
    if (dot > 0.9995) {
      return DevicePose(
        x: x + (ox - x) * amount,
        y: y + (oy - y) * amount,
        z: z + (oz - z) * amount,
        w: w + (ow - w) * amount,
        timestampMicros: other.timestampMicros,
        headingAccuracy: other.headingAccuracy,
        sensorAccuracy: other.sensorAccuracy,
      ).normalized();
    }
    final theta = math.acos(dot.clamp(-1.0, 1.0));
    final sinTheta = math.sin(theta);
    final a = math.sin((1 - amount) * theta) / sinTheta;
    final b = math.sin(amount * theta) / sinTheta;
    return DevicePose(
      x: x * a + ox * b,
      y: y * a + oy * b,
      z: z * a + oz * b,
      w: w * a + ow * b,
      timestampMicros: other.timestampMicros,
      headingAccuracy: other.headingAccuracy,
      sensorAccuracy: other.sensorAccuracy,
    );
  }
}

class CameraProjection {
  const CameraProjection({
    this.horizontalFovDegrees = 65,
    this.verticalFovDegrees = 50,
    this.isEstimated = true,
    this.quarterTurns = 0,
    this.isFrontFacing = false,
    this.mirrorX = false,
    this.zoomLevel = 1,
    this.focalLengthMm,
    this.cameraName,
    this.opticalZoomStops = const [1],
  });

  final double horizontalFovDegrees;
  final double verticalFovDegrees;
  final bool isEstimated;
  final int quarterTurns;
  final bool isFrontFacing;
  final bool mirrorX;
  final double zoomLevel;
  final double? focalLengthMm;
  final String? cameraName;
  final List<double> opticalZoomStops;

  double angularRadiusPixels(Size size, double angularDiameterDegrees) {
    if (size.isEmpty ||
        horizontalFovDegrees <= 0 ||
        verticalFovDegrees <= 0 ||
        angularDiameterDegrees <= 0) {
      return 0;
    }
    final horizontalFocalPixels =
        size.width / (2 * math.tan(horizontalFovDegrees * math.pi / 360));
    final verticalFocalPixels =
        size.height / (2 * math.tan(verticalFovDegrees * math.pi / 360));
    final angularRadius = angularDiameterDegrees * math.pi / 360;
    return math.tan(angularRadius) *
        (horizontalFocalPixels + verticalFocalPixels) /
        2;
  }

  CameraProjection copyWith({
    double? horizontalFovDegrees,
    double? verticalFovDegrees,
    bool? isEstimated,
    int? quarterTurns,
    bool? isFrontFacing,
    bool? mirrorX,
    double? zoomLevel,
    double? focalLengthMm,
    String? cameraName,
    List<double>? opticalZoomStops,
  }) => CameraProjection(
    horizontalFovDegrees: horizontalFovDegrees ?? this.horizontalFovDegrees,
    verticalFovDegrees: verticalFovDegrees ?? this.verticalFovDegrees,
    isEstimated: isEstimated ?? this.isEstimated,
    quarterTurns: quarterTurns ?? this.quarterTurns,
    isFrontFacing: isFrontFacing ?? this.isFrontFacing,
    mirrorX: mirrorX ?? this.mirrorX,
    zoomLevel: zoomLevel ?? this.zoomLevel,
    focalLengthMm: focalLengthMm ?? this.focalLengthMm,
    cameraName: cameraName ?? this.cameraName,
    opticalZoomStops: opticalZoomStops ?? this.opticalZoomStops,
  );
}

class TrajectoryPoint {
  const TrajectoryPoint({
    required this.time,
    required this.position,
    this.screenPosition,
  });

  final AstroDateTime time;
  final HorizontalPosition position;
  final Offset? screenPosition;

  TrajectoryPoint withScreenPosition(Offset? value) =>
      TrajectoryPoint(time: time, position: position, screenPosition: value);
}

class CelestialTrajectory {
  const CelestialTrajectory({required this.body, required this.points});

  final CelestialBody body;
  final List<TrajectoryPoint> points;
}

class TrajectoryMarker {
  const TrajectoryMarker({
    required this.label,
    required this.time,
    required this.position,
    this.isHorizonEvent = false,
  });

  final String label;
  final AstroDateTime time;
  final HorizontalPosition position;
  final bool isHorizonEvent;
}

class TrajectoryHit {
  const TrajectoryHit({
    required this.body,
    required this.time,
    required this.position,
    required this.screenPosition,
    required this.distance,
  });

  final CelestialBody body;
  final AstroDateTime time;
  final HorizontalPosition position;
  final Offset screenPosition;
  final double distance;

  Duration differenceFrom(AstroDateTime realNow) => time.difference(realNow);
}

class ArObservationEngine {
  const ArObservationEngine({this.calendarEngine = const CalendarEngine()});

  final CalendarEngine calendarEngine;

  MoonState moonState(AstroDateTime time) => calendarEngine.moonState(time);

  List<CelestialTrajectory> trajectories({
    required AstroDateTime selected,
    required ObserverPlace place,
    AtmosphericConditions atmosphere = const AtmosphericConditions(),
    int intervalMinutes = 5,
  }) {
    final start = selected.subtract(const Duration(hours: 12));
    final end = selected.add(const Duration(hours: 12));
    final sun = <TrajectoryPoint>[];
    final moon = <TrajectoryPoint>[];
    final times = <AstroDateTime>[start];
    var time = start.add(const Duration(minutes: 1));
    final remainder = time.minute % intervalMinutes;
    if (remainder != 0 || time.second != 0) {
      time = time.add(
        Duration(
          minutes: (intervalMinutes - remainder) % intervalMinutes,
          seconds: -time.second,
        ),
      );
    }
    while (time.isBefore(end)) {
      times.add(time);
      time = time.add(Duration(minutes: intervalMinutes));
    }
    if (times.last.compareTo(end) != 0) times.add(end);
    for (final time in times) {
      sun.add(
        TrajectoryPoint(
          time: time,
          position: calendarEngine.horizontalPosition(
            time,
            place,
            isMoon: false,
            atmosphere: atmosphere,
          ),
        ),
      );
      moon.add(
        TrajectoryPoint(
          time: time,
          position: calendarEngine.horizontalPosition(
            time,
            place,
            isMoon: true,
            atmosphere: atmosphere,
          ),
        ),
      );
    }
    return [
      CelestialTrajectory(body: CelestialBody.sun, points: sun),
      CelestialTrajectory(body: CelestialBody.moon, points: moon),
    ];
  }

  List<TrajectoryMarker> solarMarkers({
    required AstroDateTime selected,
    required ObserverPlace place,
    AtmosphericConditions atmosphere = const AtmosphericConditions(),
  }) {
    final start = selected.subtract(const Duration(hours: 12));
    final end = selected.add(const Duration(hours: 12));
    final result = <TrajectoryMarker>[];
    var day = AstroDateTime(start.year, start.month, start.day);
    final lastDay = AstroDateTime(end.year, end.month, end.day);
    while (!day.isAfter(lastDay)) {
      final sun = calendarEngine.day(day, place, atmosphere: atmosphere).sun;
      final events = <({String label, AstroDateTime? time, bool horizon})>[
        (label: '天文晨', time: sun.astronomicalDawn, horizon: false),
        (label: '航海晨', time: sun.nauticalDawn, horizon: false),
        (label: '民用晨', time: sun.civilDawn, horizon: false),
        (label: '日出', time: sun.rise, horizon: true),
        (label: '日落', time: sun.set, horizon: true),
        (label: '民用昏', time: sun.civilDusk, horizon: false),
        (label: '航海昏', time: sun.nauticalDusk, horizon: false),
        (label: '天文昏', time: sun.astronomicalDusk, horizon: false),
      ];
      for (final event in events) {
        final eventTime = event.time;
        if (eventTime == null ||
            eventTime.isBefore(start) ||
            eventTime.isAfter(end)) {
          continue;
        }
        result.add(
          TrajectoryMarker(
            label: event.label,
            time: eventTime,
            position: calendarEngine.horizontalPosition(
              eventTime,
              place,
              isMoon: false,
              atmosphere: atmosphere,
            ),
            isHorizonEvent: event.horizon,
          ),
        );
      }
      day = day.add(const Duration(days: 1));
    }
    return result..sort((a, b) => a.time.compareTo(b.time));
  }

  Offset? project({
    required HorizontalPosition position,
    required DevicePose pose,
    required CameraProjection projection,
    required Size size,
  }) {
    if (!pose.isValid || size.isEmpty) return null;
    final azimuth = position.azimuth * math.pi / 180;
    final altitude = position.altitude * math.pi / 180;
    final cosAltitude = math.cos(altitude);
    final world = (
      x: cosAltitude * math.sin(azimuth),
      y: cosAltitude * math.cos(azimuth),
      z: math.sin(altitude),
    );
    final device = _inverseRotate(pose.normalized(), world);
    var sx = projection.mirrorX ? -device.x : device.x;
    var sy = -device.y;
    final forward = projection.isFrontFacing ? device.z : -device.z;
    switch (projection.quarterTurns % 4) {
      case 1:
        final previousX = sx;
        sx = -sy;
        sy = previousX;
      case 2:
        sx = -sx;
        sy = -sy;
      case 3:
        final previousX = sx;
        sx = sy;
        sy = -previousX;
    }
    if (forward <= 0.001) return null;
    final fx =
        size.width /
        (2 * math.tan(projection.horizontalFovDegrees * math.pi / 360));
    final fy =
        size.height /
        (2 * math.tan(projection.verticalFovDegrees * math.pi / 360));
    final result = Offset(
      size.width / 2 + fx * sx / forward,
      size.height / 2 + fy * sy / forward,
    );
    if (!result.dx.isFinite || !result.dy.isFinite) return null;
    return result;
  }

  TrajectoryHit? hitTest({
    required List<CelestialTrajectory> trajectories,
    required DevicePose pose,
    required CameraProjection projection,
    required Size size,
    required ObserverPlace place,
    required AtmosphericConditions atmosphere,
    Set<CelestialBody> visibleBodies = const {
      CelestialBody.sun,
      CelestialBody.moon,
    },
    double radius = 20,
  }) {
    final target = size.center(Offset.zero);
    TrajectoryHit? best;
    for (final trajectory in trajectories) {
      if (!visibleBodies.contains(trajectory.body)) continue;
      for (var index = 1; index < trajectory.points.length; index++) {
        final first = trajectory.points[index - 1];
        final second = trajectory.points[index];
        final a = project(
          position: first.position,
          pose: pose,
          projection: projection,
          size: size,
        );
        final b = project(
          position: second.position,
          pose: pose,
          projection: projection,
          size: size,
        );
        if (a == null || b == null) continue;
        final segment = b - a;
        final lengthSquared = segment.distanceSquared;
        final fraction = lengthSquared == 0
            ? 0.0
            : ((target - a).dx * segment.dx + (target - a).dy * segment.dy) /
                  lengthSquared;
        final clamped = fraction.clamp(0.0, 1.0);
        final closest = a + segment * clamped;
        final distance = (closest - target).distance;
        if (distance > radius || (best != null && distance >= best.distance)) {
          continue;
        }
        final totalSeconds = second.time.difference(first.time).inSeconds;
        var centerSeconds = (totalSeconds * clamped).round();
        var windowSeconds = totalSeconds;
        // Refine against exact ephemeris values to substantially better than
        // the displayed one-minute precision.
        for (var pass = 0; pass < 5; pass++) {
          final candidates = [
            (centerSeconds - windowSeconds ~/ 4).clamp(0, totalSeconds),
            centerSeconds.clamp(0, totalSeconds),
            (centerSeconds + windowSeconds ~/ 4).clamp(0, totalSeconds),
          ];
          var candidateDistance = double.infinity;
          for (final seconds in candidates) {
            final time = first.time.add(Duration(seconds: seconds));
            final horizontal = calendarEngine.horizontalPosition(
              time,
              place,
              isMoon: trajectory.body == CelestialBody.moon,
              atmosphere: atmosphere,
            );
            final point = project(
              position: horizontal,
              pose: pose,
              projection: projection,
              size: size,
            );
            if (point == null) continue;
            final currentDistance = (point - target).distance;
            if (currentDistance < candidateDistance) {
              candidateDistance = currentDistance;
              centerSeconds = seconds;
            }
          }
          windowSeconds = math.max(1, windowSeconds ~/ 2);
        }
        final time = first.time.add(Duration(seconds: centerSeconds));
        final horizontal = calendarEngine.horizontalPosition(
          time,
          place,
          isMoon: trajectory.body == CelestialBody.moon,
          atmosphere: atmosphere,
        );
        final screen = project(
          position: horizontal,
          pose: pose,
          projection: projection,
          size: size,
        );
        if (screen != null) {
          best = TrajectoryHit(
            body: trajectory.body,
            time: time,
            position: horizontal,
            screenPosition: screen,
            distance: (screen - target).distance,
          );
        }
      }
    }
    return best;
  }

  ({double x, double y, double z}) _inverseRotate(
    DevicePose q,
    ({double x, double y, double z}) vector,
  ) {
    // Rotation by the conjugate: world ENU to device coordinates.
    final qx = -q.x;
    final qy = -q.y;
    final qz = -q.z;
    final qw = q.w;
    final tx = 2 * (qy * vector.z - qz * vector.y);
    final ty = 2 * (qz * vector.x - qx * vector.z);
    final tz = 2 * (qx * vector.y - qy * vector.x);
    return (
      x: vector.x + qw * tx + (qy * tz - qz * ty),
      y: vector.y + qw * ty + (qz * tx - qx * tz),
      z: vector.z + qw * tz + (qx * ty - qy * tx),
    );
  }
}
