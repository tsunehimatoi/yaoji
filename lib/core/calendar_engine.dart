import 'dart:math' as math;

import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';
import 'atmospheric_conditions.dart';
import 'observer_models.dart';
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/delta_t.dart' show dtT;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/math_utils.dart'
    show llrConv, pGst, rad, rad2mrad, rad2rrad;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/nutation.dart' show hcjj;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/solar_lunar_pos.dart'
    show eCoord, eLon, mCoord, mLon, sALon, xl0Calc;
// ignore: implementation_imports
import 'package:sxwnl_spa_dart/src/sxwnl/szj.dart';

const int minimumSupportedYear = -4712;
const int maximumSupportedYear = 9999;

class ObserverPlace {
  const ObserverPlace({
    required this.name,
    required this.longitude,
    required this.latitude,
    required this.timezone,
    this.geonameId,
  });

  final String name;
  final double longitude;
  final double latitude;
  final double timezone;
  final int? geonameId;

  Location get location => Location(longitude, latitude);

  static const beijing = ObserverPlace(
    name: '北京',
    longitude: 116.4074,
    latitude: 39.9042,
    timezone: 8,
  );
}

enum PrecisionLevel { observed, modelled, extrapolated, speculative }

class PrecisionEstimate {
  const PrecisionEstimate({required this.level});

  final PrecisionLevel level;

  bool get shouldWarn =>
      level == PrecisionLevel.extrapolated ||
      level == PrecisionLevel.speculative;

  static PrecisionEstimate forYear(int year) {
    if (year >= 1600 && year <= 2050) {
      return const PrecisionEstimate(level: PrecisionLevel.observed);
    }
    if (year >= -1000 && year <= 3000) {
      return const PrecisionEstimate(level: PrecisionLevel.modelled);
    }
    if (year >= -2000 && year <= 5000) {
      return const PrecisionEstimate(level: PrecisionLevel.extrapolated);
    }
    return const PrecisionEstimate(level: PrecisionLevel.speculative);
  }
}

enum CompassDirection {
  north,
  northeast,
  east,
  southeast,
  south,
  southwest,
  west,
  northwest,
}

class HorizontalPosition {
  const HorizontalPosition({required this.altitude, required this.azimuth});

  final double altitude;
  final double azimuth;

  CompassDirection get direction =>
      CompassDirection.values[((azimuth + 22.5) ~/ 45) % 8];
}

enum MoonPhase {
  newMoon,
  waxingCrescent,
  firstQuarter,
  waxingGibbous,
  fullMoon,
  waningGibbous,
  thirdQuarter,
  waningCrescent;

  static MoonPhase? fromSourceName(String? value) => switch (value) {
    null || '' => null,
    '朔' || '新月' => MoonPhase.newMoon,
    '峨眉月' => MoonPhase.waxingCrescent,
    '上弦' || '上弦月' => MoonPhase.firstQuarter,
    '盈凸月' => MoonPhase.waxingGibbous,
    '望' || '满月' => MoonPhase.fullMoon,
    '虧凸月' || '亏凸月' => MoonPhase.waningGibbous,
    '下弦' || '下弦月' => MoonPhase.thirdQuarter,
    '殘月' || '残月' => MoonPhase.waningCrescent,
    _ => null,
  };
}

enum SolarTerm {
  lichun,
  yushui,
  jingzhe,
  chunfen,
  qingming,
  guyu,
  lixia,
  xiaoman,
  mangzhong,
  xiazhi,
  xiaoshu,
  dashu,
  liqiu,
  chushu,
  bailu,
  qiufen,
  hanlu,
  shuangjiang,
  lidong,
  xiaoxue,
  daxue,
  dongzhi,
  xiaohan,
  dahan;

  static SolarTerm? fromSourceName(String? value) => switch (value) {
    null || '' => null,
    '立春' => SolarTerm.lichun,
    '雨水' => SolarTerm.yushui,
    '惊蛰' => SolarTerm.jingzhe,
    '春分' => SolarTerm.chunfen,
    '清明' => SolarTerm.qingming,
    '谷雨' => SolarTerm.guyu,
    '立夏' => SolarTerm.lixia,
    '小满' => SolarTerm.xiaoman,
    '芒种' => SolarTerm.mangzhong,
    '夏至' => SolarTerm.xiazhi,
    '小暑' => SolarTerm.xiaoshu,
    '大暑' => SolarTerm.dashu,
    '立秋' => SolarTerm.liqiu,
    '处暑' => SolarTerm.chushu,
    '白露' => SolarTerm.bailu,
    '秋分' => SolarTerm.qiufen,
    '寒露' => SolarTerm.hanlu,
    '霜降' => SolarTerm.shuangjiang,
    '立冬' => SolarTerm.lidong,
    '小雪' => SolarTerm.xiaoxue,
    '大雪' => SolarTerm.daxue,
    '冬至' => SolarTerm.dongzhi,
    '小寒' => SolarTerm.xiaohan,
    '大寒' => SolarTerm.dahan,
    _ => throw ArgumentError.value(value, 'value', 'Unknown solar term'),
  };
}

class MoonState {
  const MoonState({
    required this.phase,
    required this.age,
    required this.illumination,
    required this.angle,
  });

  final MoonPhase phase;
  final double age;
  final double illumination;
  final double angle;
}

class SkySample {
  const SkySample({
    required this.time,
    required this.minuteOfDay,
    required this.sun,
    required this.moon,
    required this.moonState,
  });

  final AstroDateTime time;
  final int minuteOfDay;
  final HorizontalPosition sun;
  final HorizontalPosition moon;
  final MoonState moonState;
}

class SubsolarPoint {
  const SubsolarPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

class RiseSetInfo {
  const RiseSetInfo({
    this.rise,
    this.transit,
    this.set,
    this.civilDawn,
    this.civilDusk,
    this.nauticalDawn,
    this.nauticalDusk,
    this.astronomicalDawn,
    this.astronomicalDusk,
    this.polarStatus = PolarStatus.none,
  });

  final AstroDateTime? rise;
  final AstroDateTime? transit;
  final AstroDateTime? set;
  final AstroDateTime? civilDawn;
  final AstroDateTime? civilDusk;
  final AstroDateTime? nauticalDawn;
  final AstroDateTime? nauticalDusk;
  final AstroDateTime? astronomicalDawn;
  final AstroDateTime? astronomicalDusk;
  final PolarStatus polarStatus;

  List<({AstroDateTime start, AstroDateTime end})> get civilTwilightIntervals {
    final dawn = civilDawn;
    final dusk = civilDusk;
    final sunrise = rise;
    final sunset = set;

    if (sunrise == null && sunset == null) {
      return dawn != null && dusk != null
          ? [(start: dawn, end: dusk)]
          : const [];
    }

    return [
      if (dawn != null && sunrise != null) (start: dawn, end: sunrise),
      if (sunset != null && dusk != null) (start: sunset, end: dusk),
    ];
  }
}

class CalendarDay {
  const CalendarDay({
    required this.date,
    required this.lunar,
    required this.ganZhiDay,
    required this.weekday,
    this.solarTerm,
    this.moonPhase,
    this.festivals = const [],
    this.seasonalMarkers = const [],
  });

  final AstroDateTime date;
  final LunarDate lunar;
  final String ganZhiDay;
  final int weekday;
  final SolarTerm? solarTerm;
  final MoonPhase? moonPhase;
  final List<CalendarFestival> festivals;
  final List<SeasonalMarker> seasonalMarkers;

  CalendarFestival? get primaryFestival =>
      festivals.isEmpty ? null : festivals.first;
}

class CalendarFestival {
  const CalendarFestival({
    required this.id,
    required this.name,
    required this.shortName,
    required this.level,
  });

  final FestivalId id;
  final String name;
  final String shortName;
  final FestivalLevel level;
}

enum FestivalId {
  newYear,
  springFestival,
  lanternFestival,
  qingming,
  dragonBoat,
  qixi,
  midAutumn,
  doubleNinth,
  laba,
  lunarNewYearsEve,
  christmas,
  valentines,
  other;

  static FestivalId fromSourceName(String value) => switch (value) {
    '元旦' => FestivalId.newYear,
    '春节' => FestivalId.springFestival,
    '元宵节' => FestivalId.lanternFestival,
    '清明' => FestivalId.qingming,
    '端午节' => FestivalId.dragonBoat,
    '七夕节' => FestivalId.qixi,
    '中秋节' => FestivalId.midAutumn,
    '重阳节' => FestivalId.doubleNinth,
    '腊八节' => FestivalId.laba,
    '除夕' => FestivalId.lunarNewYearsEve,
    '圣诞节' => FestivalId.christmas,
    '情人节' => FestivalId.valentines,
    _ => FestivalId.other,
  };
}

enum SeasonalMarkerKind {
  ninePeriod,
  earlyFu,
  middleFu,
  lateFu,
  plumRainStart,
  plumRainEnd,
}

class SeasonalMarker {
  const SeasonalMarker(this.kind, {this.period, this.day = 1});

  final SeasonalMarkerKind kind;
  final int? period;
  final int day;

  static SeasonalMarker? fromSourceName(String source) {
    final value = source.replaceAll('『', '').replaceAll('』', '');
    const chineseNumbers = {
      '一': 1,
      '二': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
    };
    final nine = RegExp(r'^([一二三四五六七八九])九(?:第(\d+)天)?$').firstMatch(value);
    if (nine != null) {
      return SeasonalMarker(
        SeasonalMarkerKind.ninePeriod,
        period: chineseNumbers[nine.group(1)]!,
        day: int.tryParse(nine.group(2) ?? '') ?? 1,
      );
    }
    final fu = RegExp(r'^(初伏|中伏|末伏)(?:第(\d+)天)?$').firstMatch(value);
    if (fu != null) {
      final kind = switch (fu.group(1)) {
        '初伏' => SeasonalMarkerKind.earlyFu,
        '中伏' => SeasonalMarkerKind.middleFu,
        _ => SeasonalMarkerKind.lateFu,
      };
      return SeasonalMarker(kind, day: int.tryParse(fu.group(2) ?? '') ?? 1);
    }
    return switch (value) {
      '入梅' => const SeasonalMarker(SeasonalMarkerKind.plumRainStart),
      '出梅' => const SeasonalMarker(SeasonalMarkerKind.plumRainEnd),
      _ => null,
    };
  }
}

class IslamicDate {
  const IslamicDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;
}

enum ZodiacSign {
  aries,
  taurus,
  gemini,
  cancer,
  leo,
  virgo,
  libra,
  scorpio,
  sagittarius,
  capricorn,
  aquarius,
  pisces;

  static ZodiacSign fromSourceName(String value) => switch (value) {
    '白羊座' => ZodiacSign.aries,
    '金牛座' => ZodiacSign.taurus,
    '双子座' => ZodiacSign.gemini,
    '巨蟹座' => ZodiacSign.cancer,
    '狮子座' => ZodiacSign.leo,
    '处女座' => ZodiacSign.virgo,
    '天秤座' => ZodiacSign.libra,
    '天蝎座' => ZodiacSign.scorpio,
    '射手座' => ZodiacSign.sagittarius,
    '摩羯座' => ZodiacSign.capricorn,
    '水瓶座' => ZodiacSign.aquarius,
    '双鱼座' => ZodiacSign.pisces,
    _ => throw ArgumentError.value(value, 'value', 'Unknown zodiac sign'),
  };
}

class CalendarDayDetails {
  const CalendarDayDetails({
    required this.weekday,
    required this.zodiac,
    required this.huangdiYear,
    required this.islamicDate,
    required this.julianDay,
    required this.j2000Days,
    required this.termOnDate,
    required this.nextTerm,
    required this.festivals,
    required this.seasonalMarkers,
  });

  final int weekday;
  final ZodiacSign zodiac;
  final int huangdiYear;
  final IslamicDate islamicDate;
  final int julianDay;
  final double j2000Days;
  final JieQiResult? termOnDate;
  final JieQiResult? nextTerm;
  final List<CalendarFestival> festivals;
  final List<SeasonalMarker> seasonalMarkers;
}

class DaySnapshot {
  const DaySnapshot({
    required this.date,
    required this.lunar,
    required this.ganZhi,
    required this.currentTerm,
    required this.nextTerm,
    required this.sun,
    required this.moon,
    required this.sunPosition,
    required this.moonPosition,
    required this.moonState,
    required this.precision,
  });

  final AstroDateTime date;
  final LunarDate lunar;
  final GanZhiResult ganZhi;
  final JieQiResult? currentTerm;
  final JieQiResult? nextTerm;
  final RiseSetInfo sun;
  final RiseSetInfo moon;
  final HorizontalPosition sunPosition;
  final HorizontalPosition moonPosition;
  final MoonState moonState;
  final PrecisionEstimate precision;

  List<({AstroDateTime start, AstroDateTime end})> get moonVisibilityIntervals {
    final midnight = AstroDateTime(date.year, date.month, date.day);
    final nextMidnight = midnight.add(const Duration(days: 1));
    final rise = moon.rise;
    final set = moon.set;
    if (rise == null && set == null) {
      return moon.polarStatus == PolarStatus.polarDay
          ? [(start: midnight, end: nextMidnight)]
          : const [];
    }
    if (rise == null) {
      return [(start: midnight, end: set!)];
    }
    if (set == null) {
      return [(start: rise, end: nextMidnight)];
    }
    if (set.isBefore(rise)) {
      return [(start: midnight, end: set), (start: rise, end: nextMidnight)];
    }
    return [(start: rise, end: set)];
  }

  Duration? get daylight {
    if (sun.polarStatus == PolarStatus.polarDay) {
      return const Duration(days: 1);
    }
    if (sun.polarStatus == PolarStatus.polarNight) {
      return Duration.zero;
    }
    final midnight = AstroDateTime(date.year, date.month, date.day);
    final nextMidnight = midnight.add(const Duration(days: 1));
    if (sun.rise == null && sun.set != null) {
      return sun.set!.difference(midnight);
    }
    if (sun.rise != null && sun.set == null) {
      return nextMidnight.difference(sun.rise!);
    }
    if (sun.rise == null || sun.set == null) return null;
    var value = sun.set!.difference(sun.rise!);
    if (value.isNegative) value += const Duration(days: 1);
    return value;
  }
}

class _DayInvariants {
  const _DayInvariants({
    required this.year,
    required this.month,
    required this.day,
    required this.place,
    required this.atmosphere,
    required this.lunar,
    required this.currentTerm,
    required this.nextTerm,
    required this.sun,
    required this.moon,
    required this.precision,
  });

  final int year;
  final int month;
  final int day;
  final ObserverPlace place;
  final AtmosphericConditions atmosphere;
  final LunarDate lunar;
  final JieQiResult? currentTerm;
  final JieQiResult? nextTerm;
  final RiseSetInfo sun;
  final RiseSetInfo moon;
  final PrecisionEstimate precision;
}

class _DailyCrossings {
  const _DailyCrossings({
    required this.rise,
    required this.set,
    required this.minimum,
    required this.maximum,
  });

  final AstroDateTime? rise;
  final AstroDateTime? set;
  final double minimum;
  final double maximum;
}

_DayInvariants? _cachedDayInvariants;

class CalendarEngine {
  const CalendarEngine();

  static const _supplementalSolarFestivals =
      <
        String,
        List<
          ({String name, String shortName, int startYear, FestivalLevel level})
        >
      >{
        '0101': [
          (
            name: '元旦',
            shortName: '元旦',
            startYear: 1912,
            level: FestivalLevel.statutory,
          ),
        ],
        '0308': [
          (
            name: '国际劳动妇女节',
            shortName: '妇女节',
            startYear: 1910,
            level: FestivalLevel.popular,
          ),
        ],
        '0501': [
          (
            name: '国际劳动节',
            shortName: '劳动节',
            startYear: 1950,
            level: FestivalLevel.statutory,
          ),
        ],
        '0504': [
          (
            name: '中国青年节',
            shortName: '青年节',
            startYear: 1949,
            level: FestivalLevel.popular,
          ),
        ],
        '0601': [
          (
            name: '国际儿童节',
            shortName: '儿童节',
            startYear: 1950,
            level: FestivalLevel.popular,
          ),
        ],
        '0701': [
          (
            name: '中国共产党成立纪念日',
            shortName: '建党节',
            startYear: 1921,
            level: FestivalLevel.historical,
          ),
        ],
        '0707': [
          (
            name: '中国人民抗日战争纪念日',
            shortName: '抗战纪念',
            startYear: 1937,
            level: FestivalLevel.historical,
          ),
        ],
        '0801': [
          (
            name: '中国人民解放军建军节',
            shortName: '建军节',
            startYear: 1927,
            level: FestivalLevel.historical,
          ),
        ],
        '0903': [
          (
            name: '中国人民抗日战争胜利纪念日',
            shortName: '抗战胜利',
            startYear: 1945,
            level: FestivalLevel.historical,
          ),
        ],
        '0910': [
          (
            name: '教师节',
            shortName: '教师节',
            startYear: 1985,
            level: FestivalLevel.popular,
          ),
        ],
        '0918': [
          (
            name: '九一八事变纪念日',
            shortName: '九一八',
            startYear: 1931,
            level: FestivalLevel.historical,
          ),
        ],
        '1001': [
          (
            name: '中华人民共和国国庆节',
            shortName: '国庆节',
            startYear: 1949,
            level: FestivalLevel.statutory,
          ),
        ],
        '1213': [
          (
            name: '南京大屠杀死难者国家公祭日',
            shortName: '国家公祭日',
            startYear: 2014,
            level: FestivalLevel.historical,
          ),
        ],
      };

  DaySnapshot day(
    AstroDateTime localDateTime,
    ObserverPlace place, {
    AtmosphericConditions atmosphere = const AtmosphericConditions(),
  }) {
    _checkYear(localDateTime.year);
    final local = localDateTime;
    final utc = local.subtract(
      Duration(minutes: (place.timezone * 60).round()),
    );
    final solar = calcTrueSolarTime(
      local,
      place.location,
      timezone: place.timezone,
      method: SolarCalcMethod.sxwnl,
    );
    final ganZhi = calcGanZhiAstroDate(utc, solar.trueSolarTime);

    final cached = _cachedDayInvariants;
    late final _DayInvariants invariants;
    if (cached != null &&
        cached.year == local.year &&
        cached.month == local.month &&
        cached.day == local.day &&
        cached.place == place &&
        cached.atmosphere == atmosphere) {
      invariants = cached;
    } else {
      final dateAtNoon = AstroDateTime(local.year, local.month, local.day, 12);
      invariants = _DayInvariants(
        year: local.year,
        month: local.month,
        day: local.day,
        place: place,
        atmosphere: atmosphere,
        lunar: LunarDate.fromSolar(local),
        currentTerm: getPrevJieQi(local),
        nextTerm: getNextJieQi(local),
        sun: _sunRiseSet(dateAtNoon, place, atmosphere),
        moon: _moonRiseSet(dateAtNoon, place, atmosphere),
        precision: PrecisionEstimate.forYear(local.year),
      );
      _cachedDayInvariants = invariants;
    }

    return DaySnapshot(
      date: local,
      lunar: invariants.lunar,
      ganZhi: ganZhi,
      currentTerm: invariants.currentTerm,
      nextTerm: invariants.nextTerm,
      sun: invariants.sun,
      moon: invariants.moon,
      sunPosition: _horizontal(local, place, atmosphere, isMoon: false),
      moonPosition: _horizontal(local, place, atmosphere, isMoon: true),
      moonState: _moonState(local),
      precision: invariants.precision,
    );
  }

  List<CalendarDay> month(int year, int month) {
    _checkYear(year);
    if (month < 1 || month > 12) {
      throw RangeError.range(month, 1, 12, 'month');
    }
    final first = AstroDateTime(year, month, 1, 12);
    final next = month == 12
        ? AstroDateTime(year + 1, 1, 1, 12)
        : AstroDateTime(year, month + 1, 1, 12);
    final count = (next.toJ2000() - first.toJ2000()).round();
    final terms = <String, JieQiResult>{};
    for (final item in [
      ...getYearJieQi(year - 1),
      ...getYearJieQi(year),
      ...getYearJieQi(year + 1),
    ]) {
      terms[_dateKey(item.dateTime)] = item;
    }

    return List.generate(count, (index) {
      final date = first.add(Duration(days: index));
      final phase = AstroEvents.getMoonPhase(date, use8Phases: false);
      final lunar = LunarDate.fromSolar(date);
      final ganZhi = dayGanZhi(date);
      final rawFestivals = FestivalEngine.getFestivals(date, lunar, ganZhi);
      return CalendarDay(
        date: date,
        lunar: lunar,
        ganZhiDay: ganZhi.toString(),
        weekday: _weekday(date),
        solarTerm: SolarTerm.fromSourceName(terms[_dateKey(date)]?.name),
        moonPhase: MoonPhase.fromSourceName(phase?.name),
        festivals: _festivals(date, rawFestivals),
        seasonalMarkers: _seasonalMarkers(rawFestivals, milestonesOnly: true),
      );
    });
  }

  CalendarDayDetails calendarDetails(DaySnapshot data) {
    final date = AstroDateTime(
      data.date.year,
      data.date.month,
      data.date.day,
      12,
    );
    final termOnDate = getYearJieQi(date.year).where((term) {
      final value = term.dateTime;
      return value.year == date.year &&
          value.month == date.month &&
          value.day == date.day;
    }).firstOrNull;
    final rawFestivals = FestivalEngine.getFestivals(
      date,
      data.lunar,
      dayGanZhi(date),
    );
    return CalendarDayDetails(
      weekday: _weekday(date),
      zodiac: ZodiacSign.fromSourceName(AstroEvents.getConstellation(date)),
      huangdiYear: date.year + 2698,
      islamicDate: _islamicDate(date),
      julianDay: date.toJulianDay().round(),
      j2000Days: date.toJ2000(),
      termOnDate: termOnDate,
      nextTerm: data.nextTerm,
      festivals: _festivals(date, rawFestivals),
      seasonalMarkers: _seasonalMarkers(rawFestivals),
    );
  }

  HorizontalPosition horizontalPosition(
    AstroDateTime local,
    ObserverPlace place, {
    required bool isMoon,
    AtmosphericConditions atmosphere = const AtmosphericConditions(),
  }) => _horizontal(local, place, atmosphere, isMoon: isMoon);

  RiseSetInfo sunEvents(
    AstroDateTime localDate,
    ObserverPlace place, {
    AtmosphericConditions atmosphere = const AtmosphericConditions(),
  }) {
    _checkYear(localDate.year);
    return _sunRiseSet(
      AstroDateTime(localDate.year, localDate.month, localDate.day, 12),
      place,
      atmosphere,
      includeTwilight: false,
    );
  }

  MoonState moonStateAt(AstroDateTime local) => _moonState(local);

  List<SkySample> skySamples(
    AstroDateTime date,
    ObserverPlace place, {
    int intervalMinutes = 30,
    AtmosphericConditions atmosphere = const AtmosphericConditions(),
  }) {
    final midnight = AstroDateTime(date.year, date.month, date.day);
    return [
      for (var minute = 0; minute <= 24 * 60; minute += intervalMinutes)
        () {
          final time = midnight.add(Duration(minutes: minute));
          return SkySample(
            time: time,
            minuteOfDay: minute,
            sun: _horizontal(time, place, atmosphere, isMoon: false),
            moon: _horizontal(time, place, atmosphere, isMoon: true),
            moonState: _moonState(time),
          );
        }(),
    ];
  }

  SubsolarPoint subsolarPoint(AstroDateTime local, ObserverPlace place) {
    final jdUt = local.toJ2000() - place.timezone / 24;
    final deltaT = dtT(jdUt);
    final t = (jdUt + deltaT) / 36525;
    final equatorial = llrConv([
      eLon(t, -1) + math.pi - 20.5 / rad,
      0.0,
      1.0,
    ], hcjj(t));
    final longitude = rad2rrad(equatorial[0] - pGst(jdUt, deltaT));
    return SubsolarPoint(
      latitude: equatorial[1] * 180 / math.pi,
      longitude: longitude * 180 / math.pi,
    );
  }

  RiseSetInfo _sunRiseSet(
    AstroDateTime localNoon,
    ObserverPlace place,
    AtmosphericConditions atmosphere, {
    bool includeTwilight = true,
  }) {
    final midnight = AstroDateTime(
      localNoon.year,
      localNoon.month,
      localNoon.day,
    );
    final altitudeCache = <double, double>{};
    const sunriseThresholdDegrees = -50 / 60;

    double geometricAltitude(AstroDateTime time) => altitudeCache.putIfAbsent(
      time.toJ2000(),
      () => _horizontal(time, place, atmosphere, isMoon: false).altitude,
    );
    final riseSet = _dailyCrossings(
      midnight: midnight,
      valueAt: (time) => geometricAltitude(time) - sunriseThresholdDegrees,
    );
    _DailyCrossings twilight(double altitudeDegrees) {
      return _dailyCrossings(
        midnight: midnight,
        valueAt: (time) => geometricAltitude(time) - altitudeDegrees,
      );
    }

    final civil = includeTwilight ? twilight(-6) : null;
    final nautical = includeTwilight ? twilight(-12) : null;
    final astronomical = includeTwilight ? twilight(-18) : null;
    final status = riseSet.rise == null && riseSet.set == null
        ? (riseSet.minimum >= 0
              ? PolarStatus.polarDay
              : riseSet.maximum <= 0
              ? PolarStatus.polarNight
              : PolarStatus.none)
        : PolarStatus.none;

    final jdUtNoon = localNoon.toJ2000() - place.timezone / 24;
    final solver = SZJ()
      ..L = place.longitude * math.pi / 180
      ..fa = place.latitude * math.pi / 180;
    final legacy = solver.st(jdUtNoon);
    AstroDateTime convert(double value) =>
        AstroDateTime.fromJ2000(value + place.timezone / 24);
    return RiseSetInfo(
      rise: riseSet.rise == null ? null : convert(legacy.s),
      transit: convert(legacy.z),
      set: riseSet.set == null ? null : convert(legacy.j),
      civilDawn: civil?.rise == null ? null : convert(legacy.c),
      civilDusk: civil?.set == null ? null : convert(legacy.h),
      nauticalDawn: nautical?.rise == null ? null : convert(legacy.c2),
      nauticalDusk: nautical?.set == null ? null : convert(legacy.h2),
      astronomicalDawn: astronomical?.rise == null ? null : convert(legacy.c3),
      astronomicalDusk: astronomical?.set == null ? null : convert(legacy.h3),
      polarStatus: status,
    );
  }

  RiseSetInfo _moonRiseSet(
    AstroDateTime localNoon,
    ObserverPlace place,
    AtmosphericConditions atmosphere,
  ) {
    final midnight = AstroDateTime(
      localNoon.year,
      localNoon.month,
      localNoon.day,
    );
    final altitudeCache = <double, double>{};
    final semidiameterDegrees = _angularSemidiameterDegrees(
      localNoon,
      place,
      isMoon: true,
    );
    final riseSetThresholdDegrees = -semidiameterDegrees - 34 / 60;
    double geometricAltitude(AstroDateTime time) => altitudeCache.putIfAbsent(
      time.toJ2000(),
      () => _horizontal(time, place, atmosphere, isMoon: true).altitude,
    );
    final riseSet = _dailyCrossings(
      midnight: midnight,
      valueAt: (time) => geometricAltitude(time) - riseSetThresholdDegrees,
    );
    final status = riseSet.rise == null && riseSet.set == null
        ? (riseSet.minimum >= 0
              ? PolarStatus.polarDay
              : riseSet.maximum <= 0
              ? PolarStatus.polarNight
              : PolarStatus.none)
        : PolarStatus.none;
    final jdUtNoon = localNoon.toJ2000() - place.timezone / 24;
    final solver = SZJ()
      ..L = place.longitude * math.pi / 180
      ..fa = place.latitude * math.pi / 180;
    final legacy = solver.mt(jdUtNoon);
    AstroDateTime convert(double value) =>
        AstroDateTime.fromJ2000(value + place.timezone / 24);
    final transit = convert(legacy.z);
    return RiseSetInfo(
      rise: riseSet.rise,
      transit:
          transit.year == localNoon.year &&
              transit.month == localNoon.month &&
              transit.day == localNoon.day
          ? transit
          : null,
      set: riseSet.set,
      polarStatus: status,
    );
  }

  _DailyCrossings _dailyCrossings({
    required AstroDateTime midnight,
    required double Function(AstroDateTime) valueAt,
  }) {
    const step = Duration(minutes: 30);
    final end = midnight.add(const Duration(days: 1));
    final samples = <({AstroDateTime time, double value})>[];
    var minimumTime = midnight;
    var maximumTime = midnight;
    var minimum = valueAt(midnight);
    var maximum = minimum;
    samples.add((time: midnight, value: minimum));

    for (
      var time = midnight.add(step);
      !time.isAfter(end);
      time = time.add(step)
    ) {
      final value = valueAt(time);
      samples.add((time: time, value: value));
      if (value < minimum) {
        minimum = value;
        minimumTime = time;
      }
      if (value > maximum) {
        maximum = value;
        maximumTime = time;
      }
    }

    final refinedMinimumTime = _refineExtremeTime(
      center: minimumTime,
      radius: step,
      start: midnight,
      end: end,
      valueAt: valueAt,
      maximize: false,
    );
    final refinedMaximumTime = _refineExtremeTime(
      center: maximumTime,
      radius: step,
      start: midnight,
      end: end,
      valueAt: valueAt,
      maximize: true,
    );
    minimum = valueAt(refinedMinimumTime);
    maximum = valueAt(refinedMaximumTime);
    samples
      ..add((time: refinedMinimumTime, value: minimum))
      ..add((time: refinedMaximumTime, value: maximum))
      ..sort((a, b) => a.time.compareTo(b.time));

    AstroDateTime? rise;
    AstroDateTime? set;
    for (var index = 1; index < samples.length; index++) {
      final previous = samples[index - 1];
      final current = samples[index];
      if (previous.time == current.time) continue;
      if (previous.value <= 0 && current.value > 0 && rise == null) {
        rise = _refineCrossing(previous.time, current.time, valueAt);
      } else if (previous.value >= 0 && current.value < 0 && set == null) {
        set = _refineCrossing(previous.time, current.time, valueAt);
      }
    }
    return _DailyCrossings(
      rise: rise,
      set: set,
      minimum: minimum,
      maximum: maximum,
    );
  }

  AstroDateTime _refineCrossing(
    AstroDateTime first,
    AstroDateTime second,
    double Function(AstroDateTime) valueAt,
  ) {
    var low = first;
    var high = second;
    var lowValue = valueAt(low);
    while (high.difference(low).inSeconds > 1) {
      final middle = low.add(
        Duration(seconds: high.difference(low).inSeconds ~/ 2),
      );
      final middleValue = valueAt(middle);
      if ((lowValue <= 0) == (middleValue <= 0)) {
        low = middle;
        lowValue = middleValue;
      } else {
        high = middle;
      }
    }
    return high;
  }

  AstroDateTime _refineExtremeTime({
    required AstroDateTime center,
    required Duration radius,
    required AstroDateTime start,
    required AstroDateTime end,
    required double Function(AstroDateTime) valueAt,
    required bool maximize,
  }) {
    var low = center.subtract(radius);
    var high = center.add(radius);
    if (low.isBefore(start)) low = start;
    if (high.isAfter(end)) high = end;
    while (high.difference(low).inSeconds > 2) {
      final span = high.difference(low).inSeconds;
      final left = low.add(Duration(seconds: span ~/ 3));
      final right = high.subtract(Duration(seconds: span ~/ 3));
      if ((valueAt(left) < valueAt(right)) == maximize) {
        low = left;
      } else {
        high = right;
      }
    }
    return low.add(Duration(seconds: high.difference(low).inSeconds ~/ 2));
  }

  double _angularSemidiameterDegrees(
    AstroDateTime local,
    ObserverPlace place, {
    required bool isMoon,
  }) {
    final jdUt = local.toJ2000() - place.timezone / 24;
    final t = (jdUt + dtT(jdUt)) / 36525;
    if (isMoon) {
      const moonRadiusKm = 1737.4;
      final distanceKm = mCoord(t, -1, -1, -1)[2];
      return math.asin(moonRadiusKm / distanceKm) * 180 / math.pi;
    }
    const solarRadiusKm = 695700.0;
    const astronomicalUnitKm = 149597870.7;
    final distanceKm = xl0Calc(0, 2, t, -1) * astronomicalUnitKm;
    return math.asin(solarRadiusKm / distanceKm) * 180 / math.pi;
  }

  HorizontalPosition _horizontal(
    AstroDateTime local,
    ObserverPlace place,
    AtmosphericConditions atmosphere, {
    required bool isMoon,
  }) {
    final jdUt = local.toJ2000() - place.timezone / 24;
    final deltaT = dtT(jdUt);
    final t = (jdUt + deltaT) / 36525;
    final ecliptic = isMoon
        ? mCoord(t, -1, -1, -1)
        : () {
            final earth = eCoord(t, -1, -1, -1);
            return [earth[0] + math.pi - 20.5 / rad, -earth[1], earth[2]];
          }();
    final equatorial = llrConv(ecliptic, hcjj(t));
    final bodyDistance = equatorial[2];
    final bodyX =
        bodyDistance * math.cos(equatorial[1]) * math.cos(equatorial[0]);
    final bodyY =
        bodyDistance * math.cos(equatorial[1]) * math.sin(equatorial[0]);
    final bodyZ = bodyDistance * math.sin(equatorial[1]);
    final observerEcef = Wgs84.geodeticToEcef(
      longitudeRadians: place.longitude * math.pi / 180,
      latitudeRadians: place.latitude * math.pi / 180,
      heightMeters: atmosphere.altitudeMeters,
    );
    final sidereal = pGst(jdUt, deltaT);
    final unitScale = isMoon ? 1000.0 : 149597870700.0;
    final observerX =
        (observerEcef.x * math.cos(sidereal) -
            observerEcef.y * math.sin(sidereal)) /
        unitScale;
    final observerY =
        (observerEcef.x * math.sin(sidereal) +
            observerEcef.y * math.cos(sidereal)) /
        unitScale;
    final observerZ = observerEcef.z / unitScale;
    final topocentricX = bodyX - observerX;
    final topocentricY = bodyY - observerY;
    final topocentricZ = bodyZ - observerZ;
    final topocentricDistance = math.sqrt(
      topocentricX * topocentricX +
          topocentricY * topocentricY +
          topocentricZ * topocentricZ,
    );
    final rightAscension = math.atan2(topocentricY, topocentricX);
    final declination = math.asin(
      (topocentricZ / topocentricDistance).clamp(-1.0, 1.0),
    );
    final hourAngle = rad2rrad(
      sidereal + place.longitude * math.pi / 180 - rightAscension,
    );
    final lat = place.latitude * math.pi / 180;
    final geometricAltitude = math.asin(
      (math.sin(lat) * math.sin(declination) +
              math.cos(lat) * math.cos(declination) * math.cos(hourAngle))
          .clamp(-1.0, 1.0),
    );
    final azimuth = rad2mrad(
      math.atan2(
            math.sin(hourAngle),
            math.cos(hourAngle) * math.sin(lat) -
                math.tan(declination) * math.cos(lat),
          ) +
          math.pi,
    );
    return HorizontalPosition(
      altitude: geometricAltitude * 180 / math.pi,
      azimuth: azimuth * 180 / math.pi,
    );
  }

  MoonState _moonState(AstroDateTime local) {
    final t = (local.toJ2000() + dtT(local.toJ2000())) / 36525;
    final phase = rad2mrad(mLon(t, -1) - sALon(t, -1));
    final fraction = phase / (2 * math.pi);
    final illumination = (1 - math.cos(phase)) / 2;
    final index = ((fraction * 8 + 0.5).floor()) % 8;
    return MoonState(
      phase: MoonPhase.values[index],
      age: fraction * 29.530588853,
      illumination: illumination,
      angle: phase,
    );
  }

  MoonState moonState(AstroDateTime local) => _moonState(local);

  List<CalendarFestival> _festivals(
    AstroDateTime date,
    List<Festival> rawFestivals,
  ) {
    final key =
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
    final ranked = <({CalendarFestival festival, int order})>[];
    final names = <String>{};
    var order = 0;

    for (final festival in _supplementalSolarFestivals[key] ?? const []) {
      if (date.year < festival.startYear || !names.add(festival.name)) {
        continue;
      }
      ranked.add((
        festival: CalendarFestival(
          id: FestivalId.fromSourceName(festival.name),
          name: festival.name,
          shortName: festival.shortName,
          level: festival.level,
        ),
        order: order++,
      ));
    }

    for (final festival in rawFestivals) {
      if (festival.level == FestivalLevel.solarTerm ||
          festival.source == FestivalSource.custom) {
        continue;
      }
      final name = _canonicalFestivalName(festival.name);
      if (!names.add(name)) continue;
      ranked.add((
        festival: CalendarFestival(
          id: FestivalId.fromSourceName(name),
          name: name,
          shortName: _shortFestivalName(name),
          level: festival.level,
        ),
        order: order++,
      ));
    }

    ranked.sort((a, b) {
      final priority = _festivalPriority(
        a.festival.level,
      ).compareTo(_festivalPriority(b.festival.level));
      return priority != 0 ? priority : a.order.compareTo(b.order);
    });
    return List.unmodifiable(ranked.map((item) => item.festival));
  }

  List<SeasonalMarker> _seasonalMarkers(
    List<Festival> rawFestivals, {
    bool milestonesOnly = false,
  }) {
    final values = rawFestivals
        .where((festival) => festival.source == FestivalSource.custom)
        .where((festival) => !milestonesOnly || !festival.name.contains('第'))
        .map((festival) => SeasonalMarker.fromSourceName(festival.name))
        .whereType<SeasonalMarker>()
        .toList();
    return List.unmodifiable(values);
  }

  int _festivalPriority(FestivalLevel level) => switch (level) {
    FestivalLevel.statutory => 0,
    FestivalLevel.traditional => 1,
    FestivalLevel.popular => 2,
    FestivalLevel.historical => 3,
    FestivalLevel.commemorative => 4,
    FestivalLevel.ethnic => 5,
    FestivalLevel.solarTerm => 6,
  };

  String _canonicalFestivalName(String value) {
    const aliases = {
      '妇女节': '国际劳动妇女节',
      '劳动节': '国际劳动节',
      '青年节': '中国青年节',
      '儿童节': '国际儿童节',
      '中共诞辰': '中国共产党成立纪念日',
      '抗日战争纪念日': '中国人民抗日战争纪念日',
      '建军节': '中国人民解放军建军节',
      '抗日战争胜利纪念': '中国人民抗日战争胜利纪念日',
      '国庆节': '中华人民共和国国庆节',
      '南京大屠杀纪念日': '南京大屠杀死难者国家公祭日',
    };
    return aliases[value] ?? value;
  }

  String _shortFestivalName(String value) {
    const aliases = {
      '中华人民共和国国庆节': '国庆节',
      '中国共产党成立纪念日': '建党节',
      '中国人民抗日战争纪念日': '抗战纪念',
      '中国人民抗日战争胜利纪念日': '抗战胜利',
      '南京大屠杀死难者国家公祭日': '国家公祭日',
    };
    final alias = aliases[value];
    if (alias != null) return alias;
    return value
        .replaceAll('纪念日', '')
        .replaceAll('纪念', '')
        .replaceAll('中国人民', '');
  }

  IslamicDate _islamicDate(AstroDateTime date) {
    final midnight = AstroDateTime(date.year, date.month, date.day);
    final jd = midnight.toJulianDay().floor() + 0.5;
    const epoch = 1948439.5;
    final year = ((30 * (jd - epoch) + 10646) / 10631).floor();
    final firstDay = _islamicToJulianDay(year, 1, 1);
    final month = math.min(12, ((jd - (29 + firstDay)) / 29.5).ceil() + 1);
    final day = (jd - _islamicToJulianDay(year, month, 1) + 1).floor();
    return IslamicDate(year, month, day);
  }

  double _islamicToJulianDay(int year, int month, int day) =>
      day +
      (29.5 * (month - 1)).ceil() +
      (year - 1) * 354 +
      ((3 + 11 * year) / 30).floor() +
      1948439.5 -
      1;

  int _weekday(AstroDateTime date) {
    // Julian-day weekday: 0 = Sunday, 1 = Monday, ... 6 = Saturday.
    // CalendarPage uses the ISO order Monday ... Sunday, so Sunday must wrap
    // to 7 instead of shifting every weekday by one.
    final value = ((date.toJulianDay() + 1.5).floor() % 7 + 7) % 7;
    return value == 0 ? 7 : value;
  }

  String _dateKey(AstroDateTime date) =>
      '${date.year}-${date.month}-${date.day}';

  void _checkYear(int year) {
    if (year < minimumSupportedYear || year > maximumSupportedYear) {
      throw RangeError.range(
        year,
        minimumSupportedYear,
        maximumSupportedYear,
        'year',
      );
    }
  }
}
