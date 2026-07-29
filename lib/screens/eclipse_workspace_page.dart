import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/eclipse_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../ui/app_theme.dart';
import '../ui/eclipse_visualizations.dart';
import '../ui/v2_visualizations.dart';

class EclipseWorkspaceSession {
  final List<EclipseWorkspaceTab> tabs = [];
  int activeIndex = -1;

  EclipseWorkspaceTab? get active =>
      activeIndex >= 0 && activeIndex < tabs.length ? tabs[activeIndex] : null;

  int open(EclipseEvent event, double timezone) {
    final existing = tabs.indexWhere((tab) => tab.event == event);
    if (existing >= 0) {
      activeIndex = existing;
      return existing;
    }
    tabs.add(
      EclipseWorkspaceTab(
        event: event,
        lastViewedTime: event.localMaximum(timezone),
      ),
    );
    activeIndex = tabs.length - 1;
    return activeIndex;
  }

  void close(int index) {
    if (index < 0 || index >= tabs.length) return;
    tabs.removeAt(index);
    if (tabs.isEmpty) {
      activeIndex = -1;
    } else if (activeIndex > index) {
      activeIndex--;
    } else if (activeIndex >= tabs.length) {
      activeIndex = tabs.length - 1;
    }
  }
}

class EclipseWorkspaceTab {
  EclipseWorkspaceTab({
    required this.event,
    required this.lastViewedTime,
    this.section = EclipseWorkspaceSection.overview,
    this.overlaySurfaceLimits = false,
  });

  final EclipseEvent event;
  AstroDateTime lastViewedTime;
  EclipseWorkspaceSection section;
  bool overlaySurfaceLimits;
}

enum EclipseWorkspaceSection {
  overview,
  lunarSimulation,
  visibility,
  bessel,
  surface,
  analysisData,
}

class EclipseWorkspacePage extends StatefulWidget {
  const EclipseWorkspacePage({
    super.key,
    required this.controller,
    required this.session,
    this.openFinder = false,
  });

  final AppController controller;
  final EclipseWorkspaceSession session;
  final bool openFinder;

  @override
  State<EclipseWorkspacePage> createState() => _EclipseWorkspacePageState();
}

class _EclipseWorkspacePageState extends State<EclipseWorkspacePage> {
  late bool _showFinder;

  @override
  void initState() {
    super.initState();
    _showFinder = widget.openFinder || widget.session.tabs.isEmpty;
  }

  void _openEvent(EclipseEvent event) {
    setState(() {
      widget.session.open(event, widget.controller.place.timezone);
    });
    widget.controller.jumpToEclipse(event);
  }

  void _activate(int index) {
    if (index < 0 || index >= widget.session.tabs.length) return;
    final tab = widget.session.tabs[index];
    setState(() {
      widget.session.activeIndex = index;
      _showFinder = false;
    });
    widget.controller.selectDate(tab.lastViewedTime);
  }

  void _close(int index) {
    final wasActive = widget.session.activeIndex == index;
    setState(() {
      widget.session.close(index);
      if (widget.session.tabs.isEmpty) _showFinder = true;
    });
    if (wasActive && widget.session.active != null) {
      widget.controller.selectDate(widget.session.active!.lastViewedTime);
    }
  }

  void _showTabManager() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 12, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.workspaceOpenEclipses,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.eclipse_finder,
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              setState(() => _showFinder = true);
                            },
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: ReorderableListView.builder(
                        shrinkWrap: true,
                        itemCount: widget.session.tabs.length,
                        onReorderItem: (oldIndex, newIndex) {
                          setState(() {
                            final activeTab = widget.session.active;
                            final moved = widget.session.tabs.removeAt(
                              oldIndex,
                            );
                            widget.session.tabs.insert(newIndex, moved);
                            widget.session.activeIndex = activeTab == null
                                ? -1
                                : widget.session.tabs.indexOf(activeTab);
                          });
                          setSheetState(() {});
                        },
                        itemBuilder: (context, index) {
                          final tab = widget.session.tabs[index];
                          final selected = index == widget.session.activeIndex;
                          return ListTile(
                            key: ObjectKey(tab),
                            selected: selected,
                            leading: Icon(
                              tab.event.kind == EclipseKind.solar
                                  ? Icons.brightness_5_rounded
                                  : Icons.nightlight_round,
                              color: tab.event.kind == EclipseKind.solar
                                  ? AppColors.sun
                                  : const Color(0xFFC6A7F1),
                            ),
                            title: Text(_tabTitle(context, tab.event)),
                            subtitle: Text(
                              _eventDate(
                                tab.event,
                                widget.controller.place.timezone,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _activate(index);
                            },
                            trailing: IconButton(
                              tooltip: context.l10n.workspaceCloseTab,
                              onPressed: () {
                                _close(index);
                                if (widget.session.tabs.isEmpty &&
                                    sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                } else {
                                  setSheetState(() {});
                                }
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final activeTab = widget.session.active;
        if (activeTab != null) {
          final selected = widget.controller.selected;
          final jdUt =
              selected.toJ2000() - widget.controller.place.timezone / 24;
          if (activeTab.event.contains(jdUt)) {
            activeTab.lastViewedTime = selected;
          }
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 700;
            return Scaffold(
              appBar: AppBar(
                title: Text(
                  _showFinder || activeTab == null
                      ? context.l10n.workspaceFinderTitle
                      : _tabTitle(context, activeTab.event),
                ),
                actions: [
                  if (!_showFinder && activeTab != null && compact)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Badge(
                        label: Text('${widget.session.tabs.length}'),
                        child: IconButton(
                          tooltip: context.l10n.workspaceManageTabs,
                          onPressed: _showTabManager,
                          icon: const Icon(Icons.tab_rounded),
                        ),
                      ),
                    ),
                  if (!_showFinder && !compact)
                    IconButton(
                      tooltip: context.l10n.eclipse_finder,
                      onPressed: () => setState(() => _showFinder = true),
                      icon: const Icon(Icons.add_rounded),
                    ),
                ],
              ),
              body: _showFinder || activeTab == null
                  ? EclipseFinderPanel(
                      controller: widget.controller,
                      session: widget.session,
                      onOpen: _openEvent,
                      onShowWorkspace: () {
                        setState(() => _showFinder = false);
                        final tab = widget.session.active;
                        if (tab != null) {
                          widget.controller.selectDate(tab.lastViewedTime);
                        }
                      },
                    )
                  : Column(
                      children: [
                        if (!compact)
                          EclipseEventTabStrip(
                            session: widget.session,
                            timezone: widget.controller.place.timezone,
                            onActivate: _activate,
                            onClose: _close,
                            onAdd: () => setState(() => _showFinder = true),
                          ),
                        Expanded(
                          child: _EventWorkspace(
                            controller: widget.controller,
                            tab: activeTab,
                            compact: compact,
                            onSectionChanged: (section) {
                              setState(() => activeTab.section = section);
                            },
                          ),
                        ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}

enum _EclipseFilter { all, solar, lunar }

class EclipseFinderPanel extends StatefulWidget {
  const EclipseFinderPanel({
    super.key,
    required this.controller,
    required this.session,
    required this.onOpen,
    required this.onShowWorkspace,
  });

  final AppController controller;
  final EclipseWorkspaceSession session;
  final ValueChanged<EclipseEvent> onOpen;
  final VoidCallback onShowWorkspace;

  @override
  State<EclipseFinderPanel> createState() => _EclipseFinderState();
}

class _EclipseFinderState extends State<EclipseFinderPanel> {
  static const _engine = EclipseEngine();
  late final TextEditingController _yearController;
  late final TextEditingController _monthController;
  late final TextEditingController _countController;
  _EclipseFilter _filter = _EclipseFilter.all;
  List<EclipseEvent> _results = const [];
  bool _calculating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final selected = widget.controller.selected;
    _yearController = TextEditingController(text: '${selected.year}');
    _monthController = TextEditingController(text: '${selected.month}');
    _countController = TextEditingController(text: '240');
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _countController.dispose();
    super.dispose();
  }

  Future<void> _calculate() async {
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
      setState(() => _error = context.l10n.error_search_range);
      return;
    }
    setState(() {
      _calculating = true;
      _error = null;
    });
    final kind = switch (_filter) {
      _EclipseFilter.all => null,
      _EclipseFilter.solar => EclipseKind.solar,
      _EclipseFilter.lunar => EclipseKind.lunar,
    };
    final result = await _engine.searchEclipsesParallel(
      AstroDateTime(year, month, 1),
      count,
      timezone: widget.controller.place.timezone,
      kind: kind,
    );
    if (!mounted) return;
    setState(() {
      _calculating = false;
      _results = result;
      if (result.isEmpty) _error = context.l10n.error_no_eclipses_found;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 700;
        final veryCompact = constraints.maxWidth < 430;
        final accent = _secondaryNavColor(context);
        return Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 12 : 16,
                  12,
                  compact ? 12 : 16,
                  12,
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
                            color: accent.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            Icons.manage_search_rounded,
                            size: 20,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.workspaceFinderTitle,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                              Text(
                                context.l10n.workspaceCalculationHint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (!veryCompact)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: accent.withValues(alpha: 0.35),
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              context.l10n.workspaceAlgorithmBadge,
                              style: TextStyle(
                                color: accent,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _SearchNumberField(
                          controller: _yearController,
                          label: context.l10n.year_label,
                          width: compact ? 98 : 108,
                        ),
                        _SearchNumberField(
                          controller: _monthController,
                          label: context.l10n.month_label,
                          width: 76,
                        ),
                        _SearchNumberField(
                          controller: _countController,
                          label: context.l10n.workspaceLunations,
                          width: 98,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (compact) ...[
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<_EclipseFilter>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: _EclipseFilter.all,
                              label: Text(context.l10n.workspaceAll),
                            ),
                            ButtonSegment(
                              value: _EclipseFilter.solar,
                              label: Text(context.l10n.workspaceSolar),
                            ),
                            ButtonSegment(
                              value: _EclipseFilter.lunar,
                              label: Text(context.l10n.workspaceLunar),
                            ),
                          ],
                          selected: {_filter},
                          onSelectionChanged: (value) {
                            setState(() => _filter = value.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: _calculating ? null : _calculate,
                          icon: _calculating
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.manage_search_rounded,
                                  size: 18,
                                ),
                          label: Text(context.l10n.workspaceCalculate),
                        ),
                      ),
                    ] else
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<_EclipseFilter>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                  value: _EclipseFilter.all,
                                  label: Text(context.l10n.workspaceAll),
                                ),
                                ButtonSegment(
                                  value: _EclipseFilter.solar,
                                  label: Text(context.l10n.workspaceSolar),
                                ),
                                ButtonSegment(
                                  value: _EclipseFilter.lunar,
                                  label: Text(context.l10n.workspaceLunar),
                                ),
                              ],
                              selected: {_filter},
                              onSelectionChanged: (value) {
                                setState(() => _filter = value.first);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                            ),
                            onPressed: _calculating ? null : _calculate,
                            icon: _calculating
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.manage_search_rounded,
                                    size: 18,
                                  ),
                            label: Text(context.l10n.workspaceCalculate),
                          ),
                        ],
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_results.isNotEmpty)
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  border: Border(
                    bottom: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.functions_rounded, size: 17, color: accent),
                    const SizedBox(width: 7),
                    Text(
                      context.l10n.workspaceResultCount(_results.length),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    if (widget.session.tabs.isNotEmpty)
                      Text(
                        context.l10n.workspaceViewOpen(
                          widget.session.tabs.length,
                        ),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                  ],
                ),
              ),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_outlined,
                              size: 52,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              context.l10n.workspaceAlgorithmEmpty,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 8 : 10,
                        8,
                        compact ? 8 : 10,
                        72,
                      ),
                      itemCount: _results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 5),
                      itemBuilder: (context, index) {
                        final event = _results[index];
                        final isOpen = widget.session.tabs.any(
                          (tab) => tab.event == event,
                        );
                        return _EclipseResultCard(
                          event: event,
                          timezone: widget.controller.place.timezone,
                          isOpen: isOpen,
                          onOpen: () => widget.onOpen(event),
                        );
                      },
                    ),
            ),
            if (widget.session.tabs.isNotEmpty)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  child: FilledButton.tonalIcon(
                    onPressed: widget.onShowWorkspace,
                    icon: const Icon(Icons.tab_rounded),
                    label: Text(
                      context.l10n.workspaceViewOpen(
                        widget.session.tabs.length,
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
}

class _SearchNumberField extends StatelessWidget {
  const _SearchNumberField({
    required this.controller,
    required this.label,
    required this.width,
  });

  final TextEditingController controller;
  final String label;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(signed: true),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

class _EclipseResultCard extends StatelessWidget {
  const _EclipseResultCard({
    required this.event,
    required this.timezone,
    required this.isOpen,
    required this.onOpen,
  });

  final EclipseEvent event;
  final double timezone;
  final bool isOpen;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final color = event.kind == EclipseKind.solar
        ? AppColors.sun
        : const Color(0xFFC6A7F1);
    final scheme = Theme.of(context).colorScheme;
    final duration = event.endJdUt > event.startJdUt
        ? _duration((event.endJdUt - event.startJdUt) * 86400)
        : '—';
    return Material(
      color: isOpen
          ? _secondaryNavColor(context).withValues(alpha: 0.08)
          : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isOpen
              ? _secondaryNavColor(context).withValues(alpha: 0.42)
              : scheme.outlineVariant.withValues(alpha: 0.72),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(width: 3, color: color),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 6, 9),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    event.kind == EclipseKind.solar
                        ? Icons.brightness_5_rounded
                        : Icons.nightlight_round,
                    size: 18,
                    color: color,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.translateEclipseEvent(event),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _eventDate(event, timezone),
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 10,
                        runSpacing: 3,
                        children: [
                          _ResultMetric(
                            label: context.l10n.eclipse_magnitude,
                            value: event.magnitude.toStringAsFixed(3),
                          ),
                          _ResultMetric(
                            label: 'γ',
                            value: event.gamma.toStringAsFixed(4),
                          ),
                          _ResultMetric(
                            label: context.l10n.workspaceEventDuration,
                            value: duration,
                          ),
                          if (event.latitude.isFinite &&
                              event.longitude.isFinite)
                            _ResultMetric(
                              label: 'MAX',
                              value:
                                  '${_lat(event.latitude)}  ${_lon(event.longitude)}',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: isOpen
                    ? context.l10n.workspaceSwitch
                    : context.l10n.workspaceNewTab,
                visualDensity: VisualDensity.compact,
                onPressed: onOpen,
                icon: Icon(
                  isOpen ? Icons.tab_rounded : Icons.add_rounded,
                  size: 19,
                  color: isOpen ? _secondaryNavColor(context) : null,
                ),
              ),
              const SizedBox(width: 3),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      style: Theme.of(context).textTheme.labelSmall,
    );
  }
}

class EclipseEventTabStrip extends StatelessWidget {
  const EclipseEventTabStrip({
    super.key,
    required this.session,
    required this.timezone,
    required this.onActivate,
    required this.onClose,
    required this.onAdd,
  });

  final EclipseWorkspaceSession session;
  final double timezone;
  final ValueChanged<int> onActivate;
  final ValueChanged<int> onClose;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final secondaryColor = _secondaryNavColor(context);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: session.tabs.length,
                itemBuilder: (context, index) {
                  final tab = session.tabs[index];
                  final selected = index == session.activeIndex;
                  return InkWell(
                    onTap: () => onActivate(index),
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 180,
                        maxWidth: 260,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? Theme.of(context).colorScheme.surface
                            : Colors.transparent,
                        border: Border(
                          bottom: BorderSide(
                            width: 3,
                            color: selected
                                ? secondaryColor
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.only(left: 14),
                      child: Row(
                        children: [
                          Icon(
                            tab.event.kind == EclipseKind.solar
                                ? Icons.brightness_5_rounded
                                : Icons.nightlight_round,
                            size: 17,
                            color: selected ? secondaryColor : null,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_eventDate(tab.event, timezone).substring(0, 10)} '
                              '${context.l10n.translateEclipseEvent(tab.event)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected ? secondaryColor : null,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.workspaceCloseTab,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => onClose(index),
                            icon: const Icon(Icons.close_rounded, size: 17),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            IconButton(
              tooltip: context.l10n.eclipse_finder,
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class EclipseWorkspacePane extends StatefulWidget {
  const EclipseWorkspacePane({
    super.key,
    required this.controller,
    required this.session,
    required this.onShowEarth,
    required this.onFind,
    this.showTabStrip = true,
  });

  final AppController controller;
  final EclipseWorkspaceSession session;
  final VoidCallback onShowEarth;
  final VoidCallback onFind;
  final bool showTabStrip;

  @override
  State<EclipseWorkspacePane> createState() => _EclipseWorkspacePaneState();
}

class _EclipseWorkspacePaneState extends State<EclipseWorkspacePane> {
  void _activate(int index) {
    if (index < 0 || index >= widget.session.tabs.length) return;
    setState(() => widget.session.activeIndex = index);
    widget.controller.selectDate(widget.session.tabs[index].lastViewedTime);
  }

  void _close(int index) {
    final wasActive = widget.session.activeIndex == index;
    setState(() => widget.session.close(index));
    if (widget.session.tabs.isEmpty) {
      widget.onShowEarth();
    } else if (wasActive) {
      widget.controller.selectDate(widget.session.active!.lastViewedTime);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tab = widget.session.active;
    if (tab == null) {
      return Center(
        child: FilledButton.tonalIcon(
          onPressed: widget.onShowEarth,
          icon: const Icon(Icons.public_rounded),
          label: Text(context.l10n.workspaceEarth),
        ),
      );
    }
    final selected = widget.controller.selected;
    final jdUt = selected.toJ2000() - widget.controller.place.timezone / 24;
    if (tab.event.contains(jdUt)) tab.lastViewedTime = selected;
    return Column(
      children: [
        if (widget.showTabStrip)
          EclipseEventTabStrip(
            session: widget.session,
            timezone: widget.controller.place.timezone,
            onActivate: _activate,
            onClose: _close,
            onAdd: widget.onFind,
          ),
        Expanded(
          child: _EventWorkspace(
            controller: widget.controller,
            tab: tab,
            compact: false,
            onSectionChanged: (section) {
              setState(() => tab.section = section);
            },
          ),
        ),
      ],
    );
  }
}

class _EventWorkspace extends StatelessWidget {
  const _EventWorkspace({
    required this.controller,
    required this.tab,
    required this.compact,
    required this.onSectionChanged,
  });

  final AppController controller;
  final EclipseWorkspaceTab tab;
  final bool compact;
  final ValueChanged<EclipseWorkspaceSection> onSectionChanged;

  @override
  Widget build(BuildContext context) {
    final secondaryColor = _secondaryNavColor(context);
    final sections = _sectionsFor(tab.event);
    if (!sections.contains(tab.section)) {
      tab.section = EclipseWorkspaceSection.overview;
    }
    final content = _EventSectionContent(controller: controller, tab: tab);
    if (compact) {
      return Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: DropdownButtonFormField<EclipseWorkspaceSection>(
                initialValue: tab.section,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: secondaryColor,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  labelText: context.l10n.workspaceEventWorkspace,
                  labelStyle: TextStyle(color: secondaryColor),
                  prefixIcon: Icon(
                    _sectionIcon(tab.section),
                    color: secondaryColor,
                  ),
                  isDense: true,
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: secondaryColor.withValues(alpha: 0.42),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: secondaryColor, width: 1.5),
                  ),
                ),
                items: [
                  for (final section in sections)
                    DropdownMenuItem(
                      value: section,
                      child: Text(_sectionLabel(context, section)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onSectionChanged(value);
                },
              ),
            ),
          ),
          Expanded(child: content),
        ],
      );
    }
    return Row(
      children: [
        Theme(
          data: Theme.of(context).copyWith(
            navigationRailTheme: NavigationRailThemeData(
              minWidth: 72,
              minExtendedWidth: 190,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerLow,
              indicatorColor: secondaryColor.withValues(alpha: 0.17),
              selectedIconTheme: IconThemeData(color: secondaryColor),
              selectedLabelTextStyle: TextStyle(
                color: secondaryColor,
                fontWeight: FontWeight.w800,
              ),
              unselectedIconTheme: IconThemeData(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          child: NavigationRail(
            extended: true,
            minExtendedWidth: 190,
            selectedIndex: sections.indexOf(tab.section),
            onDestinationSelected: (index) {
              onSectionChanged(sections[index]);
            },
            destinations: [
              for (final section in sections)
                NavigationRailDestination(
                  icon: Icon(_sectionIcon(section)),
                  label: Text(_sectionLabel(context, section)),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: content),
      ],
    );
  }
}

class _EventSectionContent extends StatelessWidget {
  const _EventSectionContent({required this.controller, required this.tab});

  final AppController controller;
  final EclipseWorkspaceTab tab;

  @override
  Widget build(BuildContext context) {
    return switch (tab.section) {
      EclipseWorkspaceSection.overview => _OverviewSection(
        controller: controller,
        event: tab.event,
      ),
      EclipseWorkspaceSection.visibility => _VisibilitySection(
        controller: controller,
        tab: tab,
      ),
      EclipseWorkspaceSection.lunarSimulation => _LunarSimulationSection(
        controller: controller,
        event: tab.event,
      ),
      EclipseWorkspaceSection.bessel => _SolarBesselSection(event: tab.event),
      EclipseWorkspaceSection.surface => _SolarSurfaceSection(event: tab.event),
      EclipseWorkspaceSection.analysisData => _AnalysisDataSection(
        event: tab.event,
        timezone: controller.place.timezone,
      ),
    };
  }
}

class _OverviewSection extends StatelessWidget {
  const _OverviewSection({required this.controller, required this.event});

  final AppController controller;
  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    final timezone = controller.place.timezone;
    final selectedJd = controller.selected.toJ2000() - timezone / 24;
    final progress =
        ((selectedJd - event.startJdUt) / (event.endJdUt - event.startJdUt))
            .clamp(0.0, 1.0);
    final localMetrics = _localObservationMetrics(context, controller, event);
    final telemetry = <(String, String)>[
      (context.l10n.eclipse_magnitude, event.magnitude.toStringAsFixed(4)),
      ('γ', event.gamma.toStringAsFixed(4)),
      (
        context.l10n.earth_moon_distance,
        '${event.moonDistanceKm.toStringAsFixed(0)} km',
      ),
      (
        context.l10n.workspaceEventDuration,
        _duration((event.endJdUt - event.startJdUt) * 86400),
      ),
      if (event.kind == EclipseKind.solar) ...[
        (
          context.l10n.path_width,
          event.pathWidthKm > 0
              ? '${event.pathWidthKm.toStringAsFixed(0)} km'
              : '—',
        ),
        (
          context.l10n.central_duration,
          _duration(event.centralDurationSeconds),
        ),
      ] else ...[
        (
          context.l10n.workspaceUmbralMagnitude,
          event.lunarUmbralMagnitude.toStringAsFixed(4),
        ),
        (
          context.l10n.workspacePenumbralMagnitude,
          event.lunarPenumbralMagnitude.toStringAsFixed(4),
        ),
        (
          context.l10n.workspacePartialDuration,
          _duration(event.partialDurationSeconds),
        ),
        (
          context.l10n.workspaceTotalityDuration,
          _duration(event.totalityDurationSeconds),
        ),
      ],
      ...localMetrics,
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _EventHero(event: event, timezone: timezone),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final process = _ProcessInstrumentPanel(
              controller: controller,
              event: event,
              timezone: timezone,
              progress: progress,
            );
            final metrics = _ScienceTelemetryPanel(metrics: telemetry);
            if (constraints.maxWidth >= 820) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: process),
                  const SizedBox(width: 12),
                  Expanded(flex: 4, child: metrics),
                ],
              );
            }
            return Column(
              children: [process, const SizedBox(height: 12), metrics],
            );
          },
        ),
        if (controller.eclipseMapState == null) ...[
          const SizedBox(height: 8),
          Text(
            context.l10n.workspaceLocalObservationHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

List<(String, String)> _localObservationMetrics(
  BuildContext context,
  AppController controller,
  EclipseEvent event,
) {
  final state = controller.eclipseMapState;
  final latitude = controller.place.latitude;
  final longitude = controller.place.longitude;
  final metrics = <(String, String)>[
    (
      context.l10n.workspaceObserver,
      '${controller.place.name} · ${_lat(latitude)} ${_lon(longitude)}',
    ),
  ];
  if (event.kind == EclipseKind.solar && state != null) {
    final visibility = state.solarVisibility(latitude, longitude);
    metrics.addAll([
      (
        context.l10n.observer_magnitude,
        visibility.magnitude.toStringAsFixed(4),
      ),
      (
        context.l10n.observer_obscuration,
        '${(visibility.obscuration * 100).toStringAsFixed(2)}%',
      ),
      (
        context.l10n.solar_altitude,
        '${(visibility.altitude * 180 / math.pi).toStringAsFixed(1)}°',
      ),
      (
        context.l10n.solar_azimuth,
        '${(visibility.azimuth * 180 / math.pi).toStringAsFixed(1)}°',
      ),
    ]);
  } else if (event.kind == EclipseKind.lunar && state != null) {
    final visibility = state.lunarVisibility(latitude, longitude);
    metrics.addAll([
      (
        context.l10n.workspaceCurrentlyVisible,
        visibility.isVisible
            ? context.l10n.workspaceVisible
            : context.l10n.workspaceNotVisible,
      ),
      (
        context.l10n.lunar_altitude,
        '${(visibility.altitude * 180 / math.pi).toStringAsFixed(1)}°',
      ),
      (
        context.l10n.workspaceMoonAzimuth,
        '${(visibility.azimuth * 180 / math.pi).toStringAsFixed(1)}°',
      ),
      (
        context.l10n.workspaceMoonDistance,
        '${visibility.distanceKm.toStringAsFixed(0)} km',
      ),
      (
        context.l10n.workspaceUmbralMagnitude,
        state.instantUmbralMagnitude.toStringAsFixed(4),
      ),
      (
        context.l10n.workspacePenumbralMagnitude,
        state.instantPenumbralMagnitude.toStringAsFixed(4),
      ),
    ]);
  }
  return metrics;
}

class _ProcessInstrumentPanel extends StatelessWidget {
  const _ProcessInstrumentPanel({
    required this.controller,
    required this.event,
    required this.timezone,
    required this.progress,
  });

  final AppController controller;
  final EclipseEvent event;
  final double timezone;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final accent = _secondaryNavColor(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.timeline_rounded, size: 18, color: accent),
                const SizedBox(width: 7),
                Text(
                  context.l10n.workspaceEclipseProcess,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${(progress * 100).toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _ContactTimeline(
              event: event,
              timezone: timezone,
              selectedJdUt: controller.selected.toJ2000() - timezone / 24,
              onContactSelected: (contact) {
                controller.selectDate(event.localTime(contact.jdUt, timezone));
              },
            ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: accent,
                thumbColor: accent,
                overlayColor: accent.withValues(alpha: 0.12),
                trackHeight: 3,
              ),
              child: Slider(
                value: progress,
                onChanged: (value) {
                  final jdUt =
                      event.startJdUt +
                      value * (event.endJdUt - event.startJdUt);
                  controller.selectDate(
                    AstroDateTime.fromJ2000(jdUt + timezone / 24),
                  );
                },
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _dateTime(controller.selected),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScienceTelemetryPanel extends StatelessWidget {
  const _ScienceTelemetryPanel({required this.metrics});

  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    final accent = _secondaryNavColor(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.sensors_rounded, size: 18, color: accent),
                const SizedBox(width: 7),
                Text(
                  context.l10n.workspaceLocalObservation,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (var index = 0; index < metrics.length; index++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  border: index == metrics.length - 1
                      ? null
                      : Border(
                          bottom: BorderSide(
                            color: Theme.of(
                              context,
                            ).colorScheme.outlineVariant.withValues(alpha: 0.7),
                          ),
                        ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        metrics[index].$1,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        metrics[index].$2,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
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

class _LunarSimulationSection extends StatelessWidget {
  const _LunarSimulationSection({
    required this.controller,
    required this.event,
  });

  final AppController controller;
  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    final timezone = controller.place.timezone;
    final selectedJdUt = controller.selected.toJ2000() - timezone / 24;
    final sampleJdUt = selectedJdUt.clamp(event.startJdUt, event.endJdUt);
    final state = const EclipseEngine().mapStateAtJdUt(event, sampleJdUt);
    final phase = _lunarPhaseLabel(context, state);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Icon(Icons.view_in_ar_rounded, color: _secondaryNavColor(context)),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.workspaceLunarSimulation,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    context.l10n.workspaceLunarSimulationHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 460,
          child: _LunarShadowDiagram(event: event, state: state),
        ),
        const SizedBox(height: 12),
        _MetricGrid(
          metrics: [
            (context.l10n.workspaceLunarPhase, phase),
            (
              context.l10n.workspaceUmbralMagnitude,
              state?.instantUmbralMagnitude.toStringAsFixed(4) ?? '—',
            ),
            (
              context.l10n.workspacePenumbralMagnitude,
              state?.instantPenumbralMagnitude.toStringAsFixed(4) ?? '—',
            ),
            (
              context.l10n.workspaceMoonShadowDistance,
              state == null
                  ? '—'
                  : '${state.lunarShadowSeparationKm.toStringAsFixed(1)} km',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _ProcessInstrumentPanel(
          controller: controller,
          event: event,
          timezone: timezone,
          progress:
              ((sampleJdUt - event.startJdUt) /
                      (event.endJdUt - event.startJdUt))
                  .clamp(0.0, 1.0),
        ),
      ],
    );
  }
}

String _lunarPhaseLabel(BuildContext context, EclipseMapState? state) {
  if (state == null || state.instantPenumbralMagnitude <= 0) {
    return context.l10n.workspaceOutsideEclipse;
  }
  if (state.instantUmbralMagnitude >= 1) {
    return context.l10n.workspaceTotalPhase;
  }
  if (state.instantUmbralMagnitude > 0) {
    return context.l10n.workspacePartialPhase;
  }
  return context.l10n.workspacePenumbralPhase;
}

class _VisibilitySection extends StatefulWidget {
  const _VisibilitySection({required this.controller, required this.tab});

  final AppController controller;
  final EclipseWorkspaceTab tab;

  @override
  State<_VisibilitySection> createState() => _VisibilitySectionState();
}

class _VisibilitySectionState extends State<_VisibilitySection> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final event = widget.tab.event;
    final state = controller.eclipseMapState;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          event.kind == EclipseKind.solar
              ? context.l10n.workspaceGlobalSolarVisibility
              : context.l10n.workspaceGlobalLunarVisibility,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (event.kind == EclipseKind.solar) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilterChip(
              avatar: const Icon(Icons.layers_outlined, size: 18),
              label: Text(context.l10n.workspaceOverlaySurfaceLimits),
              selected: widget.tab.overlaySurfaceLimits,
              onSelected: (value) {
                setState(() => widget.tab.overlaySurfaceLimits = value);
              },
            ),
          ),
        ],
        const SizedBox(height: 14),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              DaylightMap(
                subsolar: controller.subsolarPoint,
                observer: controller.place,
                eclipse: state,
                onPointSelected: (_, _) {},
              ),
              if (event.kind == EclipseKind.solar &&
                  widget.tab.overlaySurfaceLimits)
                Positioned.fill(
                  child: SolarEclipseBoundaryOverlay(event: event),
                ),
            ],
          ),
        ),
        if (event.kind == EclipseKind.lunar && state != null) ...[
          const SizedBox(height: 12),
          _MetricGrid(
            metrics: [
              (
                context.l10n.workspaceUmbralMagnitude,
                state.instantUmbralMagnitude.toStringAsFixed(4),
              ),
              (
                context.l10n.workspacePenumbralMagnitude,
                state.instantPenumbralMagnitude.toStringAsFixed(4),
              ),
              (
                context.l10n.sublunar_point_label,
                '${_lat(state.subLunarLatitude)} '
                    '${_lon(state.subLunarLongitude)}',
              ),
              (
                context.l10n.workspaceMoonShadowDistance,
                '${state.lunarShadowSeparationKm.toStringAsFixed(1)} km',
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(
          event.kind == EclipseKind.solar
              ? context.l10n.workspaceSolarVisibilityHint
              : context.l10n.workspaceLunarVisibilityHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _SolarBesselSection extends StatelessWidget {
  const _SolarBesselSection({required this.event});

  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [SolarBesselOverview(event: event)],
    );
  }
}

class _SolarSurfaceSection extends StatelessWidget {
  const _SolarSurfaceSection({required this.event});

  final EclipseEvent event;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [SolarSurfaceLimits(event: event)],
    );
  }
}

class _AnalysisDataSection extends StatelessWidget {
  const _AnalysisDataSection({required this.event, required this.timezone});

  final EclipseEvent event;
  final double timezone;

  @override
  Widget build(BuildContext context) {
    if (event.kind == EclipseKind.solar) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [SolarEclipseDataDetails(event: event)],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          context.l10n.workspaceLunarShadowGeometry,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 14),
        _MetricGrid(
          metrics: [
            (
              context.l10n.workspaceUmbralMagnitude,
              event.lunarUmbralMagnitude.toStringAsFixed(4),
            ),
            (
              context.l10n.workspacePenumbralMagnitude,
              event.lunarPenumbralMagnitude.toStringAsFixed(4),
            ),
            (
              context.l10n.workspacePenumbralRadius,
              '${event.penumbraRadiusEarths.toStringAsFixed(4)} R⊕ · '
                  '${event.penumbraRadiusKm.toStringAsFixed(1)} km',
            ),
            (
              context.l10n.workspaceUmbralRadius,
              '${event.umbraRadiusEarths.toStringAsFixed(4)} R⊕ · '
                  '${event.umbraRadiusKm.toStringAsFixed(1)} km',
            ),
            (
              context.l10n.workspaceShadowAxisDistance,
              '${event.gamma.toStringAsFixed(4)} R⊕ · '
                  '${event.shadowAxisDistanceKm.toStringAsFixed(1)} km',
            ),
            (
              context.l10n.workspacePenumbralDuration,
              _duration(event.penumbralDurationSeconds),
            ),
            (
              context.l10n.workspacePartialDuration,
              _duration(event.partialDurationSeconds),
            ),
            (
              context.l10n.workspaceTotalityDuration,
              _duration(event.totalityDurationSeconds),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          context.l10n.workspaceAnalysisData,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        _MetricGrid(
          metrics: [
            ('JDE', event.maximumJde.toStringAsFixed(6)),
            ('γ', event.gamma.toStringAsFixed(6)),
            (
              context.l10n.eclipse_magnitude,
              event.magnitude.toStringAsFixed(6),
            ),
            (
              context.l10n.workspaceUmbralMagnitude,
              event.lunarUmbralMagnitude.toStringAsFixed(6),
            ),
            (
              context.l10n.workspacePenumbralMagnitude,
              event.lunarPenumbralMagnitude.toStringAsFixed(6),
            ),
            (
              context.l10n.earth_moon_distance,
              '${event.moonDistanceKm.toStringAsFixed(1)} km',
            ),
            (
              context.l10n.workspaceSunEarthDistance,
              '${event.sunDistanceKm.toStringAsFixed(1)} km',
            ),
            (
              context.l10n.workspaceMaximumLocation,
              '${_lat(event.latitude)} ${_lon(event.longitude)}',
            ),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                DataColumn(label: Text(context.l10n.code_column)),
                DataColumn(label: Text(context.l10n.event_column)),
                DataColumn(label: Text(context.l10n.mode_expected)),
                const DataColumn(label: Text('JDE'), numeric: true),
                DataColumn(
                  label: Text(context.l10n.workspaceOffsetFromMaximum),
                  numeric: true,
                ),
                DataColumn(
                  label: Text(context.l10n.workspaceInterval),
                  numeric: true,
                ),
              ],
              rows: [
                for (var index = 0; index < event.contacts.length; index++)
                  DataRow(
                    cells: [
                      DataCell(Text(event.contacts[index].code)),
                      DataCell(
                        Text(
                          context.l10n.translateEclipseContact(
                            event.contacts[index],
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          _dateTime(
                            event.localTime(
                              event.contacts[index].jdUt,
                              timezone,
                            ),
                          ),
                          style: const TextStyle(
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          event
                              .jde(event.contacts[index].jdUt)
                              .toStringAsFixed(6),
                        ),
                      ),
                      DataCell(
                        Text(
                          _signedDuration(
                            context,
                            (event.contacts[index].jdUt - event.maximumJdUt) *
                                86400,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          index == 0
                              ? '—'
                              : _duration(
                                  (event.contacts[index].jdUt -
                                          event.contacts[index - 1].jdUt) *
                                      86400,
                                ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EventHero extends StatelessWidget {
  const _EventHero({required this.event, required this.timezone});

  final EclipseEvent event;
  final double timezone;

  @override
  Widget build(BuildContext context) {
    final color = event.kind == EclipseKind.solar
        ? AppColors.sun
        : const Color(0xFFC6A7F1);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 10,
            bottom: 10,
            child: Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(4),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    event.kind == EclipseKind.solar
                        ? Icons.brightness_5_rounded
                        : Icons.nightlight_round,
                    size: 23,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              context.l10n.translateEclipseEvent(event),
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (event.typeCode.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                event.typeCode,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_eventDate(event, timezone)} · '
                        'UTC${_timezone(timezone)} · '
                        'JDE ${event.maximumJde.toStringAsFixed(5)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.metrics});

  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 520
            ? 2
            : 1;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metric.$1,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          metric.$2,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ContactTimeline extends StatelessWidget {
  const _ContactTimeline({
    required this.event,
    required this.timezone,
    this.selectedJdUt,
    this.onContactSelected,
  });

  final EclipseEvent event;
  final double timezone;
  final double? selectedJdUt;
  final ValueChanged<EclipseContact>? onContactSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < event.contacts.length; index++) ...[
            if (index > 0)
              Container(
                width: 30,
                height: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            Builder(
              builder: (context) {
                final contact = event.contacts[index];
                final selected =
                    selectedJdUt != null &&
                    (selectedJdUt! - contact.jdUt).abs() < 1 / 1440;
                final accent = _secondaryNavColor(context);
                return SizedBox(
                  width: 94,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: onContactSelected == null
                        ? null
                        : () => onContactSelected!(contact),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? accent.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: selected
                              ? accent.withValues(alpha: 0.55)
                              : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            contact.code,
                            style: TextStyle(
                              color: selected ? accent : null,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Icon(
                            contact.code == 'MAX'
                                ? Icons.adjust_rounded
                                : Icons.circle,
                            size: contact.code == 'MAX' ? 16 : 9,
                            color: selected
                                ? accent
                                : Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _time(event.localTime(contact.jdUt, timezone)),
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _LunarShadowDiagram extends StatelessWidget {
  const _LunarShadowDiagram({required this.event, this.state});

  final EclipseEvent event;
  final EclipseMapState? state;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _LunarShadowPainter(
          event: event,
          state: state,
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _LunarShadowPainter extends CustomPainter {
  const _LunarShadowPainter({
    required this.event,
    required this.state,
    required this.dark,
  });

  final EclipseEvent event;
  final EclipseMapState? state;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? const Color(0xFF030912) : const Color(0xFF182338),
    );
    final center = size.center(Offset.zero);
    final penumbra = math.min(size.height * 0.34, size.width * 0.25);
    final ratio = event.penumbraRadiusEarths <= 0
        ? 0.58
        : (event.umbraRadiusEarths / event.penumbraRadiusEarths).clamp(
            0.25,
            0.85,
          );
    final umbra = penumbra * ratio;
    canvas.drawCircle(
      center,
      penumbra,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF24151F).withValues(alpha: 0.88),
            const Color(0xFF4D384F).withValues(alpha: 0.50),
            const Color(0xFF8D77A4).withValues(alpha: 0.12),
          ],
          stops: [0, ratio, 1],
        ).createShader(Rect.fromCircle(center: center, radius: penumbra)),
    );
    canvas.drawCircle(
      center,
      umbra,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0xFF09060A), Color(0xFF28131A)],
        ).createShader(Rect.fromCircle(center: center, radius: umbra)),
    );
    canvas.drawCircle(
      center,
      penumbra,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFB69AD1),
    );
    canvas.drawCircle(
      center,
      umbra,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFE68B76),
    );
    final scale = event.penumbraRadiusKm <= 0
        ? 0.0
        : penumbra / event.penumbraRadiusKm;
    final closestKm = event.shadowAxisDistanceKm;
    final pathY = center.dy + closestKm * scale;
    canvas.drawLine(
      Offset(center.dx - penumbra * 1.38, pathY),
      Offset(center.dx + penumbra * 1.38, pathY),
      Paint()
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.52),
    );
    _drawContactMarkers(canvas, center, pathY, penumbra);
    final moonRadius = math.max(10.0, 1737.4 * scale);
    final separationKm =
        state?.lunarShadowSeparationKm ?? event.shadowAxisDistanceKm;
    final alongTrackKm = math.sqrt(
      math.max(0, separationKm * separationKm - closestKm * closestKm),
    );
    final direction = state == null || state!.jdUt >= event.maximumJdUt
        ? 1
        : -1;
    final moonCenter = Offset(
      center.dx + direction * alongTrackKm * scale,
      pathY,
    );
    final umbral = state?.instantUmbralMagnitude ?? event.lunarUmbralMagnitude;
    final eclipseTint = umbral.clamp(0.0, 1.0);
    canvas.drawCircle(
      moonCenter,
      moonRadius + 8,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12)
        ..color = const Color(
          0xFFE68B76,
        ).withValues(alpha: 0.12 + eclipseTint * 0.2),
    );
    canvas.drawCircle(
      moonCenter,
      moonRadius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: [
            Color.lerp(
              const Color(0xFFF3EEE2),
              const Color(0xFFD56745),
              eclipseTint,
            )!,
            Color.lerp(
              const Color(0xFF8C8984),
              const Color(0xFF4D1716),
              eclipseTint,
            )!,
          ],
        ).createShader(Rect.fromCircle(center: moonCenter, radius: moonRadius)),
    );
    canvas.drawCircle(
      moonCenter,
      moonRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFF4E7CF),
    );
    _label(canvas, const Offset(16, 16), 'PENUMBRA', const Color(0xFFC6A7F1));
    _label(canvas, const Offset(16, 36), 'UMBRA', const Color(0xFFE68B76));
    _label(
      canvas,
      Offset(16, size.height - 32),
      'γ=${event.gamma.toStringAsFixed(4)}   '
      'U=${(state?.instantUmbralMagnitude ?? event.lunarUmbralMagnitude).toStringAsFixed(4)}   '
      'P=${(state?.instantPenumbralMagnitude ?? event.lunarPenumbralMagnitude).toStringAsFixed(4)}',
      Colors.white70,
    );
  }

  void _drawContactMarkers(
    Canvas canvas,
    Offset center,
    double pathY,
    double penumbra,
  ) {
    final halfSpan = (event.endJdUt - event.startJdUt) / 2;
    if (halfSpan <= 0) return;
    for (final contact in event.contacts) {
      final normalized = ((contact.jdUt - event.maximumJdUt) / halfSpan).clamp(
        -1.0,
        1.0,
      );
      final point = Offset(center.dx + normalized * penumbra * 1.38, pathY);
      final primary = contact.kind == EclipseContactKind.maximum;
      canvas.drawCircle(
        point,
        primary ? 4.5 : 3,
        Paint()
          ..color = primary ? const Color(0xFFFFD27A) : const Color(0xFFBCA8D9),
      );
      _label(
        canvas,
        point + Offset(-10, primary ? -24 : 9),
        contact.code,
        primary ? const Color(0xFFFFD27A) : Colors.white60,
      );
    }
  }

  void _label(Canvas canvas, Offset offset, String text, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(_LunarShadowPainter oldDelegate) =>
      oldDelegate.event != event ||
      oldDelegate.state?.jdUt != state?.jdUt ||
      oldDelegate.dark != dark;
}

String _sectionLabel(BuildContext context, EclipseWorkspaceSection section) =>
    switch (section) {
      EclipseWorkspaceSection.overview => context.l10n.workspaceOverview,
      EclipseWorkspaceSection.lunarSimulation =>
        context.l10n.workspaceLunarSimulation,
      EclipseWorkspaceSection.visibility => context.l10n.workspaceVisibility,
      EclipseWorkspaceSection.bessel => context.l10n.workspaceBesselOverview,
      EclipseWorkspaceSection.surface => context.l10n.workspaceSurfaceLimits,
      EclipseWorkspaceSection.analysisData =>
        context.l10n.workspaceAnalysisData,
    };

IconData _sectionIcon(EclipseWorkspaceSection section) => switch (section) {
  EclipseWorkspaceSection.overview => Icons.dashboard_outlined,
  EclipseWorkspaceSection.lunarSimulation => Icons.view_in_ar_rounded,
  EclipseWorkspaceSection.visibility => Icons.map_outlined,
  EclipseWorkspaceSection.bessel => Icons.scatter_plot_outlined,
  EclipseWorkspaceSection.surface => Icons.public_rounded,
  EclipseWorkspaceSection.analysisData => Icons.analytics_outlined,
};

List<EclipseWorkspaceSection> _sectionsFor(EclipseEvent event) =>
    event.kind == EclipseKind.solar
    ? const [
        EclipseWorkspaceSection.overview,
        EclipseWorkspaceSection.visibility,
        EclipseWorkspaceSection.bessel,
        EclipseWorkspaceSection.surface,
        EclipseWorkspaceSection.analysisData,
      ]
    : const [
        EclipseWorkspaceSection.overview,
        EclipseWorkspaceSection.lunarSimulation,
        EclipseWorkspaceSection.visibility,
        EclipseWorkspaceSection.analysisData,
      ];

String _tabTitle(BuildContext context, EclipseEvent event) {
  final date = AstroDateTime.fromJ2000(event.maximumJdUt);
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
      '${context.l10n.translateEclipseEvent(event)}';
}

String _eventDate(EclipseEvent event, double timezone) =>
    _dateTime(event.localMaximum(timezone));

String _dateTime(AstroDateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')} '
    '${_time(value)}';

String _time(AstroDateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

String _duration(double seconds) {
  if (!seconds.isFinite || seconds <= 0) return '—';
  final total = seconds.round();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final remain = total % 60;
  return hours > 0
      ? '${hours}h ${minutes.toString().padLeft(2, '0')}m'
      : '${minutes}m ${remain.toString().padLeft(2, '0')}s';
}

String _signedDuration(BuildContext context, double seconds) {
  if (seconds.abs() < 0.5) return '0s';
  final relation = seconds < 0
      ? context.l10n.workspaceBeforeMaximum
      : context.l10n.workspaceAfterMaximum;
  return '${_duration(seconds.abs())} $relation';
}

String _lat(double value) =>
    '${value.abs().toStringAsFixed(2)}°${value >= 0 ? 'N' : 'S'}';
String _lon(double value) =>
    '${value.abs().toStringAsFixed(2)}°${value >= 0 ? 'E' : 'W'}';
String _timezone(double value) =>
    '${value >= 0 ? '+' : ''}${value.toStringAsFixed(value % 1 == 0 ? 0 : 2)}';

Color _secondaryNavColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF58C7D9)
    : const Color(0xFF087E8B);
