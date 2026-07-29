import 'package:flutter/material.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../../l10n/generated/generated_app_localizations.dart';
import '../calendar_engine.dart';
import '../eclipse_engine.dart';
import '../app_controller.dart';

export '../../l10n/generated/generated_app_localizations.dart';

extension GeneratedAppLocalizationsFormatting on GeneratedAppLocalizations {
  String get languageCode => localeName.split(RegExp('[-_]')).first;

  String formatYear(int year) {
    if (year > 0) return '$year$year_suffix';
    final positive = 1 - year;
    if (languageCode == 'en') return '$positive BC';
    return '$bc_prefix$positive$bc_suffix';
  }

  String formatDate(Object date) {
    final parts = _dateParts(date);
    final year = formatYear(parts.year);
    final monthDay = formatMonthDay(date);
    return switch (languageCode) {
      'en' => '$monthDay, $year',
      'de' || 'fr' || 'es' || 'ru' => '$monthDay $year',
      _ => '$year$monthDay',
    };
  }

  String formatMonthDay(Object date) {
    final parts = _dateParts(date);
    const monthNames = {
      'en': [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ],
      'fr': [
        'janv.',
        'févr.',
        'mars',
        'avr.',
        'mai',
        'juin',
        'juil.',
        'août',
        'sept.',
        'oct.',
        'nov.',
        'déc.',
      ],
      'de': [
        'Jan.',
        'Feb.',
        'März',
        'Apr.',
        'Mai',
        'Juni',
        'Juli',
        'Aug.',
        'Sept.',
        'Okt.',
        'Nov.',
        'Dez.',
      ],
      'es': [
        'ene',
        'feb',
        'mar',
        'abr',
        'may',
        'jun',
        'jul',
        'ago',
        'sept',
        'oct',
        'nov',
        'dic',
      ],
      'ru': [
        'янв.',
        'февр.',
        'мар.',
        'апр.',
        'мая',
        'июн.',
        'июл.',
        'авг.',
        'сент.',
        'окт.',
        'нояб.',
        'дек.',
      ],
    };
    final names = monthNames[languageCode];
    if (names == null) {
      return '${parts.month}$month_suffix${parts.day}$day_suffix';
    }
    final month = names[(parts.month - 1).clamp(0, 11)];
    return switch (languageCode) {
      'en' => '$month ${parts.day}',
      'de' => '${parts.day}. $month',
      _ => '${parts.day} $month',
    };
  }

  String formatDuration(Duration? duration) {
    if (duration == null) return '—';
    final hours = duration.inMinutes ~/ 60;
    final minutes = duration.inMinutes % 60;
    final space = (hour_unit == 'h' || hour_unit == 'Std.') ? ' ' : '';
    return '$hours$hour_unit$space$minutes$minute_unit';
  }

  String formatWeekday(int weekday) => switch (weekday) {
    DateTime.monday => weekday_mon,
    DateTime.tuesday => weekday_tue,
    DateTime.wednesday => weekday_wed,
    DateTime.thursday => weekday_thu,
    DateTime.friday => weekday_fri,
    DateTime.saturday => weekday_sat,
    DateTime.sunday => weekday_sun,
    _ => throw RangeError.range(weekday, 1, 7, 'weekday'),
  };

  String translateZodiac(ZodiacSign sign) => switch (sign) {
    ZodiacSign.aries => zodiac_aries,
    ZodiacSign.taurus => zodiac_taurus,
    ZodiacSign.gemini => zodiac_gemini,
    ZodiacSign.cancer => zodiac_cancer,
    ZodiacSign.leo => zodiac_leo,
    ZodiacSign.virgo => zodiac_virgo,
    ZodiacSign.libra => zodiac_libra,
    ZodiacSign.scorpio => zodiac_scorpio,
    ZodiacSign.sagittarius => zodiac_sagittarius,
    ZodiacSign.capricorn => zodiac_capricorn,
    ZodiacSign.aquarius => zodiac_aquarius,
    ZodiacSign.pisces => zodiac_pisces,
  };

  String formatLunarDate(LunarDate lunar) {
    if (languageCode == 'zh') {
      final monthName = localeName.contains('TW')
          ? lunar.monthNameStr.replaceAll('闰', '閏')
          : lunar.monthNameStr;
      final size = lunar.monthSize == 30 ? '大' : '小';
      return '$monthName月$size${lunar.dayName}';
    }
    final leap = lunar.isLeap ? ' leap' : '';
    return 'Lunar$leap ${lunar.month}/${lunar.day}';
  }

  String formatGanZhi(GanZhiResult ganZhi) {
    if (languageCode == 'zh' || languageCode == 'ja' || languageCode == 'ko') {
      return '${ganZhi.yearGanZhi} · ${ganZhi.monthGanZhi} · ${ganZhi.dayGanZhi}';
    }
    return [
      ganZhi.yearGanZhi,
      ganZhi.monthGanZhi,
      ganZhi.dayGanZhi,
    ].map(_romanizeGanZhi).join(' · ');
  }

  String formatIslamicDate(IslamicDate date) => languageCode == 'zh'
      ? '${date.year}年${date.month}月${date.day}日'
      : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')} AH';

  String localizeSeasonalMarker(SeasonalMarker marker) {
    if (languageCode == 'zh') {
      const numbers = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];
      final name = switch (marker.kind) {
        SeasonalMarkerKind.ninePeriod =>
          '${numbers[(marker.period! - 1).clamp(0, 8)]}九',
        SeasonalMarkerKind.earlyFu => '初伏',
        SeasonalMarkerKind.middleFu => '中伏',
        SeasonalMarkerKind.lateFu => '末伏',
        SeasonalMarkerKind.plumRainStart => '入梅',
        SeasonalMarkerKind.plumRainEnd => '出梅',
      };
      return marker.day > 1 ? '$name第${marker.day}天' : name;
    }
    final name = switch (marker.kind) {
      SeasonalMarkerKind.ninePeriod => switch (languageCode) {
        'fr' => 'neuvième ${marker.period}',
        'de' => 'Neunerperiode ${marker.period}',
        'es' => 'periodo nueve ${marker.period}',
        'ru' => 'девятидневка ${marker.period}',
        'ja' => '${marker.period}九',
        'ko' => '${marker.period}구',
        _ => 'Nine-day period ${marker.period}',
      },
      SeasonalMarkerKind.earlyFu => 'Early Fu',
      SeasonalMarkerKind.middleFu => 'Middle Fu',
      SeasonalMarkerKind.lateFu => 'Late Fu',
      SeasonalMarkerKind.plumRainStart => 'Plum-rain season begins',
      SeasonalMarkerKind.plumRainEnd => 'Plum-rain season ends',
    };
    return marker.day > 1 ? '$name · ${marker.day}' : name;
  }

  String localizeFestival(CalendarFestival value, {bool short = false}) {
    if (languageCode == 'zh') {
      final source = short ? value.shortName : value.name;
      return localeName.contains('TW')
          ? source
                .replaceAll('国', '國')
                .replaceAll('庆', '慶')
                .replaceAll('节', '節')
                .replaceAll('党', '黨')
                .replaceAll('军', '軍')
                .replaceAll('妇', '婦')
                .replaceAll('劳', '勞')
                .replaceAll('师', '師')
                .replaceAll('龙', '龍')
          : source;
    }
    const translations = <String, Map<String, String>>{
      '元旦': {
        'en': 'New Year’s Day',
        'ja': '元日',
        'ko': '신정',
        'fr': 'Jour de l’An',
        'de': 'Neujahr',
        'es': 'Año Nuevo',
        'ru': 'Новый год',
      },
      '春节': {
        'en': 'Spring Festival',
        'ja': '春節',
        'ko': '춘절',
        'fr': 'Nouvel An chinois',
        'de': 'Chinesisches Neujahr',
        'es': 'Año Nuevo chino',
        'ru': 'Китайский Новый год',
      },
      '元宵节': {
        'en': 'Lantern Festival',
        'ja': '元宵節',
        'ko': '정월대보름',
        'fr': 'Fête des lanternes',
        'de': 'Laternenfest',
        'es': 'Festival de los Faroles',
        'ru': 'Праздник фонарей',
      },
      '清明': {
        'en': 'Qingming Festival',
        'ja': '清明節',
        'ko': '청명절',
        'fr': 'Fête de Qingming',
        'de': 'Qingming-Fest',
        'es': 'Festival Qingming',
        'ru': 'Праздник Цинмин',
      },
      '端午节': {
        'en': 'Dragon Boat Festival',
        'ja': '端午節',
        'ko': '단오절',
        'fr': 'Fête des bateaux-dragons',
        'de': 'Drachenbootfest',
        'es': 'Festival del Bote del Dragón',
        'ru': 'Праздник драконьих лодок',
      },
      '七夕节': {
        'en': 'Qixi Festival',
        'ja': '七夕',
        'ko': '칠석',
        'fr': 'Fête de Qixi',
        'de': 'Qixi-Fest',
        'es': 'Festival Qixi',
        'ru': 'Праздник Циси',
      },
      '中秋节': {
        'en': 'Mid-Autumn Festival',
        'ja': '中秋節',
        'ko': '중추절',
        'fr': 'Fête de la mi-automne',
        'de': 'Mittherbstfest',
        'es': 'Festival del Medio Otoño',
        'ru': 'Праздник середины осени',
      },
      '重阳节': {
        'en': 'Double Ninth Festival',
        'ja': '重陽節',
        'ko': '중양절',
        'fr': 'Fête du double neuf',
        'de': 'Doppelneunfest',
        'es': 'Festival del Doble Nueve',
        'ru': 'Праздник двойной девятки',
      },
      '腊八节': {
        'en': 'Laba Festival',
        'ja': '臘八節',
        'ko': '납팔절',
        'fr': 'Fête de Laba',
        'de': 'Laba-Fest',
        'es': 'Festival Laba',
        'ru': 'Праздник Лаба',
      },
      '除夕': {
        'en': 'Lunar New Year’s Eve',
        'ja': '大晦日',
        'ko': '섣달그믐',
        'fr': 'Veille du Nouvel An lunaire',
        'de': 'Vorabend des Mondneujahrs',
        'es': 'Víspera del Año Nuevo lunar',
        'ru': 'Канун лунного Нового года',
      },
      '圣诞节': {
        'en': 'Christmas Day',
        'ja': 'クリスマス',
        'ko': '크리스마스',
        'fr': 'Noël',
        'de': 'Weihnachten',
        'es': 'Navidad',
        'ru': 'Рождество',
      },
      '情人节': {
        'en': 'Valentine’s Day',
        'ja': 'バレンタインデー',
        'ko': '발렌타인데이',
        'fr': 'Saint-Valentin',
        'de': 'Valentinstag',
        'es': 'San Valentín',
        'ru': 'День святого Валентина',
      },
    };
    final canonicalName = switch (value.id) {
      FestivalId.newYear => '元旦',
      FestivalId.springFestival => '春节',
      FestivalId.lanternFestival => '元宵节',
      FestivalId.qingming => '清明',
      FestivalId.dragonBoat => '端午节',
      FestivalId.qixi => '七夕节',
      FestivalId.midAutumn => '中秋节',
      FestivalId.doubleNinth => '重阳节',
      FestivalId.laba => '腊八节',
      FestivalId.lunarNewYearsEve => '除夕',
      FestivalId.christmas => '圣诞节',
      FestivalId.valentines => '情人节',
      FestivalId.other => null,
    };
    return canonicalName == null
        ? festival
        : translations[canonicalName]?[languageCode] ?? festival;
  }

  String translateSolarTerm(SolarTerm? term) => switch (term) {
    null => '—',
    SolarTerm.lichun => st_lichun,
    SolarTerm.yushui => st_yushui,
    SolarTerm.jingzhe => st_jingzhe,
    SolarTerm.chunfen => st_chunfen,
    SolarTerm.qingming => st_qingming,
    SolarTerm.guyu => st_guyu,
    SolarTerm.lixia => st_lixiang,
    SolarTerm.xiaoman => st_xiaoman,
    SolarTerm.mangzhong => st_mangzhong,
    SolarTerm.xiazhi => st_xiazhi,
    SolarTerm.xiaoshu => st_xiaoshu,
    SolarTerm.dashu => st_dashu,
    SolarTerm.liqiu => st_liqiu,
    SolarTerm.chushu => st_chushu,
    SolarTerm.bailu => st_bailu,
    SolarTerm.qiufen => st_qiufen,
    SolarTerm.hanlu => st_hanlu,
    SolarTerm.shuangjiang => st_shuangjiang,
    SolarTerm.lidong => st_lidong,
    SolarTerm.xiaoxue => st_xiaoxue,
    SolarTerm.daxue => st_daxue,
    SolarTerm.dongzhi => st_dongzhi,
    SolarTerm.xiaohan => st_xiaohan,
    SolarTerm.dahan => st_dahan,
  };

  String translateSolarEvent(String label) => switch (label) {
    '天文晨' => dawn_astronomical,
    '航海晨' => dawn_nautical,
    '民用晨' => dawn_civil,
    '日出' => sunrise,
    '日落' => sunset,
    '民用昏' => dusk_civil,
    '航海昏' => dusk_nautical,
    '天文昏' => dusk_astronomical,
    _ => label,
  };

  String translateDirection(CompassDirection direction) => switch (direction) {
    CompassDirection.north => north,
    CompassDirection.northeast => northeast,
    CompassDirection.east => east,
    CompassDirection.southeast => southeast,
    CompassDirection.south => south,
    CompassDirection.southwest => southwest,
    CompassDirection.west => west,
    CompassDirection.northwest => northwest,
  };

  String translateMoonPhase(MoonPhase? phase) => switch (phase) {
    null => '—',
    MoonPhase.newMoon => new_moon,
    MoonPhase.waxingCrescent => waxing_crescent,
    MoonPhase.firstQuarter => first_quarter,
    MoonPhase.waxingGibbous => waxing_gibbous,
    MoonPhase.fullMoon => full_moon,
    MoonPhase.waningGibbous => waning_gibbous,
    MoonPhase.thirdQuarter => third_quarter,
    MoonPhase.waningCrescent => waning_crescent,
  };

  String translateEclipseEvent(EclipseEvent event) =>
      switch ((event.kind, event.type)) {
        (EclipseKind.solar, EclipseType.total) => eclipse_total_solar,
        (EclipseKind.solar, EclipseType.annular) => eclipse_annular_solar,
        (EclipseKind.solar, EclipseType.partial) => eclipse_partial_solar,
        (EclipseKind.solar, EclipseType.hybrid) => eclipse_hybrid_solar,
        (EclipseKind.lunar, EclipseType.total) => eclipse_total_lunar,
        (EclipseKind.lunar, EclipseType.partial) => eclipse_partial_lunar,
        (EclipseKind.lunar, EclipseType.penumbral) => eclipse_penumbral_lunar,
        _ => throw StateError(
          'Unsupported eclipse combination: ${event.kind}/${event.type}',
        ),
      };

  String translateEclipseContact(EclipseContact contact) =>
      switch (contact.kind) {
        EclipseContactKind.partialStart => eclipse_contact_partial_start,
        EclipseContactKind.centralStart => eclipse_contact_central_start,
        EclipseContactKind.maximum => eclipse_contact_maximum,
        EclipseContactKind.apparentNoon => eclipse_contact_apparent_noon,
        EclipseContactKind.centralEnd => eclipse_contact_central_end,
        EclipseContactKind.partialEnd => eclipse_contact_partial_end,
        EclipseContactKind.penumbralStart => eclipse_contact_penumbral_start,
        EclipseContactKind.partialityStart => eclipse_contact_partiality_start,
        EclipseContactKind.totalityStart => eclipse_contact_totality_start,
        EclipseContactKind.totalityEnd => eclipse_contact_totality_end,
        EclipseContactKind.partialityEnd => eclipse_contact_partiality_end,
        EclipseContactKind.penumbralEnd => eclipse_contact_penumbral_end,
      };

  String translatePrecisionLabel(PrecisionEstimate precision) =>
      switch (precision.level) {
        PrecisionLevel.observed => precision_constrained,
        PrecisionLevel.modelled => precision_modelled,
        PrecisionLevel.extrapolated => precision_extrapolated,
        PrecisionLevel.speculative => precision_speculative,
      };

  String translatePrecisionDetail(PrecisionEstimate precision) =>
      switch (precision.level) {
        PrecisionLevel.observed => precision_observed_detail,
        PrecisionLevel.modelled => precision_modelled_detail,
        PrecisionLevel.extrapolated => precision_extrapolated_detail,
        PrecisionLevel.speculative => precision_speculative_detail,
      };

  String localizeNotice(AppNotice notice) => switch (notice.kind) {
    AppNoticeKind.locating => locating,
    AppNoticeKind.locationResolved => location_resolved(
      notice.placeName ?? '—',
      notice.accuracyMeters ?? 0,
    ),
    AppNoticeKind.locationFailed => location_failed,
    AppNoticeKind.locationUnsupported => location_unsupported,
    AppNoticeKind.locationServiceDisabled => location_service_disabled,
    AppNoticeKind.locationPermissionDenied => location_permission_denied,
    AppNoticeKind.locationPermissionDeniedForever =>
      location_permission_denied_forever,
    AppNoticeKind.locationTimedOut => location_timed_out,
    AppNoticeKind.environmentManual => environment_manual,
    AppNoticeKind.environmentReading => environment_reading,
    AppNoticeKind.environmentUpdated =>
      notice.hasPressure && notice.hasAltitude
          ? environment_updated_both
          : notice.hasPressure
          ? environment_updated_pressure
          : environment_updated_altitude,
    AppNoticeKind.environmentUnavailable => environment_unavailable,
  };

  String get workspaceOpenEclipses =>
      languageCode == 'zh' ? '已打开的食事件' : 'Open eclipses';
  String get workspaceFinderTitle =>
      languageCode == 'zh' ? '食检索' : 'Eclipse finder';
  String get workspaceDetails => languageCode == 'zh' ? '查看详情' : 'View details';
  String get workspaceEarth => languageCode == 'zh' ? '地球' : 'Earth';
  String get workspaceWorkbench => languageCode == 'zh' ? '工作台' : 'Workbench';
  String get workspaceCloseTab => languageCode == 'zh' ? '关闭标签' : 'Close tab';
  String get workspaceManageTabs =>
      languageCode == 'zh' ? '管理食事件标签' : 'Manage eclipse tabs';
  String get workspaceCalculationHint => languageCode == 'zh'
      ? '按朔望月范围检索日食与月食事件'
      : 'Search solar and lunar eclipses by lunation range';
  String get workspaceLunations => languageCode == 'zh' ? '朔望月数' : 'Lunations';
  String get workspaceAll => languageCode == 'zh' ? '全部' : 'All';
  String get workspaceSolar => languageCode == 'zh' ? '日食' : 'Solar';
  String get workspaceLunar => languageCode == 'zh' ? '月食' : 'Lunar';
  String get workspaceCalculate => languageCode == 'zh' ? '检索' : 'Search';
  String get workspaceAlgorithmBadge =>
      languageCode == 'zh' ? '天文算法' : 'Astronomy algorithm';
  String workspaceResultCount(int count) =>
      languageCode == 'zh' ? '$count 个食事件' : '$count eclipse events';
  String get workspaceAlgorithmEmpty => languageCode == 'zh'
      ? '设置范围后运行天文算法'
      : 'Set a range, then run the astronomy algorithm';
  String workspaceViewOpen(int count) =>
      languageCode == 'zh' ? '查看已打开的 $count 个事件' : 'View $count open eclipses';
  String get workspaceSwitch => languageCode == 'zh' ? '切换' : 'Switch';
  String get workspaceNewTab => languageCode == 'zh' ? '新标签' : 'New tab';
  String get workspaceEventWorkspace =>
      languageCode == 'zh' ? '事件工作区' : 'Event workspace';
  String get workspaceEventDuration =>
      languageCode == 'zh' ? '事件持续时间' : 'Event duration';
  String get workspaceGlobalSolarVisibility =>
      languageCode == 'zh' ? '全球日食可见范围' : 'Global solar visibility';
  String get workspaceGlobalLunarVisibility =>
      languageCode == 'zh' ? '全球月食可见半球' : 'Global lunar visibility';
  String get workspaceViewOnEarth =>
      languageCode == 'zh' ? '在地球上查看' : 'View on Earth';
  String get workspaceSolarVisibilityHint => languageCode == 'zh'
      ? '地图显示当前全局时间下的太阳光照与月影覆盖。'
      : 'The map shows daylight and lunar shadow coverage at the global time.';
  String get workspaceLunarVisibilityHint => languageCode == 'zh'
      ? '紫色区域表示当前月球位于地平线以上的区域。'
      : 'Purple indicates where the Moon is currently above the horizon.';
  String get workspaceEclipseProcess =>
      languageCode == 'zh' ? '食过程' : 'Eclipse process';
  String get workspaceLunarShadowGeometry =>
      languageCode == 'zh' ? '月食阴影几何' : 'Lunar shadow geometry';
  String get workspaceLunarSimulation =>
      languageCode == 'zh' ? '月影演示' : 'Lunar shadow simulation';
  String get workspaceLunarSimulationHint => languageCode == 'zh'
      ? '地影截面采用真实比例，拖动食过程时间轴查看月球穿越半影与本影。'
      : 'The shadow cross-section uses physical proportions. Scrub the eclipse timeline to inspect the Moon crossing the penumbra and umbra.';
  String get workspacePenumbralRadius =>
      languageCode == 'zh' ? '半影半径' : 'Penumbral radius';
  String get workspaceUmbralRadius =>
      languageCode == 'zh' ? '本影半径' : 'Umbral radius';
  String get workspacePenumbralMagnitude =>
      languageCode == 'zh' ? '半影食分' : 'Penumbral magnitude';
  String get workspaceUmbralMagnitude =>
      languageCode == 'zh' ? '本影食分' : 'Umbral magnitude';
  String get workspaceShadowAxisDistance =>
      languageCode == 'zh' ? '影心距离' : 'Shadow-axis distance';
  String get workspaceMoonShadowDistance =>
      languageCode == 'zh' ? '月心—影心距离' : 'Moon–shadow-center distance';
  String get workspacePenumbralDuration =>
      languageCode == 'zh' ? '半影阶段时长' : 'Penumbral duration';
  String get workspacePartialDuration =>
      languageCode == 'zh' ? '偏食阶段时长' : 'Partial phase duration';
  String get workspaceTotalityDuration =>
      languageCode == 'zh' ? '全食阶段时长' : 'Totality duration';
  String get workspaceLunarPhase =>
      languageCode == 'zh' ? '当前阶段' : 'Current phase';
  String get workspaceMoonAzimuth =>
      languageCode == 'zh' ? '月球方位角' : 'Moon azimuth';
  String get workspaceMoonDistance =>
      languageCode == 'zh' ? '站心月距' : 'Topocentric lunar distance';
  String get workspaceShadowRadiiKm =>
      languageCode == 'zh' ? '影半径（千米）' : 'Shadow radii (km)';
  String get workspaceOffsetFromMaximum =>
      languageCode == 'zh' ? '距食甚' : 'Offset from maximum';
  String get workspaceInterval => languageCode == 'zh' ? '相邻间隔' : 'Interval';
  String get workspaceBeforeMaximum =>
      languageCode == 'zh' ? '食甚前' : 'before maximum';
  String get workspaceAfterMaximum =>
      languageCode == 'zh' ? '食甚后' : 'after maximum';
  String get workspaceOutsideEclipse =>
      languageCode == 'zh' ? '食外' : 'Outside eclipse';
  String get workspacePenumbralPhase =>
      languageCode == 'zh' ? '半影食阶段' : 'Penumbral phase';
  String get workspacePartialPhase =>
      languageCode == 'zh' ? '偏食阶段' : 'Partial phase';
  String get workspaceTotalPhase =>
      languageCode == 'zh' ? '全食阶段' : 'Total phase';
  String get workspaceObserver => languageCode == 'zh' ? '观察地点' : 'Observer';
  String get workspaceCurrentlyVisible =>
      languageCode == 'zh' ? '当前是否可见' : 'Currently visible';
  String get workspaceVisible => languageCode == 'zh' ? '可见' : 'Visible';
  String get workspaceNotVisible =>
      languageCode == 'zh' ? '不可见' : 'Not visible';
  String get workspaceLocalObservation =>
      languageCode == 'zh' ? '本地观测' : 'Local observation';
  String get workspaceLocalObservationHint => languageCode == 'zh'
      ? '拖动“食过程”中的时间游标进入事件时段，即可计算当前位置的瞬时观测数据。'
      : 'Move the process cursor into the event interval to calculate local circumstances.';
  String get workspaceDetailedData =>
      languageCode == 'zh' ? '详细数据' : 'Detailed data';
  String get workspaceSunEarthDistance =>
      languageCode == 'zh' ? '日地距离' : 'Sun–Earth distance';
  String get workspaceMaximumLocation =>
      languageCode == 'zh' ? '食甚位置' : 'Maximum location';
  String get workspaceOverview => languageCode == 'zh' ? '事件概览' : 'Overview';
  String get workspaceVisibility =>
      languageCode == 'zh' ? '全球可见性' : 'Visibility';
  String get workspaceBesselOverview =>
      languageCode == 'zh' ? '贝塞尔概略' : 'Besselian overview';
  String get workspaceSurfaceLimits =>
      languageCode == 'zh' ? '地表食界' : 'Surface limits';
  String get workspaceAnalysisData =>
      languageCode == 'zh' ? '分析与数据' : 'Analysis & data';
  String get workspaceOverlaySurfaceLimits =>
      languageCode == 'zh' ? '叠加地表食界' : 'Overlay surface limits';
  String get workspaceProcess => languageCode == 'zh' ? '过程演变' : 'Process';
  String get workspaceAnalysis => languageCode == 'zh' ? '几何分析' : 'Analysis';
  String get workspaceData => languageCode == 'zh' ? '详细数据' : 'Data';
}

({int year, int month, int day}) _dateParts(Object date) => switch (date) {
  DateTime value => (year: value.year, month: value.month, day: value.day),
  AstroDateTime value => (year: value.year, month: value.month, day: value.day),
  _ => throw ArgumentError.value(date, 'date', 'Unsupported date type'),
};

String _romanizeGanZhi(String value) {
  const names = {
    '甲': 'Jia',
    '乙': 'Yi',
    '丙': 'Bing',
    '丁': 'Ding',
    '戊': 'Wu',
    '己': 'Ji',
    '庚': 'Geng',
    '辛': 'Xin',
    '壬': 'Ren',
    '癸': 'Gui',
    '子': 'Zi',
    '丑': 'Chou',
    '寅': 'Yin',
    '卯': 'Mao',
    '辰': 'Chen',
    '巳': 'Si',
    '午': 'Wu',
    '未': 'Wei',
    '申': 'Shen',
    '酉': 'You',
    '戌': 'Xu',
    '亥': 'Hai',
  };
  return value
      .split('')
      .map((character) => names[character] ?? character)
      .join();
}

extension AppLocalizationsExtension on BuildContext {
  GeneratedAppLocalizations get l10n => GeneratedAppLocalizations.of(this);
}
