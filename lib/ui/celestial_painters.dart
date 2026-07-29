import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/i18n/app_localizations.dart';
import 'app_theme.dart';

class OrbitScene extends StatelessWidget {
  const OrbitScene({
    super.key,
    required this.dayOfYear,
    required this.lunarAngle,
    required this.rotation,
  });

  final double dayOfYear;
  final double lunarAngle;
  final double rotation;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OrbitPainter(
        dayOfYear: dayOfYear,
        lunarAngle: lunarAngle,
        rotation: rotation,
        dark: Theme.of(context).brightness == Brightness.dark,
        l10n: context.l10n,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({
    required this.dayOfYear,
    required this.lunarAngle,
    required this.rotation,
    required this.dark,
    required this.l10n,
  });

  final double dayOfYear;
  final double lunarAngle;
  final double rotation;
  final bool dark;
  final GeneratedAppLocalizations l10n;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final shortest = size.shortestSide;
    final orbitRadius = shortest * 0.34;
    final earthAngle = dayOfYear * 2 * math.pi - math.pi / 2;
    final earth =
        center +
        Offset(math.cos(earthAngle), math.sin(earthAngle)) * orbitRadius;
    final moonOrbit = shortest * 0.075;
    final moon =
        earth +
        Offset(
              math.cos(lunarAngle + rotation),
              math.sin(lunarAngle + rotation),
            ) *
            moonOrbit;

    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = (dark ? Colors.white : AppColors.ink).withValues(alpha: 0.18);
    canvas.drawCircle(center, orbitRadius, orbitPaint);
    canvas.drawCircle(earth, moonOrbit, orbitPaint);

    for (var i = 0; i < 80; i++) {
      final seed = (i * 97) % 1000 / 1000;
      final angle = seed * math.pi * 2;
      final distance = shortest * (0.18 + ((i * 37) % 70) / 100);
      final p = center + Offset(math.cos(angle), math.sin(angle)) * distance;
      if ((p - center).distance < orbitRadius * 0.8) continue;
      canvas.drawCircle(
        p,
        i % 7 == 0 ? 1.2 : 0.65,
        Paint()..color = Colors.white.withValues(alpha: dark ? 0.36 : 0.18),
      );
    }

    final sunRadius = shortest * 0.095;
    canvas.drawCircle(
      center,
      sunRadius * 1.6,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                AppColors.sun.withValues(alpha: 0.3),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(center: center, radius: sunRadius * 1.6),
            ),
    );
    canvas.drawCircle(center, sunRadius, Paint()..color = AppColors.sun);

    final earthRadius = shortest * 0.035;
    canvas.drawCircle(
      earth,
      earthRadius,
      Paint()..color = const Color(0xFF267B91),
    );
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: earth, radius: earthRadius)),
    );
    canvas.drawCircle(
      earth + Offset(earthRadius * 0.45, 0),
      earthRadius,
      Paint()..color = const Color(0xFF06131F).withValues(alpha: 0.72),
    );
    canvas.restore();
    canvas.drawCircle(moon, shortest * 0.012, Paint()..color = AppColors.moon);

    _label(canvas, center + Offset(0, sunRadius + 18), l10n.sun_label, dark);
    _label(canvas, earth + Offset(0, earthRadius + 15), l10n.earth_label, dark);
    _label(canvas, moon + const Offset(0, 12), l10n.moon_label, dark);
  }

  void _label(Canvas canvas, Offset center, String text, bool dark) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: dark ? Colors.white70 : AppColors.ink,
          fontSize: 10,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - Offset(painter.width / 2, 0));
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) =>
      oldDelegate.dayOfYear != dayOfYear ||
      oldDelegate.lunarAngle != lunarAngle ||
      oldDelegate.rotation != rotation ||
      oldDelegate.l10n != l10n ||
      oldDelegate.dark != dark;
}

class EarthScene extends StatelessWidget {
  const EarthScene({
    super.key,
    required this.solarHour,
    required this.latitude,
    required this.longitude,
  });

  final double solarHour;
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _EarthPainter(
        solarHour: solarHour,
        latitude: latitude,
        longitude: longitude,
        dark: Theme.of(context).brightness == Brightness.dark,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _EarthPainter extends CustomPainter {
  const _EarthPainter({
    required this.solarHour,
    required this.latitude,
    required this.longitude,
    required this.dark,
  });

  final double solarHour;
  final double latitude;
  final double longitude;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.39;
    final globe = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius * 1.18,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.teal.withValues(alpha: 0.16), Colors.transparent],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.18)),
    );
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF0F7690));
    canvas.save();
    canvas.clipPath(Path()..addOval(globe));

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.18);
    for (var i = -2; i <= 2; i++) {
      final y = center.dy + i * radius / 3;
      final half = math.sqrt(
        math.max(0, radius * radius - math.pow(y - center.dy, 2)),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, y),
          width: half * 2,
          height: radius * 0.12,
        ),
        grid,
      );
    }
    for (var i = -2; i <= 2; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2 * (1 - i.abs() * 0.1),
          height: radius * 2,
        ),
        grid,
      );
    }

    final shift = math.cos((solarHour - 12) / 24 * 2 * math.pi) * radius;
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(shift, 0),
        width: radius * 2.1,
        height: radius * 2.3,
      ),
      Paint()..color = const Color(0xFF020812).withValues(alpha: 0.72),
    );
    canvas.restore();

    final marker =
        center +
        Offset(longitude / 180 * radius, -latitude / 90 * radius * 0.72);
    canvas.drawCircle(
      marker,
      8,
      Paint()..color = AppColors.sun.withValues(alpha: 0.24),
    );
    canvas.drawCircle(marker, 3.5, Paint()..color = AppColors.sun);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(_EarthPainter oldDelegate) =>
      oldDelegate.solarHour != solarHour ||
      oldDelegate.latitude != latitude ||
      oldDelegate.longitude != longitude ||
      oldDelegate.dark != dark;
}
