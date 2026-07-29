import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/calendar_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../core/location_service.dart';
import 'app_theme.dart';

String displayYear(int year) => year > 0 ? '$year' : '${1 - year} BC';

String displayDate(AstroDateTime value) =>
    '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String shortTime(AstroDateTime? value) =>
    value == null ? '—' : value.toTimeString().substring(0, 5);

String durationText(Duration? value) {
  if (value == null) return '—';
  final hours = value.inMinutes ~/ 60;
  final minutes = value.inMinutes % 60;
  return '${hours}h ${minutes}m';
}

class ObservationHeader extends StatelessWidget {
  const ObservationHeader({
    super.key,
    required this.data,
    required this.controller,
    this.showLocation = true,
  });

  final DaySnapshot data;
  final AppController controller;
  final bool showLocation;

  @override
  Widget build(BuildContext context) {
    final termName = context.l10n.translateSolarTerm(
      SolarTerm.fromSourceName(data.currentTerm?.name ?? data.nextTerm?.name),
    );
    final lunar = '${context.l10n.formatLunarDate(data.lunar)} · $termName';
    final place = controller.place;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.32),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              lunar,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (showLocation) ...[
            Container(
              width: 1,
              height: 18,
              margin: const EdgeInsets.symmetric(horizontal: 9),
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.45),
            ),
            const Icon(Icons.location_on_outlined, size: 16),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${place.name} · ${_coordinate(place.latitude, 'N', 'S')} '
                '${_coordinate(place.longitude, 'E', 'W')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            _LocationButton(controller: controller),
          ],
        ],
      ),
    );
  }
}

String _coordinate(double value, String positive, String negative) =>
    '${value.abs().toStringAsFixed(2)}°${value >= 0 ? positive : negative}';

class _LocationButton extends StatelessWidget {
  const _LocationButton({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final loading = controller.locationState == LocationRequestState.checking;
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: loading ? context.l10n.locating : context.l10n.use_gps,
      onPressed: loading
          ? null
          : () async {
              await controller.locate();
              if (!context.mounted) return;
              final message = controller.locationMessage;
              if (message == null) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(context.l10n.localizeNotice(message)),
                    action:
                        controller.locationState ==
                                LocationRequestState.serviceDisabled ||
                            controller.locationState ==
                                LocationRequestState.deniedForever
                        ? SnackBarAction(
                            label: context.l10n.system_settings,
                            onPressed: controller.openLocationSettings,
                          )
                        : null,
                  ),
                );
            },
      icon: loading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.my_location_rounded, size: 19),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailingWidget = trailing;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (trailingWidget != null && constraints.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 11,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(title, style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 8),
              trailingWidget,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow.toUpperCase(),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 11,
                      letterSpacing: 2.4,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(title, style: Theme.of(context).textTheme.headlineLarge),
                ],
              ),
            ),
            ?trailingWidget,
          ],
        );
      },
    );
  }
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    this.tint,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(value, style: Theme.of(context).textTheme.titleMedium),
                if (detail != null)
                  Text(
                    detail!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PrecisionBanner extends StatelessWidget {
  const PrecisionBanner({
    super.key,
    required this.precision,
    this.compact = false,
  });

  final PrecisionEstimate precision;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final warning = precision.shouldWarn;
    final l10n = context.l10n;
    final color = warning
        ? AppColors.warning
        : Theme.of(context).colorScheme.primary;
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            warning ? Icons.warning_amber_rounded : Icons.verified_outlined,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.translatePrecisionLabel(precision),
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                if (!compact) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.translatePrecisionDetail(precision),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MoonDisc extends StatelessWidget {
  const MoonDisc({super.key, required this.phaseAngle, this.size = 96});

  final double phaseAngle;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MoonDiscPainter(
        phaseAngle: phaseAngle,
        light: AppColors.moon,
        dark: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF173044)
            : const Color(0xFFCBD2D3),
      ),
    );
  }
}

class _MoonDiscPainter extends CustomPainter {
  const _MoonDiscPainter({
    required this.phaseAngle,
    required this.light,
    required this.dark,
  });

  final double phaseAngle;
  final Color light;
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.shortestSide / 2;
    canvas.drawCircle(center, radius, Paint()..color = dark);
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    final litFraction = (1 - math.cos(phaseAngle)) / 2;
    final waxing = phaseAngle <= math.pi;
    final width = radius * 2 * litFraction;
    final lightRect = waxing
        ? Rect.fromLTWH(size.width - width, 0, width, size.height)
        : Rect.fromLTWH(0, 0, width, size.height);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(lightRect.center.dx, center.dy),
        width: math.max(width * 2, 0.1),
        height: size.height,
      ),
      Paint()..color = light,
    );
    canvas.restore();
    canvas.drawCircle(
      center,
      radius - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.24),
    );
  }

  @override
  bool shouldRepaint(_MoonDiscPainter oldDelegate) =>
      oldDelegate.phaseAngle != phaseAngle ||
      oldDelegate.light != light ||
      oldDelegate.dark != dark;
}

class SolarArc extends StatelessWidget {
  const SolarArc({
    super.key,
    required this.sunrise,
    required this.sunset,
    required this.current,
  });

  final AstroDateTime? sunrise;
  final AstroDateTime? sunset;
  final AstroDateTime current;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SolarArcPainter(
        sunrise: sunrise,
        sunset: sunset,
        current: current,
        color: Theme.of(context).colorScheme.outline,
      ),
      child: const SizedBox(height: 126, width: double.infinity),
    );
  }
}

class _SolarArcPainter extends CustomPainter {
  const _SolarArcPainter({
    required this.sunrise,
    required this.sunset,
    required this.current,
    required this.color,
  });

  final AstroDateTime? sunrise;
  final AstroDateTime? sunset;
  final AstroDateTime current;
  final Color color;

  double _hours(AstroDateTime value) =>
      value.hour + value.minute / 60 + value.second / 3600;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = size.height - 22;
    final left = 18.0;
    final right = size.width - 18;
    canvas.drawLine(
      Offset(left, baseline),
      Offset(right, baseline),
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );
    if (sunrise == null || sunset == null) return;
    final rise = _hours(sunrise!);
    final set = _hours(sunset!);
    final now = _hours(current);
    final progress = ((now - rise) / (set - rise)).clamp(0.0, 1.0);
    final path = Path()
      ..moveTo(left, baseline)
      ..quadraticBezierTo(size.width / 2, 6, right, baseline);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = const LinearGradient(
          colors: [AppColors.warning, AppColors.sun, AppColors.warning],
        ).createShader(Offset.zero & size),
    );
    final metric = path.computeMetrics().first;
    final tangent = metric.getTangentForOffset(metric.length * progress);
    if (tangent != null) {
      canvas.drawCircle(
        tangent.position,
        13,
        Paint()..color = AppColors.sun.withValues(alpha: 0.16),
      );
      canvas.drawCircle(tangent.position, 6, Paint()..color = AppColors.sun);
    }
  }

  @override
  bool shouldRepaint(_SolarArcPainter oldDelegate) =>
      oldDelegate.current != current ||
      oldDelegate.sunrise != sunrise ||
      oldDelegate.sunset != sunset ||
      oldDelegate.color != color;
}
