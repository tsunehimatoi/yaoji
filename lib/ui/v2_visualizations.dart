import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_device_compass/flutter_device_compass.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/calendar_engine.dart';
import '../core/eclipse_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../core/world_map_geometry.dart';
import 'app_theme.dart';
import 'moon_texture_disc.dart';

class DaylightClock extends StatefulWidget {
  const DaylightClock({
    super.key,
    required this.data,
    required this.realtime,
    required this.expected,
    required this.onTimeChanged,
    required this.isRealtime,
  });

  final DaySnapshot data;
  final AstroDateTime realtime;
  final AstroDateTime expected;
  final ValueChanged<double> onTimeChanged;
  final bool isRealtime;

  @override
  State<DaylightClock> createState() => _DaylightClockState();
}

class _DaylightClockState extends State<DaylightClock>
    with SingleTickerProviderStateMixin {
  StreamSubscription<CompassEvent>? _headingSubscription;
  final ValueNotifier<double?> _deviceHeading = ValueNotifier(null);
  final Stopwatch _headingClock = Stopwatch();
  late final Ticker _headingTicker;
  double? _filteredHeading;
  double? _headingFrom;
  double? _headingTarget;
  Duration _headingInterpolationStart = Duration.zero;
  Duration _headingInterpolationDuration = const Duration(milliseconds: 30);
  Duration? _lastHeadingSampleAt;

  @override
  void initState() {
    super.initState();
    _headingClock.start();
    _headingTicker = createTicker(_tickHeading);
    _startDeviceHeading();
  }

  Future<void> _startDeviceHeading() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final locator = GeolocatorPlatform.instance;
        if (await locator.checkPermission() == LocationPermission.denied) {
          await locator.requestPermission();
        }
      }
      _headingSubscription = FlutterCompass.events?.listen((event) {
        final heading = event.heading;
        if (!mounted || heading == null || !heading.isFinite) return;
        _acceptHeading(heading);
      }, onError: (_) {});
    } catch (_) {
      // Tests, desktops, denied permissions and devices without a compass all
      // use the deterministic north-up fallback.
    }
  }

  void _acceptHeading(double rawHeading) {
    final now = _headingClock.elapsed;
    final normalized = (rawHeading % 360 + 360) % 360;
    final previousFiltered = _filteredHeading;
    if (previousFiltered == null) {
      _filteredHeading = normalized;
      _headingFrom = normalized;
      _headingTarget = normalized;
      _lastHeadingSampleAt = now;
      _deviceHeading.value = normalized;
      return;
    }

    final lastSampleAt = _lastHeadingSampleAt;
    final sampleMicros = lastSampleAt == null
        ? 30000
        : (now - lastSampleAt).inMicroseconds.clamp(8333, 50000);
    _lastHeadingSampleAt = now;

    // Preserve the previous noise filtering strength independently of the
    // sensor's actual sample rate, then interpolate the filtered targets at
    // the display refresh rate.
    final filterAmount = 1 - math.pow(0.78, sampleMicros / 50000);
    final filtered =
        (previousFiltered +
            _shortestHeadingDelta(previousFiltered, normalized) * filterAmount +
            360) %
        360;
    final current = _interpolatedHeading(now);
    _filteredHeading = filtered;
    if (_shortestHeadingDelta(current, filtered).abs() < 0.05) return;

    _headingFrom = current;
    _headingTarget = filtered;
    _headingInterpolationStart = now;
    _headingInterpolationDuration = Duration(microseconds: sampleMicros);
    if (!_headingTicker.isActive) _headingTicker.start();
  }

  void _tickHeading(Duration _) {
    final now = _headingClock.elapsed;
    final next = _interpolatedHeading(now);
    final current = _deviceHeading.value;
    if (current == null || _shortestHeadingDelta(current, next).abs() >= 0.01) {
      _deviceHeading.value = next;
    }
    if (now - _headingInterpolationStart >= _headingInterpolationDuration) {
      _deviceHeading.value = _headingTarget;
      _headingTicker.stop();
    }
  }

  double _interpolatedHeading(Duration now) {
    final from = _headingFrom ?? _filteredHeading ?? 0;
    final target = _headingTarget ?? from;
    final durationMicros = _headingInterpolationDuration.inMicroseconds;
    if (durationMicros <= 0) return target;
    final progress =
        ((now - _headingInterpolationStart).inMicroseconds / durationMicros)
            .clamp(0.0, 1.0);
    return (from + _shortestHeadingDelta(from, target) * progress + 360) % 360;
  }

  double _shortestHeadingDelta(double from, double to) =>
      (to - from + 540) % 360 - 180;

  @override
  void dispose() {
    _headingSubscription?.cancel();
    _headingTicker.dispose();
    _headingClock.stop();
    _deviceHeading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, 470.0);
        return Center(
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              _RingDialGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    _RingDialGestureRecognizer
                  >(
                    _RingDialGestureRecognizer.new,
                    (recognizer) => recognizer
                      ..dialSize = Size.square(size)
                      ..onPosition = (point) =>
                          _setTimeFromPoint(point, Size.square(size)),
                  ),
            },
            child: SizedBox.square(
              dimension: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _DaylightClockPainter(
                        data: widget.data,
                        realtime: widget.realtime,
                        expected: widget.expected,
                        dark: Theme.of(context).brightness == Brightness.dark,
                        deviceHeading: _deviceHeading,
                        isRealtime: widget.isRealtime,
                        l10n: context.l10n,
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.isRealtime
                              ? context.l10n.mode_realtime
                              : context.l10n.mode_expected,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: widget.isRealtime
                                    ? Theme.of(context).colorScheme.onSurface
                                          .withValues(alpha: 0.48)
                                    : Theme.of(context).colorScheme.primary
                                          .withValues(alpha: 0.86),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _shortTime(widget.data.date),
                          style: Theme.of(context).textTheme.displayMedium
                              ?.copyWith(fontSize: size * 0.115),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _daylightLabel(),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${context.l10n.translateMoonPhase(widget.data.moonState.phase)} '
                          '${(widget.data.moonState.illumination * 100).toStringAsFixed(0)}%',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _setTimeFromPoint(Offset point, Size size) {
    final center = size.center(Offset.zero);
    final delta = point - center;
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    widget.onTimeChanged(angle / (math.pi * 2) * 1440);
  }

  String _duration(Duration? value) => context.l10n.formatDuration(value);

  String _daylightLabel() => switch (widget.data.sun.polarStatus) {
    PolarStatus.polarDay => context.l10n.polar_day,
    PolarStatus.polarNight => context.l10n.polar_night,
    PolarStatus.none =>
      '${context.l10n.sunshine_duration} ${_duration(widget.data.daylight)}',
  };

  String _shortTime(AstroDateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

class _RingDialGestureRecognizer extends OneSequenceGestureRecognizer {
  Size dialSize = Size.zero;
  ValueChanged<Offset>? onPosition;
  int? _activePointer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_activePointer != null || !_isOnRing(event.localPosition)) {
      resolve(GestureDisposition.rejected);
      return;
    }
    _activePointer = event.pointer;
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
    onPosition?.call(event.localPosition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    if (event is PointerMoveEvent) {
      onPosition?.call(event.localPosition);
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
      _activePointer = null;
    }
  }

  bool _isOnRing(Offset point) {
    final center = dialSize.center(Offset.zero);
    final distance = (point - center).distance;
    final radius = dialSize.shortestSide * 0.33;
    final ringWidth = dialSize.shortestSide * 0.075;
    return distance >= radius - ringWidth * 0.78 &&
        distance <= radius + ringWidth * 0.78;
  }

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {
    if (_activePointer != pointer) return;
    stopTrackingPointer(pointer);
    _activePointer = null;
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _activePointer = null;
  }

  @override
  String get debugDescription => 'ring dial';
}

class _TextPainterKey {
  const _TextPainterKey(
    this.text,
    this.colorValue,
    this.fontSizeKey,
    this.fontWeightIndex,
    this.alignIndex,
  );

  final String text;
  final int colorValue;
  final int fontSizeKey;
  final int fontWeightIndex;
  final int alignIndex;

  @override
  bool operator ==(Object other) =>
      other is _TextPainterKey &&
      other.text == text &&
      other.colorValue == colorValue &&
      other.fontSizeKey == fontSizeKey &&
      other.fontWeightIndex == fontWeightIndex &&
      other.alignIndex == alignIndex;

  @override
  int get hashCode =>
      Object.hash(text, colorValue, fontSizeKey, fontWeightIndex, alignIndex);
}

final Map<_TextPainterKey, TextPainter> _dialTextPainterCache = {};

TextPainter _getDialTextPainter(
  String text,
  Color color,
  double fontSize, {
  FontWeight fontWeight = FontWeight.w700,
  TextAlign textAlign = TextAlign.left,
}) {
  final fontSizeKey = (fontSize * 10).round();
  final key = _TextPainterKey(
    text,
    color.toARGB32(),
    fontSizeKey,
    fontWeight.value,
    textAlign.index,
  );
  var painter = _dialTextPainterCache[key];
  if (painter == null) {
    if (_dialTextPainterCache.length > 512) {
      _dialTextPainterCache.clear();
    }
    painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
    )..layout();
    _dialTextPainterCache[key] = painter;
  }
  return painter;
}

class _DaylightClockPainter extends CustomPainter {
  _DaylightClockPainter({
    required this.data,
    required this.realtime,
    required this.expected,
    required this.dark,
    required this.deviceHeading,
    required this.isRealtime,
    required this.l10n,
  }) : super(repaint: deviceHeading);

  static const _twilightColors = <Color>[
    Color(0xFF7195C3),
    Color(0xFF91AECE),
    Color(0xFFE99562),
    AppColors.sun,
  ];
  static const _indicatorRed = Color(0xFFFF5D62);

  final DaySnapshot data;
  final AstroDateTime realtime;
  final AstroDateTime expected;
  final bool dark;
  final ValueListenable<double?> deviceHeading;
  final bool isRealtime;
  final GeneratedAppLocalizations l10n;

  double _minute(AstroDateTime? value) {
    if (value == null) return 0;
    return value.hour * 60 + value.minute + value.second / 60;
  }

  int _wholeMinute(AstroDateTime value) => value.hour * 60 + value.minute;

  double _angle(double minute) => minute / 1440 * math.pi * 2 - math.pi / 2;

  void _arc(
    Canvas canvas,
    Rect rect,
    AstroDateTime? start,
    AstroDateTime? end,
    Color color,
    double width,
  ) {
    if (start == null || end == null) return;
    var a = _minute(start);
    var b = _minute(end);
    if (b <= a) b += 1440;
    canvas.drawArc(
      rect,
      _angle(a),
      (b - a) / 1440 * math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.33;
    final ring = Rect.fromCircle(center: center, radius: radius);
    final ringWidth = size.shortestSide * 0.075;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..color = dark ? const Color(0xFF07101D) : const Color(0xFF27313D),
    );
    if (data.sun.polarStatus == PolarStatus.polarDay) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth
          ..color = _twilightColors[3],
      );
    }

    _arc(
      canvas,
      ring,
      data.sun.astronomicalDawn,
      data.sun.nauticalDawn,
      _twilightColors[0],
      ringWidth,
    );
    _arc(
      canvas,
      ring,
      data.sun.nauticalDawn,
      data.sun.civilDawn,
      _twilightColors[1],
      ringWidth,
    );
    for (final interval in data.sun.civilTwilightIntervals) {
      _arc(
        canvas,
        ring,
        interval.start,
        interval.end,
        _twilightColors[2],
        ringWidth,
      );
    }
    _arc(
      canvas,
      ring,
      data.sun.rise,
      data.sun.set,
      _twilightColors[3],
      ringWidth,
    );
    _arc(
      canvas,
      ring,
      data.sun.civilDusk,
      data.sun.nauticalDusk,
      _twilightColors[1],
      ringWidth,
    );
    _arc(
      canvas,
      ring,
      data.sun.nauticalDusk,
      data.sun.astronomicalDusk,
      _twilightColors[0],
      ringWidth,
    );

    final moonRing = Rect.fromCircle(
      center: center,
      radius: radius - ringWidth * 0.78,
    );
    final moonEventRadius = radius - ringWidth * 0.78;
    for (final interval in data.moonVisibilityIntervals) {
      _arc(
        canvas,
        moonRing,
        interval.start,
        interval.end,
        AppColors.moon.withValues(alpha: 0.85),
        ringWidth * 0.16,
      );
    }

    _eventLabels(canvas, size, center, radius, ringWidth, [
      (
        time: data.sun.astronomicalDawn,
        label: l10n.dawn_astronomical,
        color: _twilightColors[0],
        isDawn: true,
      ),
      (
        time: data.sun.nauticalDawn,
        label: l10n.dawn_nautical,
        color: _twilightColors[1],
        isDawn: true,
      ),
      (
        time: data.sun.civilDawn,
        label: l10n.dawn_civil,
        color: _twilightColors[2],
        isDawn: true,
      ),
      (
        time: data.sun.rise,
        label: l10n.sunrise,
        color: _twilightColors[3],
        isDawn: true,
      ),
      (
        time: data.sun.set,
        label: l10n.sunset,
        color: _twilightColors[3],
        isDawn: false,
      ),
      (
        time: data.sun.civilDusk,
        label: l10n.dusk_civil,
        color: _twilightColors[2],
        isDawn: false,
      ),
      (
        time: data.sun.nauticalDusk,
        label: l10n.dusk_nautical,
        color: _twilightColors[1],
        isDawn: false,
      ),
      (
        time: data.sun.astronomicalDusk,
        label: l10n.dusk_astronomical,
        color: _twilightColors[0],
        isDawn: false,
      ),
    ]);
    _eventTick(
      canvas,
      center,
      radius,
      ringWidth,
      data.sun.transit,
      l10n.solar_noon,
      AppColors.sun,
    );
    _eventTick(
      canvas,
      center,
      moonEventRadius,
      ringWidth,
      data.moon.rise,
      l10n.moonrise,
      AppColors.moon,
      inward: true,
      thin: true,
    );
    _eventTick(
      canvas,
      center,
      moonEventRadius,
      ringWidth,
      data.moon.transit,
      l10n.lunar_noon,
      AppColors.moon,
      inward: true,
      thin: true,
    );
    _eventTick(
      canvas,
      center,
      moonEventRadius,
      ringWidth,
      data.moon.set,
      l10n.moonset,
      AppColors.moon,
      inward: true,
      thin: true,
    );

    _compassLayer(canvas, size, center, radius, ringWidth);
    _timeHands(canvas, center, radius, ringWidth);
    _timeScale(canvas, center, radius, ringWidth);
  }

  void _eventLabels(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    double ringWidth,
    List<({AstroDateTime? time, String label, Color color, bool isDawn})>
    events,
  ) {
    final labels = <_DialEventLabel>[];
    final ringOuterRadius = radius + ringWidth / 2;
    final ringGap = ringWidth * 0.16;
    for (final event in events) {
      final time = event.time;
      if (time == null) continue;
      final eventAngle = _angle(_minute(time));
      final direction = Offset(math.cos(eventAngle), math.sin(eventAngle));
      final availableWidth =
          _distanceToEdge(size, center, direction) -
          ringOuterRadius -
          ringGap -
          4;
      final eventText = event.isDawn
          ? '${_shortTime(time)} ${event.label}'
          : '${event.label} ${_shortTime(time)}';

      TextPainter buildPainter(double fontSize) => _getDialTextPainter(
        eventText,
        event.color,
        fontSize,
        fontWeight: FontWeight.w700,
      );

      final preferredPainter = buildPainter(9.2);
      final scale = preferredPainter.width <= availableWidth
          ? 1.0
          : availableWidth / preferredPainter.width;
      final painter = scale >= 0.999
          ? preferredPainter
          : buildPainter((9.2 * scale).clamp(5.8, 9.2));
      labels.add(
        _DialEventLabel(
          painter: painter,
          trueAngle: eventAngle,
          centerRadius: ringOuterRadius + ringGap + painter.width / 2,
          isDawn: event.isDawn,
        ),
      );
    }

    _spreadEventAngles(labels.where((label) => label.isDawn).toList());
    _spreadEventAngles(labels.where((label) => !label.isDawn).toList());

    for (final label in labels) {
      final angle = label.displayAngle;
      final direction = Offset(math.cos(angle), math.sin(angle));
      var rotation = angle;
      if (math.cos(rotation) < 0) rotation += math.pi;
      final labelCenter = center + direction * label.centerRadius;
      canvas.save();
      canvas.translate(labelCenter.dx, labelCenter.dy);
      canvas.rotate(rotation);
      label.painter.paint(
        canvas,
        Offset(-label.painter.width / 2, -label.painter.height / 2),
      );
      canvas.restore();
    }
  }

  double _distanceToEdge(Size size, Offset center, Offset direction) {
    var minDist = double.infinity;
    if (direction.dx > 0) {
      final d = (size.width - center.dx) / direction.dx;
      if (d < minDist) minDist = d;
    } else if (direction.dx < 0) {
      final d = -center.dx / direction.dx;
      if (d < minDist) minDist = d;
    }
    if (direction.dy > 0) {
      final d = (size.height - center.dy) / direction.dy;
      if (d < minDist) minDist = d;
    } else if (direction.dy < 0) {
      final d = -center.dy / direction.dy;
      if (d < minDist) minDist = d;
    }
    return minDist;
  }

  void _spreadEventAngles(List<_DialEventLabel> labels) {
    if (labels.length < 2) return;
    labels.sort((a, b) => a.trueAngle.compareTo(b.trueAngle));
    labels.first.displayAngle = labels.first.trueAngle;
    for (var index = 1; index < labels.length; index++) {
      final previous = labels[index - 1];
      final current = labels[index];
      final minimumArc =
          (previous.painter.height + current.painter.height) / 2 + 3;
      final minimumAngle =
          minimumArc / math.min(previous.centerRadius, current.centerRadius);
      current.displayAngle = math.max(
        current.trueAngle,
        previous.displayAngle + minimumAngle,
      );
    }
    final averageShift =
        labels
            .map((label) => label.displayAngle - label.trueAngle)
            .reduce((a, b) => a + b) /
        labels.length;
    for (final label in labels) {
      label.displayAngle -= averageShift;
    }
  }

  void _timeHands(
    Canvas canvas,
    Offset center,
    double radius,
    double ringWidth,
  ) {
    final activeColor = _indicatorRed.withValues(alpha: 0.96);
    final inactiveColor = _indicatorRed.withValues(alpha: 0.34);

    if (isRealtime) {
      _timeHand(
        canvas,
        center,
        radius,
        ringWidth,
        expected,
        inactiveColor,
        0,
        1.5,
      );
      _timeHand(
        canvas,
        center,
        radius,
        ringWidth,
        realtime,
        activeColor,
        0,
        2.3,
      );
    } else {
      _timeHand(
        canvas,
        center,
        radius,
        ringWidth,
        realtime,
        inactiveColor,
        0,
        1.5,
      );
      _timeHand(
        canvas,
        center,
        radius,
        ringWidth,
        expected,
        activeColor,
        0,
        2.3,
      );
    }
  }

  void _timeHand(
    Canvas canvas,
    Offset center,
    double radius,
    double ringWidth,
    AstroDateTime time,
    Color color,
    double lateralOffset,
    double strokeWidth,
  ) {
    final angle = _angle(_wholeMinute(time).toDouble());
    final direction = Offset(math.cos(angle), math.sin(angle));
    final normal = Offset(-direction.dy, direction.dx);
    final offset = normal * lateralOffset;
    final start = center + direction * (radius - ringWidth * 1.28) + offset;
    final end = center + direction * (radius + ringWidth * 0.24) + offset;
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  void _timeScale(
    Canvas canvas,
    Offset center,
    double radius,
    double ringWidth,
  ) {
    final color = dark
        ? Colors.white.withValues(alpha: 0.72)
        : AppColors.ink.withValues(alpha: 0.72);
    for (final hour in [0, 6, 12, 18]) {
      final angle = _angle(hour * 60);
      final direction = Offset(math.cos(angle), math.sin(angle));
      final start = center + direction * (radius + ringWidth * 0.62);
      final end = center + direction * (radius - ringWidth * 0.58);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = color
          ..strokeWidth = 1.35
          ..strokeCap = StrokeCap.round,
      );
      _label(
        canvas,
        center + direction * (radius + ringWidth * 1.05),
        hour.toString().padLeft(2, '0'),
        dark,
        color: color,
      );
    }
  }

  void _compassLayer(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    double ringWidth,
  ) {
    final foreground = dark ? Colors.white70 : AppColors.ink;
    final heading = deviceHeading.value ?? 0;
    for (var index = 0; index < 16; index++) {
      final bearing = index * 22.5;
      final direction = _bearingDirection(bearing, heading);
      final isCardinal = index % 4 == 0;
      final outer = center + direction * (radius - ringWidth * 0.76);
      final inner = outer - direction * ringWidth * (isCardinal ? 0.24 : 0.12);
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color = index == 0
              ? _indicatorRed.withValues(alpha: 0.82)
              : foreground.withValues(alpha: isCardinal ? 0.48 : 0.22)
          ..strokeWidth = isCardinal ? 1.4 : 0.9
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final cardinal in [
      (bearing: 0.0, label: l10n.north),
      (bearing: 90.0, label: l10n.east),
      (bearing: 180.0, label: l10n.south),
      (bearing: 270.0, label: l10n.west),
    ]) {
      final direction = _bearingDirection(cardinal.bearing, heading);
      _label(
        canvas,
        center + direction * (radius - ringWidth * 1.18),
        cardinal.label,
        dark,
        color: cardinal.bearing == 0
            ? _indicatorRed
            : foreground.withValues(alpha: 0.66),
        fontSize: cardinal.bearing == 0 ? 9 : 8,
      );
    }

    final northDirection = _bearingDirection(0, heading);
    final northTip = center + northDirection * (radius - ringWidth * 0.72);
    final northNormal = Offset(-northDirection.dy, northDirection.dx);
    final northBase = center + northDirection * (radius - ringWidth * 0.91);
    canvas.drawPath(
      Path()
        ..moveTo(northTip.dx, northTip.dy)
        ..lineTo(
          (northBase + northNormal * 3.2).dx,
          (northBase + northNormal * 3.2).dy,
        )
        ..lineTo(
          (northBase - northNormal * 3.2).dx,
          (northBase - northNormal * 3.2).dy,
        )
        ..close(),
      Paint()..color = _indicatorRed.withValues(alpha: 0.96),
    );

    final azimuthSeparation =
        ((data.sunPosition.azimuth - data.moonPosition.azimuth + 540) % 360 -
                180)
            .abs();
    final markerOffset = azimuthSeparation < 12 ? ringWidth * 0.13 : 0.0;
    final compassRadius = radius - ringWidth * 0.76;
    _azimuthMarker(
      canvas,
      center,
      compassRadius,
      ringWidth * 0.38,
      data.sunPosition,
      heading,
      AppColors.sun,
      l10n.sun_label,
      tangentialOffset: -markerOffset,
    );
    _azimuthMarker(
      canvas,
      center,
      compassRadius,
      ringWidth * 0.38,
      data.moonPosition,
      heading,
      AppColors.moon,
      l10n.moon_label,
      tangentialOffset: markerOffset,
    );
  }

  Offset _bearingDirection(double bearing, double heading) {
    final angle = (bearing - heading - 90) * math.pi / 180;
    return Offset(math.cos(angle), math.sin(angle));
  }

  void _azimuthMarker(
    Canvas canvas,
    Offset center,
    double compassRadius,
    double needleLength,
    HorizontalPosition position,
    double heading,
    Color color,
    String label, {
    double tangentialOffset = 0,
  }) {
    final direction = _bearingDirection(position.azimuth, heading);
    final normal = Offset(-direction.dy, direction.dx);
    final offset = normal * tangentialOffset;
    final visible = position.altitude >= 0;
    final markerColor = color.withValues(alpha: visible ? 0.96 : 0.38);
    final inner =
        center + direction * (compassRadius - needleLength / 2) + offset;
    final outer =
        center + direction * (compassRadius + needleLength / 2) + offset;
    canvas.drawLine(
      inner,
      outer,
      Paint()
        ..color = markerColor
        ..strokeWidth = visible ? 3 : 2
        ..strokeCap = StrokeCap.round,
    );
    _label(
      canvas,
      center + direction * (compassRadius - needleLength * 1.05) + offset,
      label,
      dark,
      color: markerColor,
      fontSize: 8.5,
    );
  }

  void _eventTick(
    Canvas canvas,
    Offset center,
    double radius,
    double ringWidth,
    AstroDateTime? time,
    String text,
    Color color, {
    bool inward = false,
    bool thin = false,
  }) {
    if (time == null) return;
    final angle = _angle(_minute(time));
    final direction = Offset(math.cos(angle), math.sin(angle));
    final point = center + direction * radius;
    final halfTick = ringWidth * 0.27;
    final labelRadius = inward
        ? radius - ringWidth * 0.58
        : radius + ringWidth * 0.88;
    final labelPoint = center + direction * labelRadius;
    final labelPainter = _getDialTextPainter(
      '$text\n${_shortTime(time)}',
      color,
      8.5,
      fontWeight: FontWeight.w700,
      textAlign: TextAlign.center,
    );
    final halfWidth = labelPainter.width / 2;
    final halfHeight = labelPainter.height / 2;
    final horizontalDistance = direction.dx.abs() < 0.001
        ? double.infinity
        : halfWidth / direction.dx.abs();
    final verticalDistance = direction.dy.abs() < 0.001
        ? double.infinity
        : halfHeight / direction.dy.abs();
    final labelEdgeDistance = math.min(horizontalDistance, verticalDistance);
    final lineEnd = inward
        ? labelPoint + direction * (labelEdgeDistance + 2.5)
        : labelPoint - direction * (labelEdgeDistance + 2.5);
    if (thin) {
      canvas.drawLine(
        point,
        lineEnd,
        Paint()
          ..color = color.withValues(alpha: 0.72)
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawLine(
        point - direction * halfTick,
        point + direction * halfTick,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        point,
        lineEnd,
        Paint()
          ..color = color.withValues(alpha: 0.7)
          ..strokeWidth = 1,
      );
    }
    labelPainter.paint(
      canvas,
      labelPoint - Offset(labelPainter.width / 2, labelPainter.height / 2),
    );
  }

  String _shortTime(AstroDateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  void _label(
    Canvas canvas,
    Offset center,
    String text,
    bool dark, {
    Color? color,
    double fontSize = 10,
  }) {
    final textColor = color ?? (dark ? Colors.white70 : AppColors.ink);
    final painter = _getDialTextPainter(
      text,
      textColor,
      fontSize,
      fontWeight: FontWeight.w700,
      textAlign: TextAlign.center,
    );
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_DaylightClockPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate._wholeMinute(oldDelegate.realtime) !=
          _wholeMinute(realtime) ||
      oldDelegate._wholeMinute(oldDelegate.expected) !=
          _wholeMinute(expected) ||
      oldDelegate.dark != dark ||
      oldDelegate.deviceHeading != deviceHeading ||
      oldDelegate.isRealtime != isRealtime;
}

class _DialEventLabel {
  _DialEventLabel({
    required this.painter,
    required this.trueAngle,
    required this.centerRadius,
    required this.isDawn,
  }) : displayAngle = trueAngle;

  final TextPainter painter;
  final double trueAngle;
  final double centerRadius;
  final bool isDawn;
  double displayAngle;
}

class SkyAltitudeChart extends StatelessWidget {
  const SkyAltitudeChart({
    super.key,
    required this.samples,
    required this.selectedMinute,
    required this.selectedSun,
    required this.selectedMoon,
    required this.onTimeChanged,
    this.height = 330,
  });

  final List<SkySample> samples;
  final double selectedMinute;
  final HorizontalPosition selectedSun;
  final HorizontalPosition selectedMoon;
  final ValueChanged<double> onTimeChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.precise,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) =>
            _handle(details.localPosition, context.size?.width ?? 1),
        onHorizontalDragStart: (details) =>
            _handle(details.localPosition, context.size?.width ?? 1),
        onHorizontalDragUpdate: (details) =>
            _handle(details.localPosition, context.size?.width ?? 1),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Semantics(
            label:
                '${context.l10n.daily_altitude} ${context.l10n.drag_grid_hint}',
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _SkyAltitudePainter(
                  samples: samples,
                  selectedMinute: selectedMinute,
                  selectedSun: selectedSun,
                  selectedMoon: selectedMoon,
                  dark: Theme.of(context).brightness == Brightness.dark,
                  primary: Theme.of(context).colorScheme.primary,
                  l10n: context.l10n,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handle(Offset point, double width) {
    const left = 42.0;
    const right = 18.0;
    onTimeChanged(
      ((point.dx - left) / (width - left - right) * 1440).clamp(0, 1439),
    );
  }
}

class _SkyAltitudePainter extends CustomPainter {
  const _SkyAltitudePainter({
    required this.samples,
    required this.selectedMinute,
    required this.selectedSun,
    required this.selectedMoon,
    required this.dark,
    required this.primary,
    required this.l10n,
  });

  final List<SkySample> samples;
  final double selectedMinute;
  final HorizontalPosition selectedSun;
  final HorizontalPosition selectedMoon;
  final bool dark;
  final Color primary;
  final GeneratedAppLocalizations l10n;

  @override
  void paint(Canvas canvas, Size size) {
    const chartAccent = Color(0xFF54D0D7);

    const left = 42.0;
    const right = 18.0;
    const top = 28.0;
    const bottom = 32.0;
    final plot = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    double x(double minute) => plot.left + minute / 1440 * plot.width;
    double y(double altitude) =>
        plot.bottom - ((altitude.clamp(-90, 90) + 90) / 180) * plot.height;

    canvas.drawRect(plot, Paint()..color = Colors.black);
    _drawSkyBands(canvas, plot, x);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 0.7;
    for (final altitude in [-90, -60, -30, 30, 60, 90]) {
      canvas.drawLine(
        Offset(plot.left, y(altitude.toDouble())),
        Offset(plot.right, y(altitude.toDouble())),
        gridPaint,
      );
      _label(canvas, Offset(3, y(altitude.toDouble()) - 7), '$altitude°');
    }
    final horizonY = y(0);
    canvas.drawLine(
      Offset(plot.left, horizonY),
      Offset(plot.right, horizonY),
      Paint()
        ..color = chartAccent
        ..strokeWidth = 2.4,
    );
    _label(
      canvas,
      Offset(plot.left + 6, horizonY - 17),
      l10n.horizon_label,
      color: chartAccent,
    );
    for (final hour in [0, 6, 12, 18, 24]) {
      final dx = x(hour * 60);
      canvas.drawLine(Offset(dx, plot.top), Offset(dx, plot.bottom), gridPaint);
      _label(canvas, Offset(dx - 9, plot.bottom + 8), '$hour');
    }

    final sunPoints = _curvePoints(
      samples.map((e) => (e.minuteOfDay.toDouble(), e.sun.altitude)),
      selectedSun.altitude,
      x,
      y,
    );
    final moonPoints = _curvePoints(
      samples.map((e) => (e.minuteOfDay.toDouble(), e.moon.altitude)),
      selectedMoon.altitude,
      x,
      y,
    );
    _curve(canvas, sunPoints, AppColors.sun, 2.5);
    _curve(canvas, moonPoints, AppColors.moon, 2.2);

    final selectedX = x(selectedMinute);
    canvas.drawLine(
      Offset(selectedX, plot.top),
      Offset(selectedX, plot.bottom),
      Paint()
        ..color = chartAccent.withValues(alpha: 0.86)
        ..strokeWidth = 1.5,
    );
    final sunPoint = Offset(selectedX, y(selectedSun.altitude));
    final moonPoint = Offset(selectedX, y(selectedMoon.altitude));
    _selectedPoint(canvas, sunPoint, AppColors.sun);
    _selectedPoint(canvas, moonPoint, AppColors.moon);
    var sunTagY = sunPoint.dy;
    var moonTagY = moonPoint.dy;
    if ((sunTagY - moonTagY).abs() < 27) {
      if (sunTagY <= moonTagY) {
        sunTagY -= 13;
        moonTagY += 13;
      } else {
        sunTagY += 13;
        moonTagY -= 13;
      }
    }
    final putLeft = selectedX > plot.center.dx;
    _valueTag(
      canvas,
      plot,
      Offset(selectedX, sunTagY),
      '${l10n.sun_label} ${selectedSun.altitude.toStringAsFixed(1)}°',
      AppColors.sun,
      putLeft,
    );
    _valueTag(
      canvas,
      plot,
      Offset(selectedX, moonTagY),
      '${l10n.moon_label} ${selectedMoon.altitude.toStringAsFixed(1)}°',
      AppColors.moon,
      putLeft,
    );
    final roundedMinute = selectedMinute.round().clamp(0, 1439);
    final time =
        '${(roundedMinute ~/ 60).toString().padLeft(2, '0')}:'
        '${(roundedMinute % 60).toString().padLeft(2, '0')}';
    _timeTag(canvas, plot, selectedX, time);
    _label(canvas, Offset(plot.left, 1), l10n.sun_label, color: AppColors.sun);
    _label(
      canvas,
      Offset(plot.left + 42, 1),
      l10n.moon_label,
      color: AppColors.moon,
    );
  }

  void _drawSkyBands(Canvas canvas, Rect plot, double Function(double) x) {
    if (samples.length < 2) return;
    var bandStart = samples.first.minuteOfDay.toDouble();
    Color? bandColor;
    final paint = Paint()..isAntiAlias = false;

    void drawBand(double endMinute) {
      final color = bandColor;
      if (color == null) return;
      canvas.drawRect(
        Rect.fromLTRB(x(bandStart), plot.top, x(endMinute), plot.bottom),
        paint..color = color,
      );
    }

    for (var i = 0; i < samples.length - 1; i++) {
      final sample = samples[i];
      final next = samples[i + 1];
      final altitude = (sample.sun.altitude + next.sun.altitude) / 2;
      final color = _skyColumnColor(altitude);
      if (bandColor == null) {
        bandColor = color;
        bandStart = sample.minuteOfDay.toDouble();
      } else if (color != bandColor) {
        drawBand(sample.minuteOfDay.toDouble());
        bandColor = color;
        bandStart = sample.minuteOfDay.toDouble();
      }
    }
    drawBand(samples.last.minuteOfDay.toDouble());
  }

  Color _skyColumnColor(double solarAltitude) {
    if (solarAltitude >= 0) {
      return _darkenedDialColor(_DaylightClockPainter._twilightColors[3], 0.42);
    }
    if (solarAltitude < -18) return Colors.black;
    if (solarAltitude < -12) {
      return _darkenedDialColor(_DaylightClockPainter._twilightColors[0]);
    }
    if (solarAltitude < -6) {
      return _darkenedDialColor(_DaylightClockPainter._twilightColors[1]);
    }
    return _darkenedDialColor(_DaylightClockPainter._twilightColors[2]);
  }

  Color _darkenedDialColor(Color color, [double amount = 0.5]) =>
      Color.lerp(Colors.black, color, amount)!;

  List<Offset> _curvePoints(
    Iterable<(double, double)> source,
    double selectedAltitude,
    double Function(double) x,
    double Function(double) y,
  ) {
    final values = source.toList();
    final index = values.indexWhere(
      (item) => (item.$1 - selectedMinute).abs() < 0.001,
    );
    final selected = (selectedMinute, selectedAltitude);
    if (index >= 0) {
      values[index] = selected;
    } else {
      values.add(selected);
      values.sort((a, b) => a.$1.compareTo(b.$1));
    }
    return values.map((item) => Offset(x(item.$1), y(item.$2))).toList();
  }

  void _curve(Canvas canvas, List<Offset> points, Color color, double width) {
    if (points.isEmpty) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  void _selectedPoint(Canvas canvas, Offset point, Color color) {
    canvas.drawCircle(point, 8, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawCircle(point, 4.5, Paint()..color = const Color(0xFF0A0D13));
    canvas.drawCircle(point, 3.1, Paint()..color = color);
  }

  void _valueTag(
    Canvas canvas,
    Rect plot,
    Offset anchor,
    String text,
    Color color,
    bool left,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    const horizontalPadding = 6.0;
    const verticalPadding = 3.0;
    final width = painter.width + horizontalPadding * 2;
    final height = painter.height + verticalPadding * 2;
    var leftValue = left ? anchor.dx - width - 9 : anchor.dx + 9;
    var topValue = anchor.dy - height / 2;
    leftValue = leftValue.clamp(plot.left + 2, plot.right - width - 2);
    topValue = topValue.clamp(plot.top + 2, plot.bottom - height - 2);
    final rect = Rect.fromLTWH(leftValue, topValue, width, height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(7)),
      Paint()..color = const Color(0xFF0A0D13).withValues(alpha: 0.94),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(7)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = color.withValues(alpha: 0.75),
    );
    painter.paint(
      canvas,
      Offset(leftValue + horizontalPadding, topValue + verticalPadding),
    );
  }

  void _timeTag(Canvas canvas, Rect plot, double selectedX, String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: primary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = (selectedX - painter.width / 2).clamp(
      plot.left,
      plot.right - painter.width,
    );
    painter.paint(canvas, Offset(dx, 4));
  }

  void _label(Canvas canvas, Offset offset, String text, {Color? color}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color ?? (dark ? Colors.white54 : AppColors.ink),
          fontSize: 10,
          fontWeight: color == null ? FontWeight.w400 : FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(_SkyAltitudePainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.selectedMinute != selectedMinute ||
      oldDelegate.selectedSun != selectedSun ||
      oldDelegate.selectedMoon != selectedMoon ||
      oldDelegate.dark != dark ||
      oldDelegate.primary != primary;
}

class DaylightMap extends StatelessWidget {
  const DaylightMap({
    super.key,
    required this.subsolar,
    required this.observer,
    required this.onPointSelected,
    this.selectedLatitude,
    this.selectedLongitude,
    this.eclipse,
  });

  final SubsolarPoint subsolar;
  final ObserverPlace observer;
  final void Function(double latitude, double longitude) onPointSelected;
  final double? selectedLatitude;
  final double? selectedLongitude;
  final EclipseMapState? eclipse;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 2,
      child: FutureBuilder<WorldMapGeometry>(
        future: WorldMapGeometry.load(),
        builder: (context, snapshot) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final latitude =
                      90 - details.localPosition.dy / size.height * 180;
                  final longitude =
                      details.localPosition.dx / size.width * 360 - 180;
                  onPointSelected(
                    latitude.clamp(-90, 90),
                    longitude.clamp(-180, 180),
                  );
                },
                child: CustomPaint(
                  painter: _DaylightMapPainter(
                    subsolar: subsolar,
                    observer: observer,
                    selectedLatitude: selectedLatitude,
                    selectedLongitude: selectedLongitude,
                    eclipse: eclipse,
                    geometry: snapshot.data,
                    dark: Theme.of(context).brightness == Brightness.dark,
                    l10n: context.l10n,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _DaylightMapPainter extends CustomPainter {
  const _DaylightMapPainter({
    required this.subsolar,
    required this.observer,
    required this.selectedLatitude,
    required this.selectedLongitude,
    required this.eclipse,
    required this.geometry,
    required this.dark,
    required this.l10n,
  });

  final SubsolarPoint subsolar;
  final ObserverPlace observer;
  final double? selectedLatitude;
  final double? selectedLongitude;
  final EclipseMapState? eclipse;
  final WorldMapGeometry? geometry;
  final bool dark;
  final GeneratedAppLocalizations l10n;

  static Size? _cachedLandSize;
  static WorldMapGeometry? _cachedGeometry;
  static Path? _cachedLandPath;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? const Color(0xFF020711) : const Color(0xFF172234),
    );
    for (var altitude = -18; altitude <= 87; altitude += 3) {
      final color = altitude < 0
          ? Color.lerp(
              const Color(0xFF13213A),
              const Color(0xFF9A6856),
              (altitude + 18) / 18,
            )!
          : Color.lerp(
              const Color(0xFF9A6856),
              const Color(0xFF72B9CD),
              math.sqrt(altitude / 90),
            )!;
      final band = _illuminationBand(size, altitude.toDouble());
      for (final shift in [-size.width, 0.0, size.width]) {
        canvas.save();
        canvas.clipRect(Offset.zero & size);
        canvas.translate(shift, 0);
        canvas.drawPath(band, Paint()..color = color);
        canvas.restore();
      }
    }

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 0.7;
    for (var lon = -180; lon <= 180; lon += 30) {
      final x = (lon + 180) / 360 * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var lat = -60; lat <= 60; lat += 30) {
      final y = (90 - lat) / 180 * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final eclipseState = eclipse;
    if (eclipseState != null) {
      _paintEclipse(canvas, size, eclipseState);
    }

    final landPath = _landPath(size);
    if (landPath != null) {
      canvas.drawPath(
        landPath,
        Paint()
          ..style = PaintingStyle.fill
          ..color = (dark ? Colors.white : AppColors.ink).withValues(
            alpha: 0.075,
          ),
      );
      canvas.drawPath(
        landPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.55
          ..color = Colors.white.withValues(alpha: dark ? 0.52 : 0.68),
      );
    }

    _marker(
      canvas,
      size,
      subsolar.latitude,
      subsolar.longitude,
      AppColors.sun,
      7,
    );
    _marker(
      canvas,
      size,
      observer.latitude,
      observer.longitude,
      AppColors.teal,
      5,
    );
    if (selectedLatitude != null && selectedLongitude != null) {
      _selectionMarker(canvas, size, selectedLatitude!, selectedLongitude!);
    }
  }

  void _paintEclipse(Canvas canvas, Size size, EclipseMapState state) {
    if (state.event.kind == EclipseKind.solar) {
      final cell = math.max(3.0, size.width / 240);
      final cellRectSize = cell + 0.7;
      final solarPaint = Paint();
      const baseLowColor = Color(0xFF6F7CCB);
      const baseHighColor = Color(0xFF02040A);

      for (var y = cell / 2; y < size.height; y += cell) {
        final latitude = 90 - y / size.height * 180;
        for (var x = cell / 2; x < size.width; x += cell) {
          final longitude = x / size.width * 360 - 180;
          if (!state.mayHaveSolarObscuration(latitude, longitude)) continue;

          final visibility = state.solarVisibility(latitude, longitude);
          if (visibility.obscuration < 0.002) continue;
          final strength = visibility.obscuration.clamp(0.0, 1.0);
          final color = Color.lerp(
            baseLowColor,
            baseHighColor,
            math.pow(strength, 0.55).toDouble(),
          )!;
          solarPaint.color = color.withValues(alpha: 0.18 + strength * 0.72);
          canvas.drawRect(
            Rect.fromLTWH(
              x - cellRectSize / 2,
              y - cellRectSize / 2,
              cellRectSize,
              cellRectSize,
            ),
            solarPaint,
          );
        }
      }
      final point = _mapPoint(
        size,
        state.shadowLatitude,
        state.shadowLongitude,
      );
      canvas.drawCircle(
        point,
        16,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.sun.withValues(alpha: 0.85),
      );
      canvas.drawCircle(point, 5, Paint()..color = const Color(0xFF080A10));
      _mapLabel(
        canvas,
        Offset(12, size.height - 30),
        '${l10n.moon_shadow_magnitude} ${state.instantMagnitude.toStringAsFixed(2)}',
        AppColors.sun,
      );
      return;
    }

    final cell = math.max(5.0, size.width / 150);
    final cellRectSize = cell + 0.7;
    final strength = state.instantMagnitude.clamp(0.12, 1.35);
    final lunarPaint = Paint();
    const lunarColor = Color(0xFF9D6DD7);
    final baseAlpha = 0.08 + 0.24 * strength;

    for (var y = cell / 2; y < size.height; y += cell) {
      final latitude = 90 - y / size.height * 180;
      for (var x = cell / 2; x < size.width; x += cell) {
        final longitude = x / size.width * 360 - 180;
        final altitude = state.lunarAltitude(latitude, longitude);
        if (altitude < -0.015) continue;
        final horizonFade = (math.sin(altitude) * 2.2).clamp(0.08, 1.0);
        lunarPaint.color = lunarColor.withValues(
          alpha: baseAlpha * horizonFade,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            x - cellRectSize / 2,
            y - cellRectSize / 2,
            cellRectSize,
            cellRectSize,
          ),
          lunarPaint,
        );
      }
    }
    _marker(
      canvas,
      size,
      state.subLunarLatitude,
      state.subLunarLongitude,
      const Color(0xFFC6A7F1),
      6,
    );
    _mapLabel(
      canvas,
      Offset(12, size.height - 30),
      '${l10n.lunar_eclipse_visible_hemisphere}  '
      'U ${state.instantUmbralMagnitude.toStringAsFixed(2)}  '
      'P ${state.instantPenumbralMagnitude.toStringAsFixed(2)}',
      const Color(0xFFD7BEFF),
    );
  }

  Offset _mapPoint(Size size, double latitude, double longitude) => Offset(
    (longitude + 180) / 360 * size.width,
    (90 - latitude) / 180 * size.height,
  );

  void _mapLabel(Canvas canvas, Offset point, String text, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final background = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        point.dx - 6,
        point.dy - 4,
        painter.width + 12,
        painter.height + 8,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(background, Paint()..color = const Color(0xB0121824));
    painter.paint(canvas, point);
  }

  Path _illuminationBand(Size size, double minimumAltitude) {
    final subLat = subsolar.latitude * math.pi / 180;
    final threshold = math.sin(minimumAltitude * math.pi / 180);
    final left = <Offset>[];
    final right = <Offset>[];
    for (var step = 0; step <= 180; step++) {
      final latitude = -90 + step.toDouble();
      final lat = latitude * math.pi / 180;
      final denominator = math.cos(lat) * math.cos(subLat);
      double halfWidth;
      if (denominator.abs() < 1e-10) {
        halfWidth = math.sin(lat) * math.sin(subLat) >= threshold ? 180 : 0;
      } else {
        final cosine =
            (threshold - math.sin(lat) * math.sin(subLat)) / denominator;
        if (cosine <= -1) {
          halfWidth = 180;
        } else if (cosine >= 1) {
          halfWidth = 0;
        } else {
          halfWidth = math.acos(cosine) * 180 / math.pi;
        }
      }
      final y = (90 - latitude) / 180 * size.height;
      left.add(
        Offset((subsolar.longitude - halfWidth + 180) / 360 * size.width, y),
      );
      right.add(
        Offset((subsolar.longitude + halfWidth + 180) / 360 * size.width, y),
      );
    }
    final path = Path()..moveTo(left.first.dx, left.first.dy);
    for (final point in left.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    for (final point in right.reversed) {
      path.lineTo(point.dx, point.dy);
    }
    return path..close();
  }

  Path? _landPath(Size size) {
    final source = geometry;
    if (source == null) return null;
    if (_cachedLandPath != null &&
        _cachedLandSize == size &&
        identical(_cachedGeometry, source)) {
      return _cachedLandPath;
    }
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final polygon in source.polygons) {
      for (final ring in polygon.rings) {
        if (ring.length < 3) continue;
        final first = ring.first;
        path.moveTo(
          (first.longitude + 180) / 360 * size.width,
          (90 - first.latitude) / 180 * size.height,
        );
        for (final point in ring.skip(1)) {
          path.lineTo(
            (point.longitude + 180) / 360 * size.width,
            (90 - point.latitude) / 180 * size.height,
          );
        }
        path.close();
      }
    }
    _cachedLandSize = size;
    _cachedGeometry = source;
    _cachedLandPath = path;
    return path;
  }

  void _marker(
    Canvas canvas,
    Size size,
    double latitude,
    double longitude,
    Color color,
    double radius,
  ) {
    final point = Offset(
      (longitude + 180) / 360 * size.width,
      (90 - latitude) / 180 * size.height,
    );
    canvas.drawCircle(
      point,
      radius * 2,
      Paint()..color = color.withValues(alpha: 0.2),
    );
    canvas.drawCircle(point, radius, Paint()..color = color);
  }

  void _selectionMarker(
    Canvas canvas,
    Size size,
    double latitude,
    double longitude,
  ) {
    final point = Offset(
      (longitude + 180) / 360 * size.width,
      (90 - latitude) / 180 * size.height,
    );
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(point, 8, paint);
    canvas.drawLine(
      point - const Offset(12, 0),
      point + const Offset(12, 0),
      paint,
    );
    canvas.drawLine(
      point - const Offset(0, 12),
      point + const Offset(0, 12),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DaylightMapPainter oldDelegate) =>
      oldDelegate.subsolar != subsolar ||
      oldDelegate.observer != observer ||
      oldDelegate.selectedLatitude != selectedLatitude ||
      oldDelegate.selectedLongitude != selectedLongitude ||
      oldDelegate.eclipse != eclipse ||
      oldDelegate.geometry != geometry ||
      oldDelegate.dark != dark;
}

class TimeScrubber extends StatelessWidget {
  const TimeScrubber({super.key, required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final hour = value.round() ~/ 60;
    final minute = value.round() % 60;
    return Row(
      children: [
        const Icon(Icons.schedule_rounded),
        const SizedBox(width: 8),
        Expanded(
          child: Slider(
            min: 0,
            max: 1439,
            divisions: 287,
            value: value.clamp(0, 1439),
            label:
                '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 55,
          child: Text(
            '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class PhaseGeometry extends StatelessWidget {
  const PhaseGeometry({
    super.key,
    required this.moon,
    required this.onPhaseChanged,
    this.height = 300,
  });

  final MoonState moon;
  final ValueChanged<double> onPhaseChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTapDown: (details) => _handle(details.localPosition, context.size),
      onHorizontalDragStart: (details) =>
          _handle(details.localPosition, context.size),
      onHorizontalDragUpdate: (details) =>
          _handle(details.localPosition, context.size),
      onVerticalDragStart: (details) =>
          _handle(details.localPosition, context.size),
      onVerticalDragUpdate: (details) =>
          _handle(details.localPosition, context.size),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, height);
            final center = size.center(Offset.zero);
            final radiusX = math.min(size.width * 0.31, size.height * 0.72);
            final radiusY = size.height * 0.29;
            final earthRadius = math.min(radiusY * 0.27, 25.0);
            final moonRadius = math.max(10.0, earthRadius * 0.44);
            final moonAngle = math.pi + moon.angle;
            final moonPoint =
                center +
                Offset(
                  math.cos(moonAngle) * radiusX,
                  math.sin(moonAngle) * radiusY,
                );
            final previewRadius = size.width < 480 ? 30.0 : 38.0;
            final previewCenter = Offset(
              size.width - previewRadius - 15,
              previewRadius + 17,
            );
            final dark = Theme.of(context).brightness == Brightness.dark;
            final l10n = context.l10n;
            return Semantics(
              label: context.l10n.moon_geometry_subtitle,
              slider: true,
              value: l10n.translateMoonPhase(moon.phase),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: _PhaseGeometryPainter(
                      moon: moon,
                      dark: dark,
                      l10n: l10n,
                    ),
                  ),
                  IgnorePointer(
                    child: Center(
                      child: _EarthTextureDisc(radius: earthRadius),
                    ),
                  ),
                  Positioned(
                    left: moonPoint.dx - moonRadius,
                    top: moonPoint.dy - moonRadius,
                    width: moonRadius * 2,
                    height: moonRadius * 2,
                    child: IgnorePointer(
                      child: MoonTextureDisc(phaseAngle: moon.angle),
                    ),
                  ),
                  Positioned(
                    left: previewCenter.dx - previewRadius,
                    top: previewCenter.dy - previewRadius,
                    width: previewRadius * 2,
                    height: previewRadius * 2,
                    child: IgnorePointer(
                      child: MoonTextureDisc(phaseAngle: moon.angle),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _handle(Offset point, Size? size) {
    if (size == null) return;
    final center = size.center(Offset.zero);
    final radiusX = math.min(size.width * 0.31, size.height * 0.72);
    final radiusY = size.height * 0.29;
    var angle = math.atan2(
      (point.dy - center.dy) / radiusY,
      (point.dx - center.dx) / radiusX,
    );
    var phase = angle - math.pi;
    phase %= math.pi * 2;
    if (phase < 0) phase += math.pi * 2;
    onPhaseChanged(phase);
  }
}

class _PhaseGeometryPainter extends CustomPainter {
  const _PhaseGeometryPainter({
    required this.moon,
    required this.dark,
    required this.l10n,
  });

  final MoonState moon;
  final bool dark;
  final GeneratedAppLocalizations l10n;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radiusX = math.min(size.width * 0.31, size.height * 0.72);
    final radiusY = size.height * 0.29;
    final earthRadius = math.min(radiusY * 0.27, 25.0);
    final orbit = Rect.fromCenter(
      center: center,
      width: radiusX * 2,
      height: radiusY * 2,
    );
    final moonAngle = math.pi + moon.angle;
    final moonPoint =
        center +
        Offset(math.cos(moonAngle) * radiusX, math.sin(moonAngle) * radiusY);
    final foreground = dark
        ? Colors.white.withValues(alpha: 0.84)
        : AppColors.ink;
    final structure = (dark ? Colors.white : AppColors.ink).withValues(
      alpha: 0.18,
    );

    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = structure;
    canvas.drawOval(orbit, orbitPaint);

    final sunPoint = Offset(math.max(18, center.dx - radiusX - 48), center.dy);
    final glowRect = Rect.fromCircle(center: sunPoint, radius: 42);
    canvas.drawCircle(
      sunPoint,
      42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.sun.withValues(alpha: 0.3),
            AppColors.sun.withValues(alpha: 0),
          ],
        ).createShader(glowRect),
    );
    canvas.drawCircle(sunPoint, 12, Paint()..color = AppColors.sun);

    canvas.drawLine(
      sunPoint,
      center,
      Paint()
        ..color = AppColors.sun.withValues(alpha: 0.3)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      center,
      moonPoint,
      Paint()
        ..color = AppColors.moon.withValues(alpha: 0.28)
        ..strokeWidth = 1,
    );

    final anglePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.teal.withValues(alpha: 0.72);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: earthRadius * 1.65),
      math.pi,
      moon.angle,
      false,
      anglePaint,
    );

    final referenceLabels = [
      (0.0, l10n.new_moon),
      (math.pi / 2, l10n.first_quarter),
      (math.pi, l10n.full_moon),
      (math.pi * 1.5, l10n.third_quarter),
    ];
    for (final item in referenceLabels) {
      final angle = math.pi + item.$1;
      final point =
          center + Offset(math.cos(angle) * radiusX, math.sin(angle) * radiusY);
      canvas.drawCircle(point, 2.2, Paint()..color = structure);
      final direction = (point - center) / (point - center).distance;
      _label(
        canvas,
        point + direction * 12,
        item.$2,
        foreground.withValues(alpha: 0.62),
        centered: true,
      );
    }

    final previewRadius = size.width < 480 ? 30.0 : 38.0;
    final previewCenter = Offset(
      size.width - previewRadius - 15,
      previewRadius + 17,
    );
    _label(
      canvas,
      center + Offset(0, earthRadius + 11),
      l10n.earth_label,
      foreground,
      centered: true,
    );
    _label(
      canvas,
      moonPoint + const Offset(0, 15),
      l10n.translateMoonPhase(moon.phase),
      AppColors.moon,
      centered: true,
    );
    _label(canvas, Offset(12, 12), l10n.sunlight_label, AppColors.sun);
    _label(
      canvas,
      Offset(12, 30),
      '${l10n.sun_moon_angle} ${(moon.angle * 180 / math.pi).toStringAsFixed(1)}°',
      foreground,
    );
    _label(
      canvas,
      previewCenter + Offset(0, previewRadius + 12),
      '${l10n.translateMoonPhase(moon.phase)}  ${(moon.illumination * 100).toStringAsFixed(1)}%',
      foreground,
      centered: true,
    );
  }

  void _label(
    Canvas canvas,
    Offset offset,
    String text,
    Color color, {
    bool centered = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      centered
          ? offset - Offset(painter.width / 2, painter.height / 2)
          : offset,
    );
  }

  @override
  bool shouldRepaint(_PhaseGeometryPainter oldDelegate) =>
      oldDelegate.moon != moon || oldDelegate.dark != dark;
}

class _EarthTextureDisc extends StatelessWidget {
  const _EarthTextureDisc({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final diameter = radius * 2;
    return SizedBox.square(
      dimension: diameter,
      child: ClipOval(
        clipBehavior: Clip.antiAliasWithSaveLayer,
        child: Transform.scale(
          scale: 1.34,
          child: Image.asset(
            'assets/earth/earth_apollo17_1024.jpg',
            fit: BoxFit.cover,
            cacheWidth: 160,
            filterQuality: FilterQuality.high,
            errorBuilder: (context, error, stackTrace) =>
                const ColoredBox(color: Color(0xFF265C72)),
          ),
        ),
      ),
    );
  }
}
