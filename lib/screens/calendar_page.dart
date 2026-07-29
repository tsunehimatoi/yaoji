import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/calendar_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../ui/app_theme.dart';
import '../ui/moon_texture_disc.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final days = controller.monthDays;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1040;
        final horizontalPadding = constraints.maxWidth >= 720 ? 24.0 : 12.0;
        final calendar = _MonthCalendar(controller: controller, days: days);
        final detail = _SelectedDayDetail(
          data: controller.snapshot,
          details: controller.calendarDetails,
          showFestivals: controller.showFestivals,
          showSolarTerms: controller.showSolarTerms,
          showCycles: controller.showCycles,
        );
        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            16,
            horizontalPadding,
            28,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1480),
                child: Column(
                  children: [
                    _CalendarToolbar(controller: controller),
                    const SizedBox(height: 14),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 17, child: calendar),
                          const SizedBox(width: 16),
                          Expanded(flex: 10, child: detail),
                        ],
                      )
                    else ...[
                      calendar,
                      const SizedBox(height: 14),
                      detail,
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CalendarToolbar extends StatelessWidget {
  const _CalendarToolbar({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final selected = controller.selected;
    final canPrevious =
        selected.year != minimumSupportedYear || selected.month != 1;
    final canNext =
        selected.year != maximumSupportedYear || selected.month != 12;
    final monthText =
        '${context.l10n.formatYear(selected.year)} ${selected.month}${context.l10n.month_suffix}';
    final colorScheme = Theme.of(context).colorScheme;
    final showLegend =
        controller.showFestivals ||
        controller.showSolarTerms ||
        controller.showCycles;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final navigator = Row(
            children: [
              _MonthButton(
                tooltip: context.l10n.prev_day,
                onPressed: canPrevious
                    ? () => controller.changeMonth(-1)
                    : null,
                icon: Icons.chevron_left_rounded,
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l10n.calendar_view_title,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      monthText,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              _MonthButton(
                tooltip: context.l10n.next_day,
                onPressed: canNext ? () => controller.changeMonth(1) : null,
                icon: Icons.chevron_right_rounded,
              ),
            ],
          );
          if (!showLegend) return navigator;
          if (constraints.maxWidth < 620) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                navigator,
                const SizedBox(height: 10),
                const Divider(),
                const SizedBox(height: 10),
                _CalendarLegend(
                  controller: controller,
                  alignment: WrapAlignment.center,
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 3, child: navigator),
              const SizedBox(width: 20),
              SizedBox(
                height: 34,
                child: VerticalDivider(color: colorScheme.outlineVariant),
              ),
              const SizedBox(width: 20),
              Flexible(
                flex: 2,
                child: _CalendarLegend(
                  controller: controller,
                  alignment: WrapAlignment.end,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend({required this.controller, required this.alignment});

  final AppController controller;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      alignment: alignment,
      children: [
        if (controller.showSolarTerms)
          _LegendDot(color: AppColors.teal, label: context.l10n.solar_terms),
        if (controller.showFestivals)
          _LegendDot(color: AppColors.warning, label: context.l10n.festival),
        if (controller.showCycles)
          _LegendDot(color: AppColors.sun, label: context.l10n.cycle_label),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: colorScheme.surfaceContainerHighest,
        foregroundColor: colorScheme.onSurface,
        disabledBackgroundColor: colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        minimumSize: const Size.square(44),
      ),
      icon: Icon(icon),
    );
  }
}

enum _CalendarDensity { compact, regular, spacious }

class _CalendarGridMetrics {
  const _CalendarGridMetrics({
    required this.density,
    required this.cellWidth,
    required this.cellHeight,
  });

  final _CalendarDensity density;
  final double cellWidth;
  final double cellHeight;

  factory _CalendarGridMetrics.fromWidth(double availableWidth) {
    final cellWidth = availableWidth / 7;
    final cellHeight = cellWidth.clamp(64.0, 116.0);
    if (cellWidth < 54) {
      return _CalendarGridMetrics(
        density: _CalendarDensity.compact,
        cellWidth: cellWidth,
        cellHeight: cellHeight,
      );
    }
    if (cellWidth < 82) {
      return _CalendarGridMetrics(
        density: _CalendarDensity.regular,
        cellWidth: cellWidth,
        cellHeight: cellHeight,
      );
    }
    return _CalendarGridMetrics(
      density: _CalendarDensity.spacious,
      cellWidth: cellWidth,
      cellHeight: cellHeight,
    );
  }
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({required this.controller, required this.days});

  final AppController controller;
  final List<CalendarDay> days;

  @override
  Widget build(BuildContext context) {
    final firstOffset = days.isNotEmpty ? days.first.weekday - 1 : 0;
    final rowCount = days.isNotEmpty
        ? ((firstOffset + days.length) / 7).ceil()
        : 0;
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -250) controller.changeMonth(1);
        if (velocity > 250) controller.changeMonth(-1);
      },
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Column(
            children: [
              const _WeekNamesHeader(),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final metrics = _CalendarGridMetrics.fromWidth(
                    constraints.maxWidth,
                  );
                  return SizedBox(
                    height: rowCount * metrics.cellHeight,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        childAspectRatio:
                            metrics.cellWidth / metrics.cellHeight,
                      ),
                      itemCount: rowCount * 7,
                      itemBuilder: (context, index) {
                        final dayIndex = index - firstOffset;
                        if (dayIndex < 0 || dayIndex >= days.length) {
                          return const SizedBox.shrink();
                        }
                        final day = days[dayIndex];
                        final selected = controller.selected;
                        final active =
                            selected.year == day.date.year &&
                            selected.month == day.date.month &&
                            selected.day == day.date.day;
                        return _DayCell(
                          key: ValueKey(
                            'day_cell_${day.date.year}_${day.date.month}_${day.date.day}_$active',
                          ),
                          data: day,
                          active: active,
                          density: metrics.density,
                          cellWidth: metrics.cellWidth,
                          showFestivals: controller.showFestivals,
                          showSolarTerms: controller.showSolarTerms,
                          showCycles: controller.showCycles,
                          onTap: () => _selectDay(day),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectDay(CalendarDay day) {
    final activeTime = controller.selected;
    controller.selectDate(
      AstroDateTime(
        day.date.year,
        day.date.month,
        day.date.day,
        activeTime.hour,
        activeTime.minute,
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.data,
    required this.active,
    required this.density,
    required this.cellWidth,
    required this.showFestivals,
    required this.showSolarTerms,
    required this.showCycles,
    required this.onTap,
  });

  final CalendarDay data;
  final bool active;
  final _CalendarDensity density;
  final double cellWidth;
  final bool showFestivals;
  final bool showSolarTerms;
  final bool showCycles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final festival = showFestivals ? data.primaryFestival : null;
    final term = showSolarTerms ? data.solarTerm : null;
    final festivalText = showFestivals
        ? data.festivals
              .map((item) => context.l10n.localizeFestival(item, short: true))
              .join(' · ')
        : '';
    final termText = term == null ? '' : context.l10n.translateSolarTerm(term);
    final seasonalMarker = showCycles
        ? data.seasonalMarkers
              .map(context.l10n.localizeSeasonalMarker)
              .join(' · ')
        : '';
    final moonPhaseText = data.moonPhase == null
        ? ''
        : context.l10n.translateMoonPhase(data.moonPhase);
    final hasCalendarEvents =
        festivalText.isNotEmpty ||
        termText.isNotEmpty ||
        seasonalMarker.isNotEmpty;
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = active ? colorScheme.onPrimary : colorScheme.onSurface;
    final hiddenItemCount = [
      showFestivals,
      showSolarTerms,
      showCycles,
    ].where((visible) => !visible).length;
    final fontScale = 1 + hiddenItemCount * 0.08;
    final dayFontSize = ((cellWidth * 0.23).clamp(16.0, 24.0) * fontScale)
        .clamp(16.0, 30.0);
    final lunarFontSize = ((cellWidth * 0.12).clamp(9.0, 12.0) * fontScale)
        .clamp(9.0, 15.0);
    final eventFontSize = ((cellWidth * 0.105).clamp(7.5, 11.0) * fontScale)
        .clamp(7.5, 13.75);
    final moonSize = (cellWidth * 0.78).clamp(38.0, 78.0);
    final moonPhaseAngle = (data.moonPhase?.index ?? 0) * math.pi / 4;
    final semanticDetails = [
      data.lunar.dayName,
      if (festivalText.isNotEmpty) festivalText,
      if (termText.isNotEmpty) termText,
      if (seasonalMarker.isNotEmpty) seasonalMarker,
      if (!hasCalendarEvents && moonPhaseText.isNotEmpty) moonPhaseText,
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        button: true,
        selected: active,
        label: '${data.date.day}, $semanticDetails',
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              color: _backgroundColor(
                colorScheme: colorScheme,
                festival: festival,
                term: term,
                hasSeasonalMarker: seasonalMarker.isNotEmpty,
              ),
              borderRadius: BorderRadius.circular(13),
              border: active
                  ? null
                  : Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.42),
                    ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  if (data.moonPhase != null)
                    Positioned(
                      right: -moonSize * 0.18,
                      bottom: -moonSize * 0.18,
                      width: moonSize,
                      height: moonSize,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: active ? 0.28 : 0.42,
                          child: MoonTextureDisc(
                            phaseAngle: moonPhaseAngle,
                            cacheWidth: 160,
                            shadowStrength: 0.94,
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      density == _CalendarDensity.compact ? 4 : 7,
                      density == _CalendarDensity.compact ? 5 : 7,
                      density == _CalendarDensity.compact ? 4 : 7,
                      5,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${data.date.day}',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: active
                                          ? foreground
                                          : data.weekday >= 6
                                          ? AppColors.warning
                                          : foreground,
                                      fontSize: dayFontSize,
                                      fontWeight: FontWeight.w800,
                                      height: 1,
                                    ),
                                  ),
                                  SizedBox(
                                    width: density == _CalendarDensity.compact
                                        ? 3
                                        : 5,
                                  ),
                                  Flexible(
                                    child: Text(
                                      data.lunar.dayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: active
                                            ? foreground.withValues(alpha: 0.82)
                                            : colorScheme.onSurfaceVariant,
                                        fontSize: lunarFontSize,
                                        fontWeight: FontWeight.w500,
                                        height: 1,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              if (termText.isNotEmpty)
                                _DayEventLine(
                                  text: termText,
                                  color: active ? foreground : AppColors.teal,
                                  fontSize: eventFontSize,
                                  fontWeight: FontWeight.w800,
                                ),
                              if (seasonalMarker.isNotEmpty)
                                _DayEventLine(
                                  text: seasonalMarker,
                                  color: active
                                      ? foreground.withValues(alpha: 0.82)
                                      : AppColors.sun,
                                  fontSize: eventFontSize,
                                  fontWeight: FontWeight.w500,
                                ),
                              if (festivalText.isNotEmpty)
                                _DayEventLine(
                                  text: festivalText,
                                  color: active
                                      ? foreground
                                      : AppColors.warning,
                                  fontSize: eventFontSize,
                                  fontWeight: FontWeight.w700,
                                ),
                              if (!hasCalendarEvents &&
                                  moonPhaseText.isNotEmpty)
                                _DayEventLine(
                                  text: moonPhaseText,
                                  color: active
                                      ? foreground.withValues(alpha: 0.72)
                                      : colorScheme.onSurfaceVariant,
                                  fontSize: eventFontSize,
                                  fontWeight: FontWeight.w400,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 3),
                        _DayMarkers(
                          festival: festival != null,
                          term: term != null,
                          seasonal: seasonalMarker.isNotEmpty,
                          active: active,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _backgroundColor({
    required ColorScheme colorScheme,
    required Object? festival,
    required Object? term,
    required bool hasSeasonalMarker,
  }) {
    if (active) return colorScheme.primary;
    if (festival != null) return AppColors.warning.withValues(alpha: 0.07);
    if (term != null) return AppColors.teal.withValues(alpha: 0.06);
    if (hasSeasonalMarker) {
      return AppColors.sun.withValues(alpha: 0.035);
    }
    return Colors.transparent;
  }
}

class _DayEventLine extends StatelessWidget {
  const _DayEventLine({
    required this.text,
    required this.color,
    required this.fontSize,
    required this.fontWeight,
  });

  final String text;
  final Color color;
  final double fontSize;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: 1,
        ),
      ),
    );
  }
}

class _DayMarkers extends StatelessWidget {
  const _DayMarkers({
    required this.festival,
    required this.term,
    required this.seasonal,
    required this.active,
  });

  final bool festival;
  final bool term;
  final bool seasonal;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final markers = <Color>[
      if (term) AppColors.teal,
      if (seasonal) AppColors.sun,
      if (festival) AppColors.warning,
    ];
    if (markers.isEmpty) return const SizedBox(width: 5);
    final activeColor = Theme.of(context).colorScheme.onPrimary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < markers.length; index++) ...[
          if (index > 0) const SizedBox(height: 3),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? activeColor.withValues(alpha: 0.9 - index * 0.18)
                  : markers[index],
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectedDayDetail extends StatelessWidget {
  const _SelectedDayDetail({
    required this.data,
    required this.details,
    required this.showFestivals,
    required this.showSolarTerms,
    required this.showCycles,
  });

  final DaySnapshot data;
  final CalendarDayDetails details;
  final bool showFestivals;
  final bool showSolarTerms;
  final bool showCycles;

  @override
  Widget build(BuildContext context) {
    final term = details.termOnDate;
    final termName = context.l10n.translateSolarTerm(
      SolarTerm.fromSourceName(term?.name),
    );
    final nextTermName = context.l10n.translateSolarTerm(
      SolarTerm.fromSourceName(details.nextTerm?.name),
    );
    final termText = term != null
        ? '$termName · ${_dateAndTime(context, term.dateTime)}'
        : details.nextTerm == null
        ? context.l10n.no_term_today
        : '${context.l10n.no_term_next} $nextTermName '
              '${_dateAndTime(context, details.nextTerm!.dateTime)}';
    final j2000 = details.j2000Days.round();
    final detailRows = <Widget>[
      _DetailRow(
        icon: Icons.calendar_today_rounded,
        label: context.l10n.gregorian_calendar,
        value:
            '${context.l10n.formatDate(data.date)} · '
            '${context.l10n.formatWeekday(details.weekday)}',
        color: AppColors.teal,
      ),
      _DetailRow(
        icon: Icons.nightlight_round,
        label: context.l10n.lunar_calendar,
        value: context.l10n.formatLunarDate(data.lunar),
        color: AppColors.moon,
      ),
      _DetailRow(
        icon: Icons.blur_circular_rounded,
        label: context.l10n.sexagenary_calendar,
        value: context.l10n.formatGanZhi(data.ganZhi),
        color: AppColors.teal,
      ),
      if (showSolarTerms)
        _DetailRow(
          icon: Icons.eco_rounded,
          label: context.l10n.solar_terms,
          value: termText,
          color: AppColors.teal,
        ),
      if (showFestivals && details.festivals.isNotEmpty)
        _DetailRow(
          icon: Icons.celebration_rounded,
          label: context.l10n.festival,
          value: details.festivals
              .map(context.l10n.localizeFestival)
              .join('\n'),
          color: AppColors.warning,
        ),
      if (showCycles && details.seasonalMarkers.isNotEmpty)
        _DetailRow(
          icon: Icons.timelapse_rounded,
          label: context.l10n.cycle_label,
          value: details.seasonalMarkers
              .map(context.l10n.localizeSeasonalMarker)
              .join('\n'),
          color: AppColors.sun,
        ),
      _DetailRow(
        icon: Icons.auto_awesome_rounded,
        label: context.l10n.astrology,
        value: context.l10n.translateZodiac(details.zodiac),
        color: AppColors.moon,
      ),
      _DetailRow(
        icon: Icons.history_edu_rounded,
        label: context.l10n.huangdi_era,
        value: '${details.huangdiYear}${context.l10n.year_suffix}',
        color: AppColors.sun,
      ),
      _DetailRow(
        icon: Icons.public_rounded,
        label: context.l10n.islamic_calendar,
        value: context.l10n.formatIslamicDate(details.islamicDate),
        color: AppColors.teal,
      ),
      _DetailRow(
        icon: Icons.functions_rounded,
        label: context.l10n.astronomy,
        value:
            'JD ${details.julianDay} · '
            '${context.l10n.days_from_j2000} ${j2000 >= 0 ? '' : '−'}${j2000.abs()} ${context.l10n.day_suffix}',
        color: AppColors.moon,
      ),
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.18),
                        AppColors.moon.withValues(alpha: 0.12),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Text(
                    data.date.day.toString().padLeft(2, '0'),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.day_details,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${context.l10n.formatDate(data.date)} · '
                        '${context.l10n.formatWeekday(details.weekday)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            _DetailRowsLayout(children: detailRows),
          ],
        ),
      ),
    );
  }

  String _dateAndTime(BuildContext context, AstroDateTime value) =>
      '${context.l10n.formatMonthDay(value)} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

class _DetailRowsLayout extends StatelessWidget {
  const _DetailRowsLayout({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 700) {
          return Column(children: children);
        }
        const gap = 10.0;
        final itemWidth = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: 2,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 9),
          SizedBox(
            width: 62,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekNamesHeader extends StatelessWidget {
  const _WeekNamesHeader();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final weekNames = [
      context.l10n.weekday_mon,
      context.l10n.weekday_tue,
      context.l10n.weekday_wed,
      context.l10n.weekday_thu,
      context.l10n.weekday_fri,
      context.l10n.weekday_sat,
      context.l10n.weekday_sun,
    ];
    return Row(
      children: [
        for (var index = 0; index < weekNames.length; index++)
          Expanded(
            child: Center(
              child: Text(
                weekNames[index],
                style: TextStyle(
                  color: index >= 5
                      ? AppColors.warning
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
