import 'package:flutter/material.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/i18n/app_localizations.dart';
import '../ui/app_theme.dart';
import '../ui/common_widgets.dart';
import '../ui/v2_visualizations.dart';
import 'ar_observation_page.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final data = controller.snapshot;
    final upcomingSun = controller.upcomingSolarEvents;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final observationHeader = ObservationHeader(
      data: data,
      controller: controller,
    );
    final arButton = FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      onPressed: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ArObservationPage(controller: controller),
        ),
      ),
      icon: const Icon(Icons.center_focus_strong_rounded),
      label: Text(context.l10n.ar_observation),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 12, 12, wide ? 28 : 12, 24),
      children: [
        if (wide)
          Row(
            children: [
              Expanded(child: observationHeader),
              const SizedBox(width: 8),
              arButton,
            ],
          )
        else ...[
          observationHeader,
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(width: 160, child: arButton),
          ),
        ],
        if (data.precision.shouldWarn) ...[
          const SizedBox(height: 8),
          PrecisionBanner(precision: data.precision, compact: true),
        ],
        const SizedBox(height: 10),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.all(wide ? 18 : 10),
                child: DaylightClock(
                  data: data,
                  realtime: controller.realtime,
                  expected: controller.expected,
                  isRealtime: controller.isRealtime,
                  onTimeChanged: controller.setMinuteOfDay,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AltitudeBorderPainter(
                      sunAltitude: data.sunPosition.altitude,
                      moonAltitude: data.moonPosition.altitude,
                      sunLabel: context.l10n.sun_short_label,
                      moonLabel: context.l10n.moon_short_label,
                      altitudeLabel: context.l10n.altitude_angle_label,
                      sunAzimuthLabel:
                          '${context.l10n.translateDirection(data.sunPosition.direction)}'
                          '${data.sunPosition.azimuth.toStringAsFixed(0)}°',
                      moonAzimuthLabel:
                          '${context.l10n.translateDirection(data.moonPosition.direction)}'
                          '${data.moonPosition.azimuth.toStringAsFixed(0)}°',
                      dark: Theme.of(context).brightness == Brightness.dark,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _TimeDistances(
          sunrise: upcomingSun.sunrise,
          sunset: upcomingSun.sunset,
          realtime: controller.realtime,
          expected: controller.expected,
        ),
      ],
    );
  }
}

class _TimeDistances extends StatelessWidget {
  const _TimeDistances({
    required this.sunrise,
    required this.sunset,
    required this.realtime,
    required this.expected,
  });

  final AstroDateTime? sunrise;
  final AstroDateTime? sunset;
  final AstroDateTime realtime;
  final AstroDateTime expected;

  @override
  Widget build(BuildContext context) {
    final showSunset =
        sunset != null && (sunrise == null || sunset!.isBefore(sunrise!));
    final solarEvent = showSunset ? sunset : sunrise;
    final showExpected = !_isSameMinute(expected, realtime);
    return Row(
      children: [
        Expanded(
          child: _TimeDistanceTile(
            icon: showSunset
                ? Icons.wb_twilight_outlined
                : Icons.wb_sunny_outlined,
            label: showSunset ? context.l10n.sunset : context.l10n.sunrise,
            targetTime: solarEvent == null ? null : _shortTime(solarEvent),
            difference: solarEvent?.difference(realtime),
            pastAware: false,
            iconColor: AppColors.sun,
          ),
        ),
        if (showExpected) ...[
          const SizedBox(width: 8),
          Expanded(
            child: _TimeDistanceTile(
              icon: Icons.auto_awesome_motion_outlined,
              label: context.l10n.mode_expected,
              targetTime: _shortTime(expected),
              difference: expected.difference(realtime),
              pastAware: true,
            ),
          ),
        ],
      ],
    );
  }

  bool _isSameMinute(AstroDateTime first, AstroDateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day &&
      first.hour == second.hour &&
      first.minute == second.minute;

  String _shortTime(AstroDateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

class _TimeDistanceTile extends StatelessWidget {
  const _TimeDistanceTile({
    required this.icon,
    required this.label,
    required this.targetTime,
    required this.difference,
    required this.pastAware,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final String? targetTime;
  final Duration? difference;
  final bool pastAware;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final value = difference;
    final distance = value == null
        ? '—'
        : '${pastAware && value.isNegative ? context.l10n.time_passed : context.l10n.time_remaining} '
              '${context.l10n.formatDuration(value.abs())}';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor ?? colors.primary),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    targetTime == null ? label : '$label · $targetTime',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    distance,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AltitudeBorderPainter extends CustomPainter {
  const _AltitudeBorderPainter({
    required this.sunAltitude,
    required this.moonAltitude,
    required this.sunLabel,
    required this.moonLabel,
    required this.altitudeLabel,
    required this.sunAzimuthLabel,
    required this.moonAzimuthLabel,
    required this.dark,
  });

  final double sunAltitude;
  final double moonAltitude;
  final String sunLabel;
  final String moonLabel;
  final String altitudeLabel;
  final String sunAzimuthLabel;
  final String moonAzimuthLabel;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const edgeInset = 3.0;
    final top = size.height >= 80 ? 20.0 : 8.0;
    final bottom = size.height - top;
    _paintIndicator(
      canvas,
      x: edgeInset,
      top: top,
      bottom: bottom,
      altitude: sunAltitude,
      label: sunLabel,
      azimuthLabel: sunAzimuthLabel,
      color: AppColors.sun,
      inwardRight: true,
    );
    _paintIndicator(
      canvas,
      x: size.width - edgeInset,
      top: top,
      bottom: bottom,
      altitude: moonAltitude,
      label: moonLabel,
      azimuthLabel: moonAzimuthLabel,
      color: AppColors.moon,
      inwardRight: false,
    );
  }

  void _paintIndicator(
    Canvas canvas, {
    required double x,
    required double top,
    required double bottom,
    required double altitude,
    required String label,
    required String azimuthLabel,
    required Color color,
    required bool inwardRight,
  }) {
    final horizon = (top + bottom) / 2;
    final foreground = dark ? Colors.white : AppColors.ink;
    double yForAltitude(double value) =>
        bottom - ((value.clamp(-90.0, 90.0) + 90) / 180) * (bottom - top);

    // Each body owns an independent three-color ruler: the positive range
    // already travelled is bright, the remaining positive range is pale, and
    // the entire negative range is dark.
    final currentAltitude = altitude.clamp(-90.0, 90.0);
    final paleColor = Color.lerp(
      color,
      dark ? Colors.white : foreground,
      dark ? 0.34 : 0.20,
    )!;
    final darkColor = Color.lerp(color, AppColors.ink, 0.76)!;
    final bands = currentAltitude >= 0
        ? <({double high, double low, Color color, double alpha})>[
            (high: 90, low: currentAltitude, color: paleColor, alpha: 0.34),
            (high: currentAltitude, low: 0, color: color, alpha: 0.92),
            (high: 0, low: -90, color: darkColor, alpha: dark ? 0.42 : 0.32),
          ]
        : <({double high, double low, Color color, double alpha})>[
            (high: 90, low: 0, color: paleColor, alpha: 0.34),
            (high: 0, low: -90, color: darkColor, alpha: dark ? 0.42 : 0.32),
          ];
    for (final band in bands) {
      canvas.drawLine(
        Offset(x, yForAltitude(band.high)),
        Offset(x, yForAltitude(band.low)),
        Paint()
          ..color = band.color.withValues(alpha: band.alpha)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.butt,
      );
    }

    canvas.drawLine(
      Offset(x - 3, horizon),
      Offset(x + 3, horizon),
      Paint()
        ..color = foreground.withValues(alpha: 0.54)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );

    final markerY = yForAltitude(altitude);
    final markerColor = color.withValues(alpha: altitude >= 0 ? 1 : 0.92);
    final markerCenter = Offset(x, markerY);
    canvas.drawCircle(
      markerCenter,
      5,
      Paint()
        ..color = (dark ? AppColors.ink : Colors.white).withValues(alpha: 0.9),
    );
    canvas.drawCircle(markerCenter, 3.4, Paint()..color = markerColor);

    final altitudeText =
        '${altitude >= 0 ? '+' : ''}${altitude.toStringAsFixed(0)}°';
    final title = _text(
      '$label · $altitudeLabel\n$altitudeText',
      color,
      10,
      FontWeight.w700,
      textAlign: inwardRight ? TextAlign.left : TextAlign.right,
    );
    title.paint(
      canvas,
      Offset(inwardRight ? x + 9 : x - title.width - 9, top + 3),
    );
    final azimuth = _text(azimuthLabel, color, 10, FontWeight.w700);
    azimuth.paint(
      canvas,
      Offset(
        inwardRight ? x + 9 : x - azimuth.width - 9,
        bottom - azimuth.height - 3,
      ),
    );
  }

  TextPainter _text(
    String text,
    Color color,
    double fontSize,
    FontWeight fontWeight, {
    TextAlign textAlign = TextAlign.left,
  }) => TextPainter(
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

  @override
  bool shouldRepaint(_AltitudeBorderPainter oldDelegate) =>
      oldDelegate.sunAltitude != sunAltitude ||
      oldDelegate.moonAltitude != moonAltitude ||
      oldDelegate.sunLabel != sunLabel ||
      oldDelegate.moonLabel != moonLabel ||
      oldDelegate.altitudeLabel != altitudeLabel ||
      oldDelegate.sunAzimuthLabel != sunAzimuthLabel ||
      oldDelegate.moonAzimuthLabel != moonAzimuthLabel ||
      oldDelegate.dark != dark;
}
