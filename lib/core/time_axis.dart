import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import 'calendar_engine.dart';

enum TimeAxisTickLevel { minor, medium, major, midnight }

class TimeAxisTick {
  const TimeAxisTick({
    required this.dateTime,
    required this.level,
    required this.offsetMinutes,
  });

  final AstroDateTime dateTime;
  final TimeAxisTickLevel level;
  final int offsetMinutes;
}

AstroDateTime clampSupportedDateTime(AstroDateTime value) {
  final minimum = AstroDateTime(minimumSupportedYear, 1, 1);
  final maximum = AstroDateTime(maximumSupportedYear, 12, 31, 23, 59);
  final jd = value.toJ2000();
  if (jd <= minimum.toJ2000()) return minimum;
  if (jd >= maximum.toJ2000()) return maximum;
  return value;
}

AstroDateTime timeAxisDateFromDrag({
  required AstroDateTime start,
  required double horizontalDelta,
  required double width,
  required int visibleMinutes,
}) {
  if (width <= 0 || visibleMinutes <= 0) return start;
  final deltaMinutes = (-horizontalDelta / width * visibleMinutes).round();
  return clampSupportedDateTime(start.add(Duration(minutes: deltaMinutes)));
}

List<TimeAxisTick> buildTimeAxisTicks(
  AstroDateTime center, {
  required int visibleMinutes,
  int intervalMinutes = 15,
}) {
  if (visibleMinutes <= 0 || intervalMinutes <= 0) return const [];
  final centerMinute = (center.toJ2000() * 1440).round();
  final halfRange = visibleMinutes ~/ 2 + intervalMinutes;
  final first =
      ((centerMinute - halfRange) / intervalMinutes).floor() * intervalMinutes;
  final last =
      ((centerMinute + halfRange) / intervalMinutes).ceil() * intervalMinutes;
  return [
    for (var minute = first; minute <= last; minute += intervalMinutes)
      _tickAt(minute, centerMinute),
  ];
}

TimeAxisTick _tickAt(int absoluteMinute, int centerMinute) {
  final date = AstroDateTime.fromJ2000(absoluteMinute / 1440);
  final level = date.hour == 0 && date.minute == 0
      ? TimeAxisTickLevel.midnight
      : date.minute == 0
      ? TimeAxisTickLevel.major
      : date.minute == 30
      ? TimeAxisTickLevel.medium
      : TimeAxisTickLevel.minor;
  return TimeAxisTick(
    dateTime: date,
    level: level,
    offsetMinutes: absoluteMinute - centerMinute,
  );
}

int timeAxisHapticBoundary(AstroDateTime value) =>
    (value.toJ2000() * 24).floor();
