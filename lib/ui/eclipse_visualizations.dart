import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/eclipse_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../core/world_map_geometry.dart';
import 'app_theme.dart';

class SolarBesselOverview extends StatefulWidget {
  const SolarBesselOverview({super.key, required this.event});

  final EclipseEvent event;

  @override
  State<SolarBesselOverview> createState() => _SolarBesselOverviewState();
}

class _SolarBesselOverviewState extends State<SolarBesselOverview> {
  bool _eclipticCoordinates = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text(context.l10n.besselian_equatorial),
            ),
            ButtonSegment(
              value: true,
              label: Text(context.l10n.besselian_ecliptic),
            ),
          ],
          selected: {_eclipticCoordinates},
          onSelectionChanged: (value) {
            setState(() => _eclipticCoordinates = value.first);
          },
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final diagram = _Panel(
              title: context.l10n.besselian_diagram_title,
              subtitle:
                  '${_eclipticCoordinates ? context.l10n.besselian_ecliptic : context.l10n.besselian_equatorial} R⊕',
              child: SizedBox(
                height: 420,
                child: CustomPaint(
                  painter: _BesselPlanePainter(
                    events: [widget.event],
                    selected: widget.event,
                    eclipticCoordinates: _eclipticCoordinates,
                    dark: Theme.of(context).brightness == Brightness.dark,
                    l10n: context.l10n,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            );
            final features = _CenterFeatures(event: widget.event);
            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 11, child: diagram),
                  const SizedBox(width: 14),
                  Expanded(flex: 9, child: features),
                ],
              );
            }
            return Column(
              children: [diagram, const SizedBox(height: 14), features],
            );
          },
        ),
      ],
    );
  }
}

class SolarSurfaceLimits extends StatelessWidget {
  const SolarSurfaceLimits({super.key, required this.event});

  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 620,
      child: _EclipseBoundaryProjection(event: event),
    );
  }
}

class SolarEclipseDataDetails extends StatelessWidget {
  const SolarEclipseDataDetails({super.key, required this.event});

  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _TypeCode(code: event.typeCode, large: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.translateEclipseEvent(event),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'JDE ${event.maximumJde.toStringAsFixed(6)} · '
                    '${context.l10n.syzygy_jde_prefix} '
                    '${event.conjunctionJde.toStringAsFixed(6)}',
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final features = _CenterFeatures(event: event);
            final contacts = _ContactTable(event: event);
            if (constraints.maxWidth >= 980) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: features),
                  const SizedBox(width: 14),
                  Expanded(flex: 6, child: contacts),
                ],
              );
            }
            return Column(
              children: [features, const SizedBox(height: 14), contacts],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          context.l10n.type_codes_explanation,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class SolarEclipseBoundaryOverlay extends StatefulWidget {
  const SolarEclipseBoundaryOverlay({super.key, required this.event});

  final EclipseEvent event;

  @override
  State<SolarEclipseBoundaryOverlay> createState() =>
      _SolarEclipseBoundaryOverlayState();
}

class _SolarEclipseBoundaryOverlayState
    extends State<SolarEclipseBoundaryOverlay> {
  late Future<_BoundaryProjectionData> _future;

  @override
  void initState() {
    super.initState();
    _future = _computeBoundaryProjection(widget.event);
  }

  @override
  void didUpdateWidget(covariant SolarEclipseBoundaryOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.event != widget.event) {
      _future = _computeBoundaryProjection(widget.event);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: FutureBuilder<_BoundaryProjectionData>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.expand();
          return CustomPaint(
            painter: _BoundaryOverlayPainter(data: snapshot.data!),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class LunarEclipseBoundaryOverlay extends StatefulWidget {
  const LunarEclipseBoundaryOverlay({
    super.key,
    required this.event,
    this.showLabels = true,
  });

  final EclipseEvent event;
  final bool showLabels;

  @override
  State<LunarEclipseBoundaryOverlay> createState() =>
      _LunarEclipseBoundaryOverlayState();
}

class _LunarEclipseBoundaryOverlayState
    extends State<LunarEclipseBoundaryOverlay> {
  late _LunarBoundaryData _data;

  @override
  void initState() {
    super.initState();
    _data = _computeLunarBoundaryData(widget.event);
  }

  @override
  void didUpdateWidget(covariant LunarEclipseBoundaryOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.event != widget.event) {
      _data = _computeLunarBoundaryData(widget.event);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _LunarBoundaryPainter(
          data: _data,
          showLabels: widget.showLabels,
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _LunarBoundaryData {
  const _LunarBoundaryData({required this.track, required this.contacts});

  final List<Offset> track;
  final List<({EclipseContact contact, Offset center, List<Offset> boundary})>
  contacts;
}

_LunarBoundaryData _computeLunarBoundaryData(EclipseEvent event) {
  const engine = EclipseEngine();
  final track = <Offset>[];
  for (var index = 0; index <= 180; index++) {
    final jdUt =
        event.startJdUt + (event.endJdUt - event.startJdUt) * index / 180;
    final state = engine.mapStateAtJdUt(event, jdUt);
    if (state != null) {
      track.add(Offset(state.subLunarLongitude, state.subLunarLatitude));
    }
  }
  final contacts =
      <({EclipseContact contact, Offset center, List<Offset> boundary})>[];
  for (final contact in event.contacts) {
    final state = engine.mapStateAtJdUt(event, contact.jdUt);
    if (state == null) continue;
    final center = Offset(state.subLunarLongitude, state.subLunarLatitude);
    contacts.add((
      contact: contact,
      center: center,
      boundary: _greatCircle(center.dy, center.dx, 90),
    ));
  }
  return _LunarBoundaryData(track: track, contacts: contacts);
}

List<Offset> _greatCircle(
  double centerLatitude,
  double centerLongitude,
  double radiusDegrees,
) {
  final centerLat = centerLatitude * math.pi / 180;
  final centerLon = centerLongitude * math.pi / 180;
  final radius = radiusDegrees * math.pi / 180;
  return [
    for (var step = 0; step <= 180; step++)
      (() {
        final bearing = step / 180 * math.pi * 2;
        final latitude = math.asin(
          math.sin(centerLat) * math.cos(radius) +
              math.cos(centerLat) * math.sin(radius) * math.cos(bearing),
        );
        var longitude =
            centerLon +
            math.atan2(
              math.sin(bearing) * math.sin(radius) * math.cos(centerLat),
              math.cos(radius) - math.sin(centerLat) * math.sin(latitude),
            );
        longitude = (longitude + math.pi) % (math.pi * 2) - math.pi;
        return Offset(longitude * 180 / math.pi, latitude * 180 / math.pi);
      })(),
  ];
}

Color _lunarContactColor(String code) {
  if (code == 'MAX') return const Color(0xFFFFD166);
  if (code.startsWith('U2') || code.startsWith('U3')) {
    return const Color(0xFFFF6B57);
  }
  if (code.startsWith('U')) return const Color(0xFFE58A67);
  return const Color(0xFFB99BDA);
}

class _LunarBoundaryPainter extends CustomPainter {
  const _LunarBoundaryPainter({
    required this.data,
    required this.showLabels,
    required this.dark,
  });

  final _LunarBoundaryData data;
  final bool showLabels;
  final bool dark;

  Offset _project(Size size, Offset coordinate) => Offset(
    (coordinate.dx + 180) / 360 * size.width,
    (90 - coordinate.dy) / 180 * size.height,
  );

  void _drawPolyline(
    Canvas canvas,
    Size size,
    List<Offset> coordinates,
    Paint paint,
  ) {
    for (var index = 1; index < coordinates.length; index++) {
      final first = _project(size, coordinates[index - 1]);
      final second = _project(size, coordinates[index]);
      if ((first.dx - second.dx).abs() > size.width * 0.45) continue;
      canvas.drawLine(first, second, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final item in data.contacts) {
      final color = _lunarContactColor(item.contact.code);
      _drawPolyline(
        canvas,
        size,
        item.boundary,
        Paint()
          ..color = color.withValues(
            alpha: item.contact.code == 'MAX' ? 0.92 : 0.66,
          )
          ..strokeWidth = item.contact.code == 'MAX' ? 2.0 : 1.15
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true,
      );
    }
    _drawPolyline(
      canvas,
      size,
      data.track,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.96)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );
    for (final item in data.contacts) {
      final point = _project(size, item.center);
      final color = _lunarContactColor(item.contact.code);
      canvas.drawCircle(
        point,
        item.contact.code == 'MAX' ? 4.5 : 3,
        Paint()..color = color,
      );
      if (showLabels) {
        final painter = TextPainter(
          text: TextSpan(
            text: item.contact.code,
            style: TextStyle(
              color: dark ? Colors.white : const Color(0xFF10212C),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              shadows: dark
                  ? const [Shadow(color: Colors.black, blurRadius: 4)]
                  : null,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, point + const Offset(5, -15));
      }
    }
  }

  @override
  bool shouldRepaint(_LunarBoundaryPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.showLabels != showLabels ||
      oldDelegate.dark != dark;
}

class SolarEclipseAnalysis extends StatefulWidget {
  const SolarEclipseAnalysis({super.key, required this.event});

  final EclipseEvent event;

  @override
  State<SolarEclipseAnalysis> createState() => _SolarEclipseAnalysisState();
}

class _SolarEclipseAnalysisState extends State<SolarEclipseAnalysis> {
  bool _eclipticCoordinates = false;
  int _analysisView = 0;

  @override
  Widget build(BuildContext context) {
    return _EclipseDetail(
      event: widget.event,
      eclipticCoordinates: _eclipticCoordinates,
      analysisView: _analysisView,
      onCoordinateChanged: (value) {
        setState(() => _eclipticCoordinates = value);
      },
      onAnalysisViewChanged: (value) {
        setState(() => _analysisView = value);
      },
    );
  }
}

class SolarEclipseWorkbench extends StatefulWidget {
  const SolarEclipseWorkbench({
    super.key,
    required this.event,
    required this.timezone,
    required this.onEventSelected,
  });

  final EclipseEvent event;
  final double timezone;
  final ValueChanged<EclipseEvent> onEventSelected;

  @override
  State<SolarEclipseWorkbench> createState() => _SolarEclipseWorkbenchState();
}

class _SolarEclipseWorkbenchState extends State<SolarEclipseWorkbench> {
  static const _engine = EclipseEngine();

  late final TextEditingController _yearController;
  late final TextEditingController _monthController;
  late final TextEditingController _countController;
  late EclipseEvent _selected;
  List<EclipseEvent> _results = const [];
  bool _searching = false;
  String? _searchError;
  bool _eclipticCoordinates = false;
  int _analysisView = 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.event;
    final date = widget.event.localMaximum(widget.timezone);
    _yearController = TextEditingController(text: date.year.toString());
    _monthController = TextEditingController(text: date.month.toString());
    _countController = TextEditingController(text: '200');
    _results = [widget.event];
  }

  @override
  void didUpdateWidget(covariant SolarEclipseWorkbench oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.event != widget.event &&
        !_results.any((item) => item == widget.event)) {
      _selected = widget.event;
      _results = [widget.event, ..._results];
    }
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _countController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final year = int.tryParse(_yearController.text.trim());
    final month = int.tryParse(_monthController.text.trim());
    final count = int.tryParse(_countController.text.trim());
    if (year == null ||
        year < -4712 ||
        year > 9999 ||
        month == null ||
        month < 1 ||
        month > 12 ||
        count == null ||
        count < 1 ||
        count > 1200) {
      setState(() {
        _searchError = context.l10n.error_search_range;
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    final result = await _engine.searchSolarEclipsesParallel(
      AstroDateTime(year, month, 1),
      count,
      timezone: widget.timezone,
    );
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = result;
      if (result.isNotEmpty) _selected = result.first;
      if (result.isEmpty) _searchError = context.l10n.error_no_eclipses_found;
    });
  }

  void _select(EclipseEvent event) {
    setState(() => _selected = event);
    widget.onEventSelected(event);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.science_outlined,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.eclipse_finder,
                      style: theme.textTheme.headlineSmall,
                    ),
                    Text(
                      '${context.l10n.precision_sources} · TD · WGS84',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _StatusBadge(text: context.l10n.precision_sources),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.eclipse_finder,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _NumberField(
                    controller: _yearController,
                    label: context.l10n.year_label,
                    width: 112,
                    signed: true,
                  ),
                  _NumberField(
                    controller: _monthController,
                    label: context.l10n.month_label,
                    width: 80,
                  ),
                  _NumberField(
                    controller: _countController,
                    label: context.l10n.month_suffix,
                    width: 90,
                  ),
                  FilledButton.icon(
                    onPressed: _searching ? null : _search,
                    icon: _searching
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.manage_search_rounded),
                    label: Text(context.l10n.eclipse_finder),
                  ),
                  Text(
                    context.l10n.search_algorithm_hint,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              if (_searchError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _searchError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              _SearchResults(
                results: _results,
                selected: _selected,
                onSelected: _select,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(20),
          child: _EclipseDetail(
            event: _selected,
            eclipticCoordinates: _eclipticCoordinates,
            analysisView: _analysisView,
            onCoordinateChanged: (value) {
              setState(() => _eclipticCoordinates = value);
            },
            onAnalysisViewChanged: (value) {
              setState(() => _analysisView = value);
            },
          ),
        ),
      ],
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.results,
    required this.selected,
    required this.onSelected,
  });

  final List<EclipseEvent> results;
  final EclipseEvent selected;
  final ValueChanged<EclipseEvent> onSelected;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
            child: Text(
              '${context.l10n.detected_eclipses_prefix} ${results.length} ${context.l10n.detected_eclipses_suffix}',
              style: theme.textTheme.labelMedium,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 42,
              dataRowMinHeight: 42,
              dataRowMaxHeight: 48,
              showCheckboxColumn: false,
              columns: [
                const DataColumn(label: Text('TD')),
                const DataColumn(label: Text('γ'), numeric: true),
                const DataColumn(label: Text('Type')),
                DataColumn(label: Text(context.l10n.max_eclipse_place)),
                DataColumn(
                  label: Text(
                    '${context.l10n.solar_azimuth}/${context.l10n.solar_altitude}',
                  ),
                ),
                DataColumn(
                  label: Text(context.l10n.eclipse_magnitude),
                  numeric: true,
                ),
                const DataColumn(label: Text('km'), numeric: true),
                DataColumn(
                  label: Text(context.l10n.sunshine_duration),
                  numeric: true,
                ),
              ],
              rows: [
                for (final event in results)
                  DataRow(
                    selected: event == selected,
                    onSelectChanged: (_) => onSelected(event),
                    cells: [
                      DataCell(
                        Text(_dateTime(event.dynamicalTime(event.maximumJdUt))),
                      ),
                      DataCell(Text(event.gamma.toStringAsFixed(4))),
                      DataCell(_TypeCode(code: event.typeCode)),
                      DataCell(
                        Text(_coordinates(event.latitude, event.longitude)),
                      ),
                      DataCell(
                        Text(
                          '${event.sunAzimuthDegrees.toStringAsFixed(0)}° / '
                          '${event.sunAltitudeDegrees.toStringAsFixed(0)}°',
                        ),
                      ),
                      DataCell(Text(event.magnitude.toStringAsFixed(4))),
                      DataCell(
                        Text(
                          event.pathWidthKm > 0
                              ? event.pathWidthKm.toStringAsFixed(0)
                              : '—',
                        ),
                      ),
                      DataCell(Text(_duration(event.centralDurationSeconds))),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EclipseDetail extends StatelessWidget {
  const _EclipseDetail({
    required this.event,
    required this.eclipticCoordinates,
    required this.analysisView,
    required this.onCoordinateChanged,
    required this.onAnalysisViewChanged,
  });

  final EclipseEvent event;
  final bool eclipticCoordinates;
  final int analysisView;
  final ValueChanged<bool> onCoordinateChanged;
  final ValueChanged<int> onAnalysisViewChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _TypeCode(code: event.typeCode, large: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${context.l10n.translateEclipseEvent(event)} · ${_dateTime(event.dynamicalTime(event.maximumJdUt))} TD',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'JDE ${event.maximumJde.toStringAsFixed(6)}  ·  '
                    '${context.l10n.syzygy_jde_prefix} ${event.conjunctionJde.toStringAsFixed(6)}',
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.scatter_plot_outlined),
                  label: Text(context.l10n.besselian_overview),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.public_rounded),
                  label: Text(context.l10n.surface_eclipse_limits),
                ),
              ],
              selected: {analysisView},
              onSelectionChanged: (value) => onAnalysisViewChanged(value.first),
            ),
            if (analysisView == 0)
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(context.l10n.besselian_equatorial),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(context.l10n.besselian_ecliptic),
                  ),
                ],
                selected: {eclipticCoordinates},
                onSelectionChanged: (value) => onCoordinateChanged(value.first),
              ),
            Text(
              analysisView == 0
                  ? '${event.typeCode} · γ=${event.gamma.toStringAsFixed(4)}'
                  : context.l10n.surface_projection_title,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final diagram = _Panel(
              title: analysisView == 0
                  ? context.l10n.besselian_diagram_title
                  : context.l10n.surface_projection_title,
              subtitle: analysisView == 0
                  ? '${eclipticCoordinates ? context.l10n.besselian_ecliptic : context.l10n.besselian_equatorial} R⊕'
                  : context.l10n.surface_eclipse_limits,
              child: SizedBox(
                height: analysisView == 0 ? 390 : 430,
                child: analysisView == 0
                    ? CustomPaint(
                        painter: _BesselPlanePainter(
                          events: [event],
                          selected: event,
                          eclipticCoordinates: eclipticCoordinates,
                          dark: Theme.of(context).brightness == Brightness.dark,
                          l10n: context.l10n,
                        ),
                        child: const SizedBox.expand(),
                      )
                    : _EclipseBoundaryProjection(event: event),
              ),
            );
            final features = _CenterFeatures(event: event);
            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 11, child: diagram),
                  const SizedBox(width: 14),
                  Expanded(flex: 9, child: features),
                ],
              );
            }
            return Column(
              children: [diagram, const SizedBox(height: 14), features],
            );
          },
        ),
        const SizedBox(height: 14),
        _ContactTable(event: event),
        const SizedBox(height: 12),
        Text(
          context.l10n.type_codes_explanation,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _CenterFeatures extends StatelessWidget {
  const _CenterFeatures({required this.event});

  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: context.l10n.center_point_features,
      subtitle: context.l10n.feature_output_subtitle,
      child: Column(
        children: [
          _MetricRow(
            label: context.l10n.axis_geocentric_dist,
            value: event.gamma.toStringAsFixed(4),
          ),
          _MetricRow(
            label: context.l10n.center_coords_label,
            value: _coordinates(event.latitude, event.longitude),
          ),
          _MetricRow(
            label: context.l10n.center_time_tm,
            value: _dateTime(event.dynamicalTime(event.maximumJdUt)),
          ),
          _MetricRow(
            label: context.l10n.solar_azimuth_altitude,
            value:
                '${event.sunAzimuthDegrees.toStringAsFixed(1)}°, '
                '${event.sunAltitudeDegrees.toStringAsFixed(1)}°',
          ),
          _MetricRow(
            label: context.l10n.eclipse_type_lx,
            value:
                '${event.typeCode}  ${context.l10n.translateEclipseEvent(event)}',
          ),
          _MetricRow(
            label: context.l10n.eclipse_magnitude,
            value: event.magnitude.toStringAsFixed(4),
          ),
          _MetricRow(
            label: context.l10n.central_duration,
            value: _duration(event.centralDurationSeconds),
          ),
          _MetricRow(
            label: context.l10n.path_width,
            value: event.pathWidthKm > 0
                ? '${event.pathWidthKm.toStringAsFixed(0)} km'
                : '—',
          ),
          _MetricRow(
            label: context.l10n.earth_moon_sun_distance,
            value:
                '${event.moonDistanceKm.toStringAsFixed(0)} km / '
                '${(event.sunDistanceKm / 1000000).toStringAsFixed(3)} ${context.l10n.million_km}',
          ),
          _MetricRow(
            label: context.l10n.umbra_penumbra_radii,
            value:
                '${event.umbraRadiusEarths.toStringAsFixed(5)} / '
                '${event.penumbraRadiusEarths.toStringAsFixed(5)} R⊕',
            last: true,
          ),
        ],
      ),
    );
  }
}

class _ContactTable extends StatelessWidget {
  const _ContactTable({required this.event});

  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: context.l10n.contacts_overview_title,
      subtitle: context.l10n.contacts_overview_subtitle,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 40,
          dataRowMaxHeight: 44,
          columns: [
            DataColumn(label: Text(context.l10n.event_column)),
            DataColumn(label: Text(context.l10n.code_column)),
            const DataColumn(label: Text('TD')),
            const DataColumn(label: Text('JDE'), numeric: true),
            DataColumn(label: Text(context.l10n.longitude_column)),
            DataColumn(label: Text(context.l10n.latitude_column)),
          ],
          rows: [
            for (final contact in event.contacts)
              DataRow(
                cells: [
                  DataCell(Text(context.l10n.translateEclipseContact(contact))),
                  DataCell(Text(contact.code)),
                  DataCell(Text(_dateTime(event.dynamicalTime(contact.jdUt)))),
                  DataCell(Text(event.jde(contact.jdUt).toStringAsFixed(6))),
                  DataCell(Text(_angle(contact.longitude, longitude: true))),
                  DataCell(Text(_angle(contact.latitude))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            Text(subtitle, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.last = false,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.width,
    this.signed = false,
  });

  final TextEditingController controller;
  final String label;
  final double width;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.numberWithOptions(signed: signed),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            signed ? RegExp(r'[-0-9]') : RegExp(r'[0-9]'),
          ),
        ],
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

class _TypeCode extends StatelessWidget {
  const _TypeCode({required this.code, this.large = false});

  final String code;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: BoxConstraints(minWidth: large ? 54 : 36),
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 8,
        vertical: large ? 8 : 5,
      ),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.42)),
      ),
      child: Text(
        code.isEmpty ? '—' : code,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: scheme.onPrimaryContainer,
          fontSize: large ? 18 : 12,
          fontWeight: FontWeight.w900,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: scheme.onSecondaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _BesselPlanePainter extends CustomPainter {
  const _BesselPlanePainter({
    required this.events,
    required this.selected,
    required this.eclipticCoordinates,
    required this.dark,
    required this.l10n,
  });

  final List<EclipseEvent> events;
  final EclipseEvent selected;
  final bool eclipticCoordinates;
  final bool dark;
  final GeneratedAppLocalizations l10n;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final plotWidth = size.width >= 680 ? size.width * 0.72 : size.width;
    final center = Offset(plotWidth * 0.5, size.height * 0.54);
    final radius = math.min(plotWidth * 0.32, size.height * 0.38);
    final foreground = dark ? Colors.white : const Color(0xFF17252D);
    final grid = foreground.withValues(alpha: 0.12);
    const palette = [
      Color(0xFFFFC857),
      Color(0xFF55C2D6),
      Color(0xFF8ED081),
      Color(0xFFE782A9),
      Color(0xFFA99BEF),
      Color(0xFFFF8E72),
    ];

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? const Color(0xFF07111D) : const Color(0xFFF4F7F6),
    );
    for (var i = -4; i <= 4; i++) {
      final offset = i * radius / 4;
      canvas.drawLine(
        Offset(center.dx - radius * 1.28, center.dy + offset),
        Offset(center.dx + radius * 1.28, center.dy + offset),
        Paint()
          ..color = grid
          ..strokeWidth = 0.7,
      );
      canvas.drawLine(
        Offset(center.dx + offset, center.dy - radius * 1.25),
        Offset(center.dx + offset, center.dy + radius * 1.25),
        Paint()
          ..color = grid
          ..strokeWidth = 0.7,
      );
    }

    Offset point(double x, double y) =>
        center + Offset(x * radius, -y * radius);

    final earth = Rect.fromCenter(
      center: center,
      width: radius * 2,
      height: radius * 2 * 0.99664719,
    );
    canvas.drawOval(
      earth,
      Paint()
        ..color = const Color(0xFF287B91).withValues(alpha: 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawOval(
      earth,
      Paint()
        ..color = AppColors.teal.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    canvas.drawLine(
      point(-1.28, 0),
      point(1.28, 0),
      Paint()
        ..color = foreground.withValues(alpha: 0.72)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      point(0, -1.25),
      point(0, 1.25),
      Paint()
        ..color = foreground.withValues(alpha: 0.72)
        ..strokeWidth = 1,
    );

    for (var index = 0; index < events.length; index++) {
      final event = events[index];
      if (event.gamma.abs() > 1.65) continue;
      final isSelected = event == selected;
      final angle = eclipticCoordinates ? event.besselEclipticAngle : 0.0;
      Offset rotate(double x, double y) => Offset(
        x * math.cos(angle) - y * math.sin(angle),
        x * math.sin(angle) + y * math.cos(angle),
      );
      final origin = rotate(event.besselX, event.besselY);
      final velocity = rotate(event.besselDx, event.besselDy);
      final slope = velocity.dx.abs() < 1e-10
          ? double.infinity
          : velocity.dy / velocity.dx;
      late Offset start;
      late Offset end;
      if (slope.isFinite) {
        const x1 = -1.28;
        const x2 = 1.28;
        start = point(x1, origin.dy + slope * (x1 - origin.dx));
        end = point(x2, origin.dy + slope * (x2 - origin.dx));
      } else {
        start = point(origin.dx, -1.25);
        end = point(origin.dx, 1.25);
      }
      final color = isSelected
          ? AppColors.sun
          : palette[index % palette.length].withValues(alpha: 0.58);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = color
          ..strokeWidth = isSelected ? 2.4 : 1.15,
      );
      final crossing = point(origin.dx, origin.dy);
      canvas.drawCircle(
        crossing,
        isSelected ? 4.5 : 2.6,
        Paint()..color = color,
      );
      if (isSelected) {
        canvas.drawCircle(
          crossing,
          event.penumbraRadiusEarths * radius,
          Paint()
            ..color = AppColors.moon.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        canvas.drawCircle(
          crossing,
          math.max(2.2, event.umbraRadiusEarths.abs() * radius),
          Paint()
            ..color = AppColors.sun
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }
    }

    final selectedAngle = eclipticCoordinates
        ? selected.besselEclipticAngle
        : 0.0;
    final selectedY =
        selected.besselX * math.sin(selectedAngle) +
        selected.besselY * math.cos(selectedAngle);
    final gammaEnd = point(0, selectedY);
    canvas.drawLine(
      center,
      gammaEnd,
      Paint()
        ..color = AppColors.warning
        ..strokeWidth = 1.15,
    );
    _label(
      canvas,
      (center + gammaEnd) / 2 + const Offset(7, 0),
      'γ=${selected.gamma.toStringAsFixed(4)}',
      AppColors.warning,
    );

    if (!eclipticCoordinates) {
      final pole = point(0, selected.besselPoleY);
      canvas.drawCircle(
        pole,
        3.6,
        Paint()
          ..color = selected.northPoleSunlit
              ? const Color(0xFF49BDF2)
              : const Color(0xFF101820),
      );
      _label(
        canvas,
        pole + const Offset(7, -4),
        selected.northPoleSunlit
            ? l10n.north_pole_sunlit
            : l10n.north_pole_dark,
        foreground.withValues(alpha: 0.72),
      );
    }
    _label(
      canvas,
      Offset(center.dx + radius + 8, center.dy + 5),
      'x',
      foreground,
    );
    _label(
      canvas,
      Offset(center.dx + 5, center.dy - radius - 15),
      'y',
      foreground,
    );
    _label(
      canvas,
      const Offset(12, 10),
      '${l10n.shadow_axis_besselian_line} · ${eclipticCoordinates ? l10n.besselian_ecliptic_line : l10n.besselian_equatorial_line}',
      foreground.withValues(alpha: 0.78),
    );
    if (size.width >= 680) {
      final legendX = plotWidth + 12;
      _label(
        canvas,
        Offset(legendX, 16),
        l10n.current_event_legend,
        foreground,
      );
      for (var index = 0; index < events.length; index++) {
        final event = events[index];
        final date = event.dynamicalTime(event.maximumJdUt);
        final color = event == selected
            ? AppColors.sun
            : palette[index % palette.length];
        final y = 42.0 + index * 30;
        canvas.drawLine(
          Offset(legendX, y + 6),
          Offset(legendX + 18, y + 6),
          Paint()
            ..color = color
            ..strokeWidth = event == selected ? 2.5 : 1.3,
        );
        _label(
          canvas,
          Offset(legendX + 25, y),
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}  '
          '${event.typeCode}  γ=${event.gamma.toStringAsFixed(3)}',
          event == selected
              ? AppColors.sun
              : foreground.withValues(alpha: 0.78),
        );
      }
    }
  }

  void _label(Canvas canvas, Offset offset, String text, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(_BesselPlanePainter oldDelegate) =>
      oldDelegate.selected != selected ||
      oldDelegate.events != events ||
      oldDelegate.eclipticCoordinates != eclipticCoordinates ||
      oldDelegate.dark != dark;
}

class _EclipseBoundaryProjection extends StatefulWidget {
  const _EclipseBoundaryProjection({required this.event});

  final EclipseEvent event;

  @override
  State<_EclipseBoundaryProjection> createState() =>
      _EclipseBoundaryProjectionState();
}

class _EclipseBoundaryProjectionState
    extends State<_EclipseBoundaryProjection> {
  late Future<_BoundaryProjectionData> _future;
  bool _showDetail = true;
  _WorldProjection _projection = _WorldProjection.equirectangular;

  @override
  void initState() {
    super.initState();
    _future = _computeBoundaryProjection(widget.event);
  }

  @override
  void didUpdateWidget(covariant _EclipseBoundaryProjection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.event != widget.event) {
      _future = _computeBoundaryProjection(widget.event);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FutureBuilder<_BoundaryProjectionData>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Column(
            children: [
              _ProjectionToolbar(
                projection: _projection,
                dark: dark,
                onChanged: (value) => setState(() => _projection = value),
                onFullscreen: () {},
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 2,
                    child: ColoredBox(
                      color: dark
                          ? const Color(0xFF07111D)
                          : const Color(0xFFF4F7F6),
                      child: Stack(
                        children: [
                          Center(
                            child: Text(context.l10n.computing_magnitude_field),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: _ProjectionDetailCard(
                              event: widget.event,
                              contacts: widget.event.contacts,
                              dark: dark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        final data = snapshot.data!;
        return Column(
          children: [
            _ProjectionToolbar(
              projection: _projection,
              dark: dark,
              onChanged: (value) => setState(() => _projection = value),
              onFullscreen: () => _openFullscreen(data, dark),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 2,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openFullscreen(data, dark),
                    child: ClipRect(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _BoundaryProjectionPainter(
                                data: data,
                                dark: dark,
                                projection: _projection,
                                l10n: context.l10n,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: _showDetail
                                ? _ProjectionDetailCard(
                                    event: data.event,
                                    contacts: data.contacts,
                                    dark: dark,
                                    onClose: () =>
                                        setState(() => _showDetail = false),
                                  )
                                : _DetailToggleButton(
                                    dark: dark,
                                    onPressed: () =>
                                        setState(() => _showDetail = true),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openFullscreen(_BoundaryProjectionData data, bool dark) async {
    final mobile = MediaQuery.sizeOf(context).shortestSide < 600;
    if (mobile) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    if (!mounted) return;
    final selected = await Navigator.of(context).push<_WorldProjection>(
      MaterialPageRoute(
        builder: (_) => _ProjectionFullscreenPage(
          data: data,
          dark: dark,
          initialProjection: _projection,
        ),
        fullscreenDialog: true,
      ),
    );
    if (mobile) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (mounted && selected != null) {
      setState(() => _projection = selected);
    }
  }
}

enum _WorldProjection {
  obliqueOrthographic,
  obliqueEquidistant,
  obliqueEqualArea,
  obliqueConformal,
  mollweide,
  equirectangular,
  mercator,
  polyconic,
  chineseLantern,
}

extension on _WorldProjection {
  String localizedLabel(GeneratedAppLocalizations l10n) => switch (this) {
    _WorldProjection.obliqueOrthographic => l10n.proj_oblique_orthographic,
    _WorldProjection.obliqueEquidistant => l10n.proj_oblique_equidistant,
    _WorldProjection.obliqueEqualArea => l10n.proj_oblique_equal_area,
    _WorldProjection.obliqueConformal => l10n.proj_oblique_conformal,
    _WorldProjection.mollweide => l10n.proj_mollweide,
    _WorldProjection.equirectangular => l10n.proj_equirectangular,
    _WorldProjection.mercator => l10n.proj_mercator,
    _WorldProjection.polyconic => l10n.proj_polyconic,
    _WorldProjection.chineseLantern => l10n.proj_chinese_lantern,
  };
}

class _ProjectionToolbar extends StatelessWidget {
  const _ProjectionToolbar({
    required this.projection,
    required this.onChanged,
    required this.onFullscreen,
    required this.dark,
  });

  final _WorldProjection projection;
  final ValueChanged<_WorldProjection> onChanged;
  final VoidCallback onFullscreen;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final foreground = dark ? Colors.white : const Color(0xFF17252D);
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<_WorldProjection>(
            key: ValueKey(projection),
            initialValue: projection,
            isExpanded: true,
            dropdownColor: dark ? const Color(0xFF101E2B) : Colors.white,
            style: TextStyle(color: foreground),
            decoration: InputDecoration(
              isDense: true,
              labelText: context.l10n.map_projection_label,
              labelStyle: TextStyle(color: foreground.withValues(alpha: 0.72)),
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
            ),
            items: [
              for (final item in _WorldProjection.values)
                DropdownMenuItem(
                  value: item,
                  child: Text(item.localizedLabel(context.l10n)),
                ),
            ],
            onChanged: (value) {
              if (value != null) onChanged(value);
            },
          ),
        ),
        const SizedBox(width: 7),
        IconButton.filledTonal(
          tooltip: context.l10n.fullscreen_view,
          onPressed: onFullscreen,
          icon: const Icon(Icons.fullscreen_rounded),
        ),
      ],
    );
  }
}

class _ProjectionFullscreenPage extends StatefulWidget {
  const _ProjectionFullscreenPage({
    required this.data,
    required this.dark,
    required this.initialProjection,
  });

  final _BoundaryProjectionData data;
  final bool dark;
  final _WorldProjection initialProjection;

  @override
  State<_ProjectionFullscreenPage> createState() =>
      _ProjectionFullscreenPageState();
}

class _ProjectionFullscreenPageState extends State<_ProjectionFullscreenPage> {
  late _WorldProjection _projection = widget.initialProjection;
  bool _showDetail = true;
  final TransformationController _transformationController =
      TransformationController();
  double _displayScale = 1;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_handleTransformation);
  }

  void _handleTransformation() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if ((scale - _displayScale).abs() < 0.01) return;
    setState(() => _displayScale = scale);
  }

  @override
  void dispose() {
    _transformationController
      ..removeListener(_handleTransformation)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: widget.dark
            ? const Color(0xFF030912)
            : const Color(0xFFF4F7F6),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  minScale: 1,
                  maxScale: 12,
                  boundaryMargin: const EdgeInsets.all(240),
                  clipBehavior: Clip.none,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 2,
                      child: CustomPaint(
                        painter: _BoundaryProjectionPainter(
                          data: widget.data,
                          dark: widget.dark,
                          projection: _projection,
                          l10n: context.l10n,
                          displayScale: _displayScale,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 58,
                top: 10,
                child: _ProjectionToolbar(
                  projection: _projection,
                  dark: widget.dark,
                  onChanged: (value) => setState(() => _projection = value),
                  onFullscreen: () => Navigator.of(context).pop(_projection),
                ),
              ),
              Positioned(
                right: 10,
                top: 10,
                child: IconButton.filledTonal(
                  tooltip: context.l10n.exit_fullscreen,
                  onPressed: () => Navigator.of(context).pop(_projection),
                  icon: const Icon(Icons.fullscreen_exit_rounded),
                ),
              ),
              Positioned(
                left: 14,
                bottom: 10,
                child: Text(
                  context.l10n.pinch_drag_hint,
                  style: TextStyle(
                    color: widget.dark
                        ? const Color(0xAAFFFFFF)
                        : const Color(0xAA17252D),
                    fontSize: 11,
                  ),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: _showDetail
                    ? _ProjectionDetailCard(
                        event: widget.data.event,
                        contacts: widget.data.contacts,
                        dark: widget.dark,
                        onClose: () => setState(() => _showDetail = false),
                      )
                    : _DetailToggleButton(
                        dark: widget.dark,
                        onPressed: () => setState(() => _showDetail = true),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectionDetailCard extends StatelessWidget {
  const _ProjectionDetailCard({
    required this.event,
    required this.contacts,
    required this.dark,
    this.onClose,
  });

  final EclipseEvent event;
  final List<EclipseContact> contacts;
  final bool dark;
  final VoidCallback? onClose;

  String _bandLabel(BuildContext context) => switch (event.type) {
    EclipseType.annular => context.l10n.annular_band_width,
    EclipseType.total => context.l10n.total_band_width,
    EclipseType.hybrid => context.l10n.hybrid_band_width,
    _ => context.l10n.central_band,
  };

  Color _codeColor(String code) => switch (code) {
    'P1' || 'P4' => const Color(0xFFE4574F),
    'C1' || 'C2' => dark ? const Color(0xFFFFCB58) : const Color(0xFF9A6700),
    'NOON' => dark ? const Color(0xFF55C2D6) : const Color(0xFF087F91),
    'MAX' => dark ? Colors.white : const Color(0xFF17252D),
    _ => dark ? const Color(0xFFA99BEF) : const Color(0xFF6653B8),
  };

  String _time(EclipseContact contact) {
    final value = event.dynamicalTime(contact.jdUt);
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}:'
        '${value.second.toString().padLeft(2, '0')} TD';
  }

  @override
  Widget build(BuildContext context) {
    final width = math.min(278.0, MediaQuery.sizeOf(context).width - 32);
    final foreground = dark ? const Color(0xFFDCE8EE) : const Color(0xFF17252D);
    final subdued = dark ? const Color(0xFF8EA7B4) : const Color(0xFF526570);
    final border = dark ? const Color(0x665D9CC0) : const Color(0x33526570);
    return Container(
      width: width,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xE607131F) : const Color(0xF7FFFFFF),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.4 : 0.14),
            blurRadius: 12,
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  event.typeCode,
                  style: TextStyle(
                    color: dark
                        ? const Color(0xFFFFCB58)
                        : const Color(0xFF8A5D00),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '${context.l10n.translateEclipseEvent(event)} · ${context.l10n.shadow_contacts_title}',
                    style: TextStyle(
                      color: foreground,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (onClose != null)
                  GestureDetector(
                    onTap: onClose,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: foreground.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: subdued,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              '${_bandLabel(context)}  '
              '${event.pathWidthKm > 0 ? '${event.pathWidthKm.toStringAsFixed(1)} km' : '—'}'
              '   ${context.l10n.central_duration_label} ${_duration(event.centralDurationSeconds)}',
              style: TextStyle(
                color: dark ? const Color(0xFFFFD77A) : const Color(0xFF795B00),
                fontWeight: FontWeight.w700,
              ),
            ),
            Divider(height: 10, color: border),
            for (final contact in contacts)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 38,
                      child: Text(
                        contact.code,
                        style: TextStyle(
                          color: _codeColor(contact.code),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        context.l10n.translateEclipseContact(contact),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    SizedBox(width: 66, child: Text(_time(contact))),
                    Expanded(
                      child:
                          contact.latitude == null || contact.longitude == null
                          ? const Text('—')
                          : Text(
                              _coordinates(
                                contact.latitude!,
                                contact.longitude!,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                            ),
                    ),
                  ],
                ),
              ),
            Text(
              context.l10n.yellow_line_hint,
              style: TextStyle(color: subdued, fontSize: 8),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailToggleButton extends StatelessWidget {
  const _DetailToggleButton({required this.onPressed, required this.dark});

  final VoidCallback onPressed;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: dark ? const Color(0xE607131F) : const Color(0xF7FFFFFF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: dark ? const Color(0x665D9CC0) : const Color(0x33526570),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.4 : 0.14),
              blurRadius: 8,
            ),
          ],
        ),
        child: Icon(
          Icons.info_outline_rounded,
          size: 18,
          color: dark ? const Color(0xFF8EA7B4) : const Color(0xFF526570),
        ),
      ),
    );
  }
}

class _BoundaryProjectionData {
  const _BoundaryProjectionData({
    required this.event,
    required this.geometry,
    required this.partial,
    required this.half,
    required this.central,
    required this.track,
    required this.contacts,
  });

  final EclipseEvent event;
  final WorldMapGeometry geometry;
  final List<(Offset, Offset)> partial;
  final List<(Offset, Offset)> half;
  final List<(Offset, Offset)> central;
  final List<Offset> track;
  final List<EclipseContact> contacts;
}

class _BoundaryOverlayPainter extends CustomPainter {
  const _BoundaryOverlayPainter({required this.data});

  final _BoundaryProjectionData data;

  Offset project(Size size, Offset coordinate) => Offset(
    (coordinate.dx + 180) / 360 * size.width,
    (90 - coordinate.dy) / 180 * size.height,
  );

  @override
  void paint(Canvas canvas, Size size) {
    void drawSegments(
      List<(Offset, Offset)> segments,
      Color color,
      double width,
    ) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      for (final segment in segments) {
        final first = project(size, segment.$1);
        final second = project(size, segment.$2);
        if ((first.dx - second.dx).abs() > size.width * 0.45) continue;
        canvas.drawLine(first, second, paint);
      }
    }

    drawSegments(data.partial, const Color(0xFFFF665D), 1.6);
    drawSegments(data.half, const Color(0xFF65E0A8), 1.45);
    drawSegments(data.central, const Color(0xFFFFD05C), 2.1);

    final track = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    for (var index = 1; index < data.track.length; index++) {
      final first = project(size, data.track[index - 1]);
      final second = project(size, data.track[index]);
      if ((first.dx - second.dx).abs() > size.width * 0.45) continue;
      canvas.drawLine(first, second, track);
    }
  }

  @override
  bool shouldRepaint(_BoundaryOverlayPainter oldDelegate) =>
      oldDelegate.data != data;
}

Future<_BoundaryProjectionData> _computeBoundaryProjection(
  EclipseEvent event,
) async {
  final geometry = await WorldMapGeometry.load();
  const longitudeStep = 5.0;
  const latitudeStep = 4.0;
  final longitudes = <double>[
    for (var longitude = -180.0; longitude <= 180; longitude += longitudeStep)
      longitude,
  ];
  final latitudes = <double>[
    for (var latitude = -88.0; latitude <= 88; latitude += latitudeStep)
      latitude,
  ];
  const engine = EclipseEngine();
  final fieldStates = <EclipseMapState>[];
  for (var index = 0; index <= 36; index++) {
    final jd = event.startJdUt + (event.endJdUt - event.startJdUt) * index / 36;
    final state = engine.mapStateAtJdUt(event, jd);
    if (state != null) fieldStates.add(state);
  }
  final states = <EclipseMapState>[];
  for (var index = 0; index <= 180; index++) {
    final jd =
        event.startJdUt + (event.endJdUt - event.startJdUt) * index / 180;
    final state = engine.mapStateAtJdUt(event, jd);
    if (state != null) states.add(state);
  }
  final centralStates = <EclipseMapState>[];
  final centralStart = event.contacts
      .where((contact) => contact.code == 'C1')
      .firstOrNull;
  final centralEnd = event.contacts
      .where((contact) => contact.code == 'C2')
      .firstOrNull;
  if (centralStart != null && centralEnd != null) {
    for (var index = 0; index <= 120; index++) {
      final jd =
          centralStart.jdUt +
          (centralEnd.jdUt - centralStart.jdUt) * index / 120;
      final state = engine.mapStateAtJdUt(event, jd);
      if (state != null) centralStates.add(state);
    }
  }
  final field = <List<double>>[
    for (final latitude in latitudes)
      [
        for (final longitude in longitudes)
          fieldStates.fold<double>(
            0,
            (maximum, state) =>
                math.max(maximum, state.solarMagnitude(latitude, longitude)),
          ),
      ],
  ];
  final track = <Offset>[
    for (final state in centralStates)
      if (state.instantMagnitude > 0.001)
        Offset(state.shadowLongitude, state.shadowLatitude),
  ];
  return _BoundaryProjectionData(
    event: event,
    geometry: geometry,
    partial: _marchingSegments(field, longitudes, latitudes, 0.001),
    half: _marchingSegments(field, longitudes, latitudes, 0.5),
    central: _centralBandSegments(centralStates),
    track: track,
    contacts: event.contacts,
  );
}

List<(Offset, Offset)> _centralBandSegments(List<EclipseMapState> states) {
  if (states.length < 3) return const [];
  final firstEdge = <Offset>[];
  final secondEdge = <Offset>[];

  double bearingBetween(Offset from, Offset to) {
    final lat1 = from.dy * math.pi / 180;
    final lat2 = to.dy * math.pi / 180;
    final deltaLongitude = (to.dx - from.dx) * math.pi / 180;
    return math.atan2(
      math.sin(deltaLongitude) * math.cos(lat2),
      math.cos(lat1) * math.sin(lat2) -
          math.sin(lat1) * math.cos(lat2) * math.cos(deltaLongitude),
    );
  }

  double centralMargin(
    EclipseMapState state,
    double latitude,
    double longitude,
  ) {
    final visibility = state.solarVisibility(latitude, longitude);
    if (visibility.altitude < -0.015) return -1;
    return (visibility.moonAngularRadius - visibility.sunAngularRadius).abs() -
        visibility.separation;
  }

  Offset? boundaryPoint(EclipseMapState state, double bearing) {
    final centerMargin = centralMargin(
      state,
      state.shadowLatitude,
      state.shadowLongitude,
    );
    if (centerMargin <= 0) return null;
    var low = 0.0;
    var high = 0.004;
    while (high < 0.15) {
      final candidate = _projectionDestination(
        state.shadowLatitude,
        state.shadowLongitude,
        bearing,
        high,
      );
      if (centralMargin(state, candidate.$1, candidate.$2) <= 0) break;
      high *= 1.7;
    }
    if (high >= 0.15) return null;
    for (var iteration = 0; iteration < 20; iteration++) {
      final middle = (low + high) / 2;
      final candidate = _projectionDestination(
        state.shadowLatitude,
        state.shadowLongitude,
        bearing,
        middle,
      );
      if (centralMargin(state, candidate.$1, candidate.$2) > 0) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final result = _projectionDestination(
      state.shadowLatitude,
      state.shadowLongitude,
      bearing,
      (low + high) / 2,
    );
    return Offset(result.$2, result.$1);
  }

  for (var index = 1; index < states.length - 1; index++) {
    final previous = states[index - 1];
    final next = states[index + 1];
    final tangent = bearingBetween(
      Offset(previous.shadowLongitude, previous.shadowLatitude),
      Offset(next.shadowLongitude, next.shadowLatitude),
    );
    final first = boundaryPoint(states[index], tangent + math.pi / 2);
    final second = boundaryPoint(states[index], tangent - math.pi / 2);
    if (first != null && second != null) {
      firstEdge.add(first);
      secondEdge.add(second);
    }
  }

  final segments = <(Offset, Offset)>[];
  void appendEdge(List<Offset> edge) {
    for (var index = 1; index < edge.length; index++) {
      if ((edge[index].dx - edge[index - 1].dx).abs() < 180) {
        segments.add((edge[index - 1], edge[index]));
      }
    }
  }

  appendEdge(firstEdge);
  appendEdge(secondEdge);
  if (firstEdge.isNotEmpty && secondEdge.isNotEmpty) {
    if ((firstEdge.first.dx - secondEdge.first.dx).abs() < 180) {
      segments.add((firstEdge.first, secondEdge.first));
    }
    if ((firstEdge.last.dx - secondEdge.last.dx).abs() < 180) {
      segments.add((firstEdge.last, secondEdge.last));
    }
  }
  return segments;
}

(double, double) _projectionDestination(
  double latitude,
  double longitude,
  double bearing,
  double angularDistance,
) {
  final latitudeRadians = latitude * math.pi / 180;
  final longitudeRadians = longitude * math.pi / 180;
  final destinationLatitude = math.asin(
    (math.sin(latitudeRadians) * math.cos(angularDistance) +
            math.cos(latitudeRadians) *
                math.sin(angularDistance) *
                math.cos(bearing))
        .clamp(-1.0, 1.0),
  );
  final destinationLongitude =
      longitudeRadians +
      math.atan2(
        math.sin(bearing) *
            math.sin(angularDistance) *
            math.cos(latitudeRadians),
        math.cos(angularDistance) -
            math.sin(latitudeRadians) * math.sin(destinationLatitude),
      );
  final longitudeDegrees =
      (destinationLongitude * 180 / math.pi + 540) % 360 - 180;
  return (destinationLatitude * 180 / math.pi, longitudeDegrees);
}

List<(Offset, Offset)> _marchingSegments(
  List<List<double>> field,
  List<double> longitudes,
  List<double> latitudes,
  double level,
) {
  final segments = <(Offset, Offset)>[];
  for (var row = 0; row < latitudes.length - 1; row++) {
    for (var column = 0; column < longitudes.length - 1; column++) {
      final corners = [
        (Offset(longitudes[column], latitudes[row]), field[row][column]),
        (
          Offset(longitudes[column + 1], latitudes[row]),
          field[row][column + 1],
        ),
        (
          Offset(longitudes[column + 1], latitudes[row + 1]),
          field[row + 1][column + 1],
        ),
        (
          Offset(longitudes[column], latitudes[row + 1]),
          field[row + 1][column],
        ),
      ];
      final crossings = <Offset>[];
      for (var edge = 0; edge < 4; edge++) {
        final first = corners[edge];
        final second = corners[(edge + 1) % 4];
        if ((first.$2 >= level) == (second.$2 >= level)) continue;
        final fraction = (level - first.$2) / (second.$2 - first.$2);
        crossings.add(
          Offset.lerp(first.$1, second.$1, fraction.clamp(0.0, 1.0))!,
        );
      }
      if (crossings.length == 2) {
        segments.add((crossings[0], crossings[1]));
      } else if (crossings.length == 4) {
        segments
          ..add((crossings[0], crossings[1]))
          ..add((crossings[2], crossings[3]));
      }
    }
  }
  return segments;
}

class _BoundaryProjectionPainter extends CustomPainter {
  const _BoundaryProjectionPainter({
    required this.data,
    required this.dark,
    required this.projection,
    required this.l10n,
    this.displayScale = 1,
  });

  final _BoundaryProjectionData data;
  final bool dark;
  final _WorldProjection projection;
  final double displayScale;
  final GeneratedAppLocalizations l10n;

  @override
  void paint(Canvas canvas, Size size) {
    final background = dark ? const Color(0xFF07111D) : const Color(0xFFF4F7F6);
    final foreground = dark ? Colors.white : const Color(0xFF17252D);
    canvas.drawRect(Offset.zero & size, Paint()..color = background);

    final transform = _MapTransform(
      projection,
      data.event.longitude,
      data.event.latitude,
    );
    Offset? project(double longitude, double latitude) =>
        transform.toCanvas(longitude, latitude, size);

    final gridPaint = Paint()
      ..color = foreground.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.38 / displayScale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (var longitude = -180; longitude <= 180; longitude += 30) {
      _drawProjectedLine(canvas, size, gridPaint, [
        for (var latitude = -90.0; latitude <= 90; latitude += 2)
          project(longitude.toDouble(), latitude),
      ]);
    }
    for (var latitude = -75; latitude <= 75; latitude += 15) {
      _drawProjectedLine(canvas, size, gridPaint, [
        for (var longitude = -180.0; longitude <= 180; longitude += 2)
          project(longitude, latitude.toDouble()),
      ]);
    }

    final coastPaint = Paint()
      ..color = foreground.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.48 / displayScale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final polygon in data.geometry.polygons) {
      for (final ring in polygon.rings) {
        final points = <Offset?>[];
        for (final coordinate in ring) {
          points.add(project(coordinate.longitude, coordinate.latitude));
        }
        _drawProjectedLine(canvas, size, coastPaint, points);
      }
    }

    void drawSegments(
      List<(Offset, Offset)> segments,
      Color color,
      double width,
    ) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = width / displayScale
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      for (final segment in segments) {
        _drawProjectedLine(canvas, size, paint, [
          project(segment.$1.dx, segment.$1.dy),
          project(segment.$2.dx, segment.$2.dy),
        ]);
      }
    }

    drawSegments(data.partial, const Color(0xFFE4574F), 1.25);
    drawSegments(data.half, const Color(0xFF65D7A2), 1.1);
    drawSegments(data.central, const Color(0xFFFFCB58), 1.55);

    final trackPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.3 / displayScale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final trackPath = Path();
    Offset? previous;
    for (final location in data.track) {
      final point = project(location.dx, location.dy);
      if (point == null) {
        previous = null;
      } else if (previous == null ||
          (point - previous).distance > size.shortestSide * 0.45) {
        trackPath.moveTo(point.dx, point.dy);
      } else {
        trackPath.lineTo(point.dx, point.dy);
      }
      previous = point;
    }
    canvas.drawPath(trackPath, trackPaint);

    for (final contact in data.contacts) {
      if (contact.latitude == null || contact.longitude == null) continue;
      final point = project(contact.longitude!, contact.latitude!);
      if (point == null) continue;
      canvas.drawCircle(
        point,
        contact.code == 'MAX' ? 3.6 : 2.2,
        Paint()
          ..color = Color(switch (contact.code) {
            'P1' || 'P4' => 0xFFE4574F,
            'C1' || 'C2' => 0xFFFFCB58,
            'NOON' => 0xFF55C2D6,
            _ => 0xFFFFFFFF,
          }),
      );
      _paintProjectionLabel(
        canvas,
        point + const Offset(5, -11),
        '${contact.code} ${l10n.translateEclipseContact(contact)}',
        foreground,
      );
    }
    _paintProjectionLabel(
      canvas,
      const Offset(10, 9),
      '${projection.localizedLabel(l10n)} · ${l10n.magnitude_field_suffix}',
      foreground.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(_BoundaryProjectionPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.dark != dark ||
      oldDelegate.projection != projection ||
      oldDelegate.l10n != l10n ||
      oldDelegate.displayScale != displayScale;
}

void _drawProjectedLine(
  Canvas canvas,
  Size size,
  Paint paint,
  Iterable<Offset?> points,
) {
  final path = Path();
  Offset? previous;
  for (final point in points) {
    if (point == null ||
        (previous != null &&
            (point - previous).distance > size.shortestSide * 0.45)) {
      previous = null;
      continue;
    }
    if (previous == null) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
    previous = point;
  }
  canvas.drawPath(path, paint);
}

class _MapTransform {
  _MapTransform(this.projection, double centerLongitude, double centerLatitude)
    : lambda0 = centerLongitude * math.pi / 180,
      phi0 = centerLatitude * math.pi / 180 {
    for (var latitude = -90.0; latitude <= 90; latitude += 2) {
      for (var longitude = -180.0; longitude <= 180; longitude += 2) {
        final point = _raw(longitude, latitude);
        if (point == null || !point.dx.isFinite || !point.dy.isFinite) continue;
        minX = math.min(minX, point.dx);
        maxX = math.max(maxX, point.dx);
        minY = math.min(minY, point.dy);
        maxY = math.max(maxY, point.dy);
      }
    }
  }

  final _WorldProjection projection;
  final double lambda0;
  final double phi0;
  double minX = double.infinity;
  double maxX = double.negativeInfinity;
  double minY = double.infinity;
  double maxY = double.negativeInfinity;

  Offset? toCanvas(double longitude, double latitude, Size size) {
    final point = _raw(longitude, latitude);
    if (point == null) return null;
    final spanX = maxX - minX;
    final spanY = maxY - minY;
    if (spanX <= 0 || spanY <= 0) return null;
    const padding = 7.0;
    final scale = math.min(
      (size.width - padding * 2) / spanX,
      (size.height - padding * 2) / spanY,
    );
    return Offset(
      size.width / 2 + (point.dx - (minX + maxX) / 2) * scale,
      size.height / 2 - (point.dy - (minY + maxY) / 2) * scale,
    );
  }

  Offset? _raw(double longitude, double latitude) {
    final lambda = longitude * math.pi / 180;
    final phi = latitude.clamp(-89.999, 89.999) * math.pi / 180;
    var delta = lambda - lambda0;
    while (delta > math.pi) {
      delta -= math.pi * 2;
    }
    while (delta < -math.pi) {
      delta += math.pi * 2;
    }

    switch (projection) {
      case _WorldProjection.obliqueOrthographic:
      case _WorldProjection.obliqueEquidistant:
      case _WorldProjection.obliqueEqualArea:
      case _WorldProjection.obliqueConformal:
        final cosC =
            math.sin(phi0) * math.sin(phi) +
            math.cos(phi0) * math.cos(phi) * math.cos(delta);
        if (projection == _WorldProjection.obliqueOrthographic && cosC < 0) {
          return null;
        }
        final c = math.acos(cosC.clamp(-1.0, 1.0));
        final sinC = math.sin(c);
        double k;
        switch (projection) {
          case _WorldProjection.obliqueEquidistant:
            k = sinC.abs() < 1e-9 ? 1 : c / sinC;
          case _WorldProjection.obliqueEqualArea:
            k = math.sqrt(2 / math.max(1e-8, 1 + cosC));
          case _WorldProjection.obliqueConformal:
            if (cosC < -0.985) return null;
            k = 2 / math.max(1e-8, 1 + cosC);
          default:
            k = 1;
        }
        return Offset(
          k * math.cos(phi) * math.sin(delta),
          k *
              (math.cos(phi0) * math.sin(phi) -
                  math.sin(phi0) * math.cos(phi) * math.cos(delta)),
        );
      case _WorldProjection.mollweide:
        var theta = phi;
        for (var i = 0; i < 10; i++) {
          final denominator = 2 + 2 * math.cos(2 * theta);
          if (denominator.abs() < 1e-10) break;
          theta -=
              (2 * theta + math.sin(2 * theta) - math.pi * math.sin(phi)) /
              denominator;
        }
        return Offset(
          2 * math.sqrt(2) / math.pi * delta * math.cos(theta),
          math.sqrt(2) * math.sin(theta),
        );
      case _WorldProjection.equirectangular:
        return Offset(delta, phi);
      case _WorldProjection.mercator:
        final safePhi = phi.clamp(-85 * math.pi / 180, 85 * math.pi / 180);
        return Offset(delta, math.log(math.tan(math.pi / 4 + safePhi / 2)));
      case _WorldProjection.polyconic:
        if (phi.abs() < 1e-8) return Offset(delta, -phi0);
        final e = delta * math.sin(phi);
        final cot = 1 / math.tan(phi);
        return Offset(cot * math.sin(e), phi - phi0 + cot * (1 - math.cos(e)));
      case _WorldProjection.chineseLantern:
        // A smooth global form inspired by China's latitudinally
        // equal-differential polyconic world maps.
        final normalized = delta / math.pi;
        final radius = 0.72 + 0.28 * math.cos(phi);
        return Offset(
          delta * radius,
          phi + 0.22 * math.sin(phi * 2) * normalized * normalized,
        );
    }
  }
}

void _paintProjectionLabel(
  Canvas canvas,
  Offset position,
  String text,
  Color color,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w600),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, position);
}

String _dateTime(AstroDateTime value) {
  final year = value.year < 0
      ? '-${value.year.abs().toString().padLeft(4, '0')}'
      : value.year.toString().padLeft(4, '0');
  return '$year-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}:'
      '${value.second.toString().padLeft(2, '0')}';
}

String _coordinates(double latitude, double longitude) =>
    '${_angle(longitude, longitude: true)}, ${_angle(latitude)}';

String _angle(double? value, {bool longitude = false}) {
  if (value == null || !value.isFinite) return '—';
  final suffix = longitude
      ? (value >= 0 ? 'E' : 'W')
      : (value >= 0 ? 'N' : 'S');
  return '${value.abs().toStringAsFixed(2)}°$suffix';
}

String _duration(double seconds) {
  if (seconds <= 0 || !seconds.isFinite) return '—';
  final rounded = seconds.round();
  final minutes = rounded ~/ 60;
  final remainder = rounded % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainder.toString().padLeft(2, '0')}';
}
