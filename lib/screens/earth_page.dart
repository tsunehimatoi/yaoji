import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/calendar_engine.dart';
import '../core/eclipse_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../main.dart';
import '../ui/app_theme.dart';
import '../ui/common_widgets.dart';
import '../ui/scientific_globe.dart';
import 'eclipse_workspace_page.dart';

class EarthPage extends StatefulWidget {
  const EarthPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<EarthPage> createState() => _EarthPageState();
}

class _EarthPageState extends State<EarthPage> {
  final EclipseWorkspaceSession _eclipseWorkspace = EclipseWorkspaceSession();
  bool _desktopFinderOpen = false;
  bool _desktopShowWorkbench = false;

  void _openEclipseFinder() {
    if (MediaQuery.sizeOf(context).width >= 900) {
      setState(() => _desktopFinderOpen = true);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => EclipseWorkspacePage(
          controller: widget.controller,
          session: _eclipseWorkspace,
          openFinder: true,
        ),
      ),
    );
  }

  void _activateDesktopEvent(int index) {
    if (index < 0 || index >= _eclipseWorkspace.tabs.length) return;
    final tab = _eclipseWorkspace.tabs[index];
    setState(() {
      _eclipseWorkspace.activeIndex = index;
      _desktopShowWorkbench = true;
    });
    widget.controller.selectDate(tab.lastViewedTime);
  }

  void _closeDesktopEvent(int index) {
    final wasActive = _eclipseWorkspace.activeIndex == index;
    setState(() {
      _eclipseWorkspace.close(index);
      if (_eclipseWorkspace.tabs.isEmpty) _desktopShowWorkbench = false;
    });
    if (wasActive && _eclipseWorkspace.active != null) {
      widget.controller.selectDate(_eclipseWorkspace.active!.lastViewedTime);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final subsolar = controller.subsolarPoint;
    final eclipseMapState = controller.eclipseMapState;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final wide = screenWidth >= 900;
    final secondaryNavColor = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF58C7D9)
        : const Color(0xFF087E8B);
    final earthContent = LayoutBuilder(
      builder: (context, pageConstraints) => ListView(
        padding: EdgeInsets.zero,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final dynamicHeight = wide
                  ? math.max(520.0, pageConstraints.maxHeight)
                  : (pageConstraints.maxHeight - 220).clamp(360.0, 560.0);

              final globeViewport = _ResizableGlobeViewport(
                subsolar: subsolar,
                observer: controller.place,
                eclipse: eclipseMapState,
                targetHeight: dynamicHeight,
              );

              final controls = _ScientificControlPanel(
                controller: controller,
                subsolar: subsolar,
                eclipse: eclipseMapState,
                onFindEclipse: _openEclipseFinder,
              );
              if (constraints.maxWidth >= 900) {
                return SizedBox(
                  height: dynamicHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: globeViewport),
                      SizedBox(width: 320, child: controls),
                    ],
                  ),
                );
              }
              return Column(children: [globeViewport, controls]);
            },
          ),
        ],
      ),
    );
    if (!wide || (!_desktopFinderOpen && !_desktopShowWorkbench)) {
      return earthContent;
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            children: [
              Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: Theme.of(
                            context,
                          ).colorScheme.copyWith(primary: secondaryNavColor),
                        ),
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: false,
                              icon: const Icon(Icons.public_rounded, size: 18),
                              label: Text(context.l10n.workspaceEarth),
                            ),
                            ButtonSegment(
                              value: true,
                              enabled: _eclipseWorkspace.tabs.isNotEmpty,
                              icon: const Icon(
                                Icons.analytics_outlined,
                                size: 18,
                              ),
                              label: Text(context.l10n.workspaceWorkbench),
                            ),
                          ],
                          selected: {_desktopShowWorkbench},
                          onSelectionChanged: (value) {
                            setState(() => _desktopShowWorkbench = value.first);
                          },
                        ),
                      ),
                      if (_eclipseWorkspace.tabs.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        const VerticalDivider(
                          width: 1,
                          indent: 8,
                          endIndent: 8,
                        ),
                        Expanded(
                          child: EclipseEventTabStrip(
                            session: _eclipseWorkspace,
                            timezone: controller.place.timezone,
                            onActivate: _activateDesktopEvent,
                            onClose: _closeDesktopEvent,
                            onAdd: () {
                              setState(() => _desktopFinderOpen = true);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _desktopShowWorkbench
                    ? EclipseWorkspacePane(
                        controller: controller,
                        session: _eclipseWorkspace,
                        onShowEarth: () {
                          setState(() => _desktopShowWorkbench = false);
                        },
                        onFind: () {
                          setState(() => _desktopFinderOpen = true);
                        },
                        showTabStrip: false,
                      )
                    : earthContent,
              ),
            ],
          ),
        ),
        if (_desktopFinderOpen) ...[
          const VerticalDivider(width: 1),
          SizedBox(
            width: 400,
            child: Column(
              children: [
                Material(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  child: SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 18, right: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.calculate_outlined),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.l10n.workspaceFinderTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.workspaceCloseTab,
                            onPressed: () {
                              setState(() => _desktopFinderOpen = false);
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: EclipseFinderPanel(
                    controller: controller,
                    session: _eclipseWorkspace,
                    onOpen: (event) {
                      _eclipseWorkspace.open(event, controller.place.timezone);
                      controller.jumpToEclipse(event);
                      setState(() => _desktopShowWorkbench = true);
                    },
                    onShowWorkspace: () {
                      final tab = _eclipseWorkspace.active;
                      if (tab != null) {
                        controller.selectDate(tab.lastViewedTime);
                        setState(() => _desktopShowWorkbench = true);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ScientificControlPanel extends StatelessWidget {
  const _ScientificControlPanel({
    required this.controller,
    required this.subsolar,
    required this.eclipse,
    required this.onFindEclipse,
  });

  final AppController controller;
  final SubsolarPoint subsolar;
  final EclipseMapState? eclipse;
  final VoidCallback onFindEclipse;

  @override
  Widget build(BuildContext context) {
    final latitude = controller.place.latitude;
    final longitude = controller.place.longitude;
    final cosine = _solarCosine(latitude, longitude, subsolar);
    final elevation = math.asin(cosine.clamp(-1.0, 1.0)) * 180 / math.pi;
    final visibility = eclipse?.event.kind == EclipseKind.solar
        ? eclipse!.solarVisibility(latitude, longitude)
        : null;
    final lunarVisibility = eclipse?.event.kind == EclipseKind.lunar
        ? eclipse!.lunarVisibility(latitude, longitude)
        : null;
    final date = controller.snapshot.date;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.primary;
    final eventColor = eclipse?.event.kind == EclipseKind.solar
        ? context.astroTheme.sunColor
        : eclipse?.event.kind == EclipseKind.lunar
        ? context.astroTheme.moonColor
        : accent;
    return ColoredBox(
      color: scheme.surfaceContainer,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 10 : 13,
            isCompact ? 10 : 13,
            isCompact ? 10 : 13,
            14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(Icons.public_rounded, color: accent, size: 19),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'SCENE / TIME',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    onPressed: onFindEclipse,
                    icon: const Icon(Icons.manage_search_rounded, size: 17),
                    label: Text(context.l10n.workspaceFinderTitle),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: eventColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: eventColor.withValues(alpha: 0.24)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          eclipse == null
                              ? Icons.language_rounded
                              : eclipse!.event.kind == EclipseKind.solar
                              ? Icons.brightness_5_rounded
                              : Icons.nightlight_round,
                          size: 19,
                          color: eventColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            eclipse == null
                                ? context.l10n.geocentric_ref
                                : context.l10n.translateEclipseEvent(
                                    eclipse!.event,
                                  ),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (eclipse?.event.typeCode.isNotEmpty ?? false)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: eventColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              eclipse!.event.typeCode,
                              style: TextStyle(
                                color: eventColor,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '${displayDate(date)}  '
                            '${date.toTimeString().substring(0, 8)}  '
                            'UTC${_timezoneText(controller.place.timezone)}',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _InformationSectionHeader(
                icon: Icons.sensors_rounded,
                label: context.l10n.workspaceDetailedData,
              ),
              const SizedBox(height: 3),
              _TelemetryRow(
                label: context.l10n.subsolar_point_label,
                value:
                    '${_latText(subsolar.latitude)}  ${_lonText(subsolar.longitude)}',
              ),
              _TelemetryRow(
                label: context.l10n.observer_point_label,
                value: '${_latText(latitude)}  ${_lonText(longitude)}',
              ),
              _TelemetryRow(
                label: context.l10n.sun_geom_alt,
                value: '${elevation.toStringAsFixed(2)}°',
              ),
              if (eclipse != null) ...[
                _TelemetryRow(
                  label: eclipse!.event.kind == EclipseKind.solar
                      ? context.l10n.axis_landmark
                      : context.l10n.sublunar_point_label,
                  value:
                      '${_latText(eclipse!.shadowLatitude)}  '
                      '${_lonText(eclipse!.shadowLongitude)}',
                ),
                _TelemetryRow(
                  label: eclipse!.event.kind == EclipseKind.solar
                      ? context.l10n.center_magnitude
                      : context.l10n.workspaceUmbralMagnitude,
                  value: eclipse!.event.kind == EclipseKind.solar
                      ? eclipse!.instantMagnitude.toStringAsFixed(4)
                      : eclipse!.instantUmbralMagnitude.toStringAsFixed(4),
                ),
                if (eclipse!.event.kind == EclipseKind.lunar)
                  _TelemetryRow(
                    label: context.l10n.workspacePenumbralMagnitude,
                    value: eclipse!.instantPenumbralMagnitude.toStringAsFixed(
                      4,
                    ),
                  ),
              ],
              if (visibility != null) ...[
                _TelemetryRow(
                  label: context.l10n.observer_magnitude,
                  value: visibility.magnitude.toStringAsFixed(4),
                ),
                _TelemetryRow(
                  label: context.l10n.observer_obscuration,
                  value:
                      '${(visibility.obscuration * 100).toStringAsFixed(2)}%',
                ),
              ],
              if (lunarVisibility != null) ...[
                _TelemetryRow(
                  label: context.l10n.lunar_altitude,
                  value:
                      '${(lunarVisibility.altitude * 180 / math.pi).toStringAsFixed(2)}°',
                ),
                _TelemetryRow(
                  label: context.l10n.workspaceMoonAzimuth,
                  value:
                      '${(lunarVisibility.azimuth * 180 / math.pi).toStringAsFixed(2)}°',
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 17,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                        '${date.day.toString().padLeft(2, '0')}  '
                        '${date.hour.toString().padLeft(2, '0')}:'
                        '${date.minute.toString().padLeft(2, '0')}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      controller.isRealtime
                          ? context.l10n.mode_realtime
                          : context.l10n.mode_expected,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InformationSectionHeader extends StatelessWidget {
  const _InformationSectionHeader({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, size: 15, color: accent),
        const SizedBox(width: 6),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: accent,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.05,
          ),
        ),
      ],
    );
  }
}

class _TelemetryRow extends StatelessWidget {
  const _TelemetryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.outline.withValues(alpha: 0.32),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

String _latText(double value) =>
    '${value.abs().toStringAsFixed(2)}°${value >= 0 ? 'N' : 'S'}';
String _lonText(double value) =>
    '${value.abs().toStringAsFixed(2)}°${value >= 0 ? 'E' : 'W'}';
String _timezoneText(double value) =>
    '${value >= 0 ? '+' : ''}${value.toStringAsFixed(value % 1 == 0 ? 0 : 2)}';

double _solarCosine(double latitude, double longitude, SubsolarPoint subsolar) {
  final lat = latitude * math.pi / 180;
  final lon = longitude * math.pi / 180;
  final subLat = subsolar.latitude * math.pi / 180;
  final subLon = subsolar.longitude * math.pi / 180;
  return math.sin(lat) * math.sin(subLat) +
      math.cos(lat) * math.cos(subLat) * math.cos(lon - subLon);
}

class _ResizableGlobeViewport extends StatefulWidget {
  const _ResizableGlobeViewport({
    required this.subsolar,
    required this.observer,
    this.eclipse,
    required this.targetHeight,
  });

  final SubsolarPoint subsolar;
  final ObserverPlace observer;
  final EclipseMapState? eclipse;
  final double targetHeight;

  @override
  State<_ResizableGlobeViewport> createState() =>
      _ResizableGlobeViewportState();
}

class _ResizableGlobeViewportState extends State<_ResizableGlobeViewport> {
  Timer? _debounceTimer;
  bool _isResizing = false;
  Size? _lastSize;
  Size? _settledSize;
  bool _rendererReleased = true;
  bool _globeAttached = false;
  bool _tabActive = false;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _checkSizeChange(Size currentSize) {
    if (currentSize.width <= 0 || currentSize.height <= 0) return;
    if (_lastSize == null) {
      _lastSize = currentSize;
      _settledSize = currentSize;
      if (_tabActive) _attachGlobe();
      return;
    }

    if ((_lastSize!.width - currentSize.width).abs() > 2.0 ||
        (_lastSize!.height - currentSize.height).abs() > 2.0) {
      _lastSize = currentSize;
      if (!_isResizing) {
        _isResizing = true;
        _globeAttached = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      }
      _debounceTimer?.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 280), () {
        if (mounted) {
          setState(() {
            _isResizing = false;
            _settledSize = currentSize;
            if (_tabActive && _rendererReleased) _attachGlobe();
          });
        }
      });
    }
  }

  void _attachGlobe() {
    _globeAttached = true;
    _rendererReleased = false;
  }

  void _handleRendererReleased() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _rendererReleased = true;
        if (_tabActive && !_isResizing && _settledSize != null) {
          _attachGlobe();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isTabActive = ActiveTabScope.of(context);
    _tabActive = isTabActive;
    return LayoutBuilder(
      builder: (context, constraints) {
        final currentSize = Size(constraints.maxWidth, widget.targetHeight);
        _checkSizeChange(currentSize);

        final targetSize = _settledSize ?? currentSize;

        if (!isTabActive) {
          _globeAttached = false;
          return SizedBox(
            height: widget.targetHeight,
            child: const ColoredBox(color: Color(0xFF030912)),
          );
        }

        if (!_isResizing &&
            !_globeAttached &&
            _rendererReleased &&
            _settledSize != null) {
          _attachGlobe();
        }

        if (_isResizing || _settledSize == null || !_globeAttached) {
          return SizedBox(
            height: widget.targetHeight,
            child: _GlobeResizeLoader(size: currentSize),
          );
        }

        return SizedBox(
          height: widget.targetHeight,
          child: ScientificGlobe(
            key: ValueKey(
              'scientific_globe_${targetSize.width.toInt()}x${targetSize.height.toInt()}',
            ),
            renderSize: targetSize,
            subsolar: widget.subsolar,
            observer: widget.observer,
            eclipse: widget.eclipse,
            onRendererReleased: _handleRendererReleased,
          ),
        );
      },
    );
  }
}

class _GlobeResizeLoader extends StatelessWidget {
  const _GlobeResizeLoader({required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      height: size.height,
      color: const Color(0xFF030912),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.0,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
                Icon(Icons.public_rounded, color: accent, size: 32),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: accent.withValues(alpha: 0.38)),
              ),
              child: Text(
                '${size.width.toInt()} × ${size.height.toInt()} px',
                style: TextStyle(
                  color: accent,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.l10n.rendering_paused,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
