import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/calendar_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../ui/app_theme.dart';
import '../ui/common_widgets.dart';
import '../ui/v2_visualizations.dart';

class OrbitPage extends StatelessWidget {
  const OrbitPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final data = controller.snapshot;
    final selectedMinute = data.date.hour * 60.0 + data.date.minute;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final altitudeCard = _AltitudeCard(
      data: data,
      controller: controller,
      selectedMinute: selectedMinute,
      wide: wide,
    );

    final phaseCard = _PhaseCard(
      controller: controller,
      data: data,
      wide: wide,
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 12, 12, wide ? 28 : 12, 24),
      children: [
        if (data.precision.shouldWarn) ...[
          PrecisionBanner(precision: data.precision, compact: true),
          const SizedBox(height: 8),
        ],
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: altitudeCard),
              const SizedBox(width: 12),
              Expanded(child: phaseCard),
            ],
          )
        else ...[
          altitudeCard,
          const SizedBox(height: 12),
          phaseCard,
        ],
        const SizedBox(height: 12),
        _SolarTermTimeline(controller: controller),
      ],
    );
  }
}

class _AltitudeCard extends StatelessWidget {
  const _AltitudeCard({
    required this.data,
    required this.controller,
    required this.selectedMinute,
    required this.wide,
  });

  final DaySnapshot data;
  final AppController controller;
  final double selectedMinute;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final sunVisible = data.sunPosition.altitude >= -0.833;
    final moonVisible = data.moonPosition.altitude >= 0;
    return Card(
      child: Padding(
        padding: EdgeInsets.fromLTRB(wide ? 20 : 14, 16, wide ? 20 : 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.daily_altitude,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      context.l10n.drag_grid_hint,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                Chip(
                  avatar: Icon(
                    sunVisible ? Icons.light_mode : Icons.dark_mode,
                    size: 17,
                    color: sunVisible ? AppColors.sun : AppColors.moon,
                  ),
                  label: Text(
                    '${_time(data.date)} · ${sunVisible ? context.l10n.daytime : context.l10n.nighttime}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SkyAltitudeChart(
              samples: controller.skySamples,
              selectedMinute: selectedMinute,
              selectedSun: data.sunPosition,
              selectedMoon: data.moonPosition,
              onTimeChanged: controller.setMinuteOfDay,
              height: wide ? 350 : 310,
            ),
            const Divider(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth >= 620
                    ? (constraints.maxWidth - 20) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 20,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: _SkyReading(
                        icon: Icons.wb_sunny_rounded,
                        color: AppColors.sun,
                        title: sunVisible
                            ? context.l10n.sun_above_horizon
                            : context.l10n.sun_below_horizon,
                        position: data.sunPosition,
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _SkyReading(
                        icon: Icons.dark_mode_rounded,
                        color: AppColors.moon,
                        title: moonVisible
                            ? '${context.l10n.translateMoonPhase(data.moonState.phase)} · '
                                  '${context.l10n.moon_above_horizon}'
                            : '${context.l10n.translateMoonPhase(data.moonState.phase)} · '
                                  '${context.l10n.moon_below_horizon}',
                        position: data.moonPosition,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SkyReading extends StatelessWidget {
  const _SkyReading({
    required this.icon,
    required this.color,
    required this.title,
    required this.position,
  });

  final IconData icon;
  final Color color;
  final String title;
  final HorizontalPosition position;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 27),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Text(
                '${context.l10n.solar_altitude} ${position.altitude.toStringAsFixed(2)}° · '
                '${context.l10n.solar_azimuth} '
                '${context.l10n.translateDirection(position.direction)} '
                '${position.azimuth.toStringAsFixed(2)}°',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PhaseCard extends StatelessWidget {
  const _PhaseCard({
    required this.controller,
    required this.data,
    required this.wide,
  });

  final AppController controller;
  final DaySnapshot data;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.fromLTRB(wide ? 20 : 14, 16, wide ? 20 : 14, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.moon_geometry_title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              context.l10n.moon_geometry_subtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            PhaseGeometry(
              moon: data.moonState,
              height: wide ? 360 : 320,
              onPhaseChanged: controller.setMoonPhase,
            ),
            const Divider(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 560;
                return Wrap(
                  spacing: compact ? 18 : 34,
                  runSpacing: 8,
                  children: [
                    _PhaseMetric(
                      label: context.l10n.moon_age,
                      value:
                          '${data.moonState.age.toStringAsFixed(2)} ${context.l10n.day_suffix}',
                    ),
                    _PhaseMetric(
                      label: context.l10n.moon_illumination,
                      value:
                          '${(data.moonState.illumination * 100).toStringAsFixed(1)}%',
                    ),
                    _PhaseMetric(
                      label: context.l10n.sun_moon_angle,
                      value:
                          '${(data.moonState.angle * 180 / math.pi).toStringAsFixed(1)}°',
                    ),
                    _PhaseMetric(
                      label: context.l10n.moon_position,
                      value:
                          '${context.l10n.translateDirection(data.moonPosition.direction)} '
                          '${data.moonPosition.azimuth.toStringAsFixed(1)}° / '
                          '${data.moonPosition.altitude.toStringAsFixed(1)}°',
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PhaseMetric extends StatelessWidget {
  const _PhaseMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _SeasonMeta {
  const _SeasonMeta({required this.color, required this.terms});

  final Color color;
  final List<SolarTerm> terms;
}

const _seasons = [
  _SeasonMeta(
    color: AppColors.teal,
    terms: [
      SolarTerm.lichun,
      SolarTerm.yushui,
      SolarTerm.jingzhe,
      SolarTerm.chunfen,
      SolarTerm.qingming,
      SolarTerm.guyu,
    ],
  ),
  _SeasonMeta(
    color: AppColors.sun,
    terms: [
      SolarTerm.lixia,
      SolarTerm.xiaoman,
      SolarTerm.mangzhong,
      SolarTerm.xiazhi,
      SolarTerm.xiaoshu,
      SolarTerm.dashu,
    ],
  ),
  _SeasonMeta(
    color: AppColors.warning,
    terms: [
      SolarTerm.liqiu,
      SolarTerm.chushu,
      SolarTerm.bailu,
      SolarTerm.qiufen,
      SolarTerm.hanlu,
      SolarTerm.shuangjiang,
    ],
  ),
  _SeasonMeta(
    color: AppColors.moon,
    terms: [
      SolarTerm.lidong,
      SolarTerm.xiaoxue,
      SolarTerm.daxue,
      SolarTerm.dongzhi,
      SolarTerm.xiaohan,
      SolarTerm.dahan,
    ],
  ),
];

class _SolarTermTimeline extends StatelessWidget {
  const _SolarTermTimeline({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final selected = controller.selected;
    final thisYear = getYearJieQi(selected.year);
    final lichun = thisYear.firstWhere(
      (item) => SolarTerm.fromSourceName(item.name) == SolarTerm.lichun,
    );
    final beforeLichun = selected.toJ2000() < lichun.dateTime.toJ2000();
    final cycleYear = (beforeLichun ? selected.year - 1 : selected.year).clamp(
      minimumSupportedYear,
      maximumSupportedYear,
    );
    final terms = <JieQiResult>[
      ...getYearJieQi(cycleYear),
      if (cycleYear < maximumSupportedYear) ...getYearJieQi(cycleYear + 1),
    ];
    final lookup = <SolarTerm, JieQiResult>{};
    for (final term in terms) {
      final termId = SolarTerm.fromSourceName(term.name)!;
      final belongsToNextJanuary =
          (termId == SolarTerm.xiaohan || termId == SolarTerm.dahan) &&
          term.dateTime.year == cycleYear + 1;
      final belongsToCycle =
          term.dateTime.year == cycleYear &&
          termId != SolarTerm.xiaohan &&
          termId != SolarTerm.dahan;
      if (belongsToNextJanuary || belongsToCycle) {
        lookup[termId] = term;
      }
    }
    if (cycleYear == maximumSupportedYear) {
      for (final term in terms) {
        lookup.putIfAbsent(SolarTerm.fromSourceName(term.name)!, () => term);
      }
    }
    final seasonTerms = [
      for (final season in _seasons)
        season.terms
            .map((term) => lookup[term])
            .whereType<JieQiResult>()
            .toList(),
    ];
    JieQiResult? nextLichun;
    for (final term in terms) {
      if (SolarTerm.fromSourceName(term.name) == SolarTerm.lichun &&
          term.dateTime.year == cycleYear + 1) {
        nextLichun = term;
        break;
      }
    }
    final active = SolarTerm.fromSourceName(
      controller.snapshot.currentTerm?.name,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${context.l10n.formatYear(cycleYear)}${context.l10n.season_year_suffix}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              context.l10n.solar_term_year_hint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            for (var index = 0; index < _seasons.length; index++) ...[
              _SeasonRow(
                name: [
                  context.l10n.season_spring,
                  context.l10n.season_summer,
                  context.l10n.season_autumn,
                  context.l10n.season_winter,
                ][index],
                color: _seasons[index].color,
                terms: seasonTerms[index],
                nextBoundary: index < seasonTerms.length - 1
                    ? seasonTerms[index + 1].firstOrNull
                    : nextLichun,
                selected: selected,
                active: active,
                onSelected: controller.selectDate,
              ),
              if (index != _seasons.length - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _SeasonRow extends StatelessWidget {
  const _SeasonRow({
    required this.name,
    required this.color,
    required this.terms,
    required this.nextBoundary,
    required this.selected,
    required this.active,
    required this.onSelected,
  });

  final String name;
  final Color color;
  final List<JieQiResult> terms;
  final JieQiResult? nextBoundary;
  final AstroDateTime selected;
  final SolarTerm? active;
  final ValueChanged<AstroDateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final timeline = LayoutBuilder(
      builder: (context, constraints) {
        if (terms.isEmpty) return const SizedBox(height: 62);
        final cellWidth = constraints.maxWidth / terms.length;
        final progressX = _progressX(constraints.maxWidth, cellWidth);
        return SizedBox(
          height: 62,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: cellWidth / 2,
                right: 0,
                top: 5.5,
                child: Container(
                  height: 2,
                  color: color.withValues(alpha: 0.38),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final term in terms)
                    Expanded(
                      child: Semantics(
                        button: true,
                        label:
                            '${context.l10n.translateSolarTerm(SolarTerm.fromSourceName(term.name))} '
                            '${context.l10n.formatMonthDay(term.dateTime)} · '
                            '${context.l10n.jump_to_term_time}',
                        child: InkResponse(
                          radius: 28,
                          onTap: () => onSelected(term.dateTime),
                          child: Column(
                            children: [
                              SizedBox(
                                height: 13,
                                child: Center(
                                  child: Container(
                                    width:
                                        SolarTerm.fromSourceName(term.name) ==
                                            active
                                        ? 11
                                        : 9,
                                    height:
                                        SolarTerm.fromSourceName(term.name) ==
                                            active
                                        ? 11
                                        : 9,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.surface,
                                      border: Border.all(
                                        color: color,
                                        width:
                                            SolarTerm.fromSourceName(
                                                  term.name,
                                                ) ==
                                                active
                                            ? 2.5
                                            : 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                context.l10n.translateSolarTerm(
                                  SolarTerm.fromSourceName(term.name),
                                ),
                                maxLines: 1,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color:
                                          SolarTerm.fromSourceName(term.name) ==
                                              active
                                          ? color
                                          : null,
                                      fontWeight:
                                          SolarTerm.fromSourceName(term.name) ==
                                              active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                              ),
                              Text(
                                '${term.dateTime.month}/${term.dateTime.day}',
                                style: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.copyWith(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (progressX != null)
                Positioned(
                  left: progressX - 6,
                  top: 0.5,
                  child: IgnorePointer(
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.surface,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.38),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SeasonLabel(name: name, color: color),
              const SizedBox(height: 6),
              timeline,
            ],
          );
        }
        return Row(
          children: [
            SizedBox(
              width: 48,
              child: _SeasonLabel(name: name, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(child: timeline),
          ],
        );
      },
    );
  }

  double? _progressX(double width, double cellWidth) {
    if (terms.isEmpty) return null;
    final selectedJd = selected.toJ2000();
    final firstJd = terms.first.dateTime.toJ2000();
    if (selectedJd < firstJd) return null;
    for (var index = 0; index < terms.length - 1; index++) {
      final start = terms[index].dateTime.toJ2000();
      final end = terms[index + 1].dateTime.toJ2000();
      if (end <= start || selectedJd >= end) continue;
      final fraction = ((selectedJd - start) / (end - start)).clamp(0.0, 1.0);
      return cellWidth * (index + 0.5 + fraction);
    }
    final lastJd = terms.last.dateTime.toJ2000();
    final boundaryJd = nextBoundary?.dateTime.toJ2000();
    if (selectedJd < lastJd) return null;
    if (boundaryJd == null || boundaryJd <= lastJd) {
      return cellWidth * (terms.length - 0.5);
    }
    if (selectedJd >= boundaryJd) return null;
    final fraction = ((selectedJd - lastJd) / (boundaryJd - lastJd)).clamp(
      0.0,
      1.0,
    );
    final lastCenter = cellWidth * (terms.length - 0.5);
    return (lastCenter + (width - lastCenter) * fraction).clamp(6.0, width - 6);
  }
}

class _SeasonLabel extends StatelessWidget {
  const _SeasonLabel({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      name,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
    );
  }
}

String _time(AstroDateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
