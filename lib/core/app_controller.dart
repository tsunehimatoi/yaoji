// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import 'calendar_engine.dart';
import 'atmospheric_conditions.dart';
import 'eclipse_engine.dart';
import 'environmental_service.dart';
import 'location_service.dart';
import 'location_storage.dart';
import 'preferences_storage.dart';
import 'reverse_geocoding_service.dart';
import 'timezone_service.dart';
import 'i18n/app_language.dart';
import '../ui/app_theme.dart';

enum TimeMode { realtime, expected }

enum AppNoticeKind {
  locating,
  locationResolved,
  locationFailed,
  locationUnsupported,
  locationServiceDisabled,
  locationPermissionDenied,
  locationPermissionDeniedForever,
  locationTimedOut,
  environmentManual,
  environmentReading,
  environmentUpdated,
  environmentUnavailable,
}

class AppNotice {
  const AppNotice(
    this.kind, {
    this.placeName,
    this.accuracyMeters,
    this.hasPressure = false,
    this.hasAltitude = false,
  });

  final AppNoticeKind kind;
  final String? placeName;
  final int? accuracyMeters;
  final bool hasPressure;
  final bool hasAltitude;
}

class AppController extends ChangeNotifier {
  AppController({
    CalendarEngine engine = const CalendarEngine(),
    EclipseEngine eclipseEngine = const EclipseEngine(),
    LocationService locationService = const LocationService(),
    PreferencesStorage? preferencesStorage,
    LocationStorage locationStorage = const LocationStorage(),
    ReverseGeocodingService reverseGeocodingService =
        const ReverseGeocodingService(),
    EnvironmentalService? environmentalService,
    TimezoneService? timezoneService,
    AstroDateTime? initialDate,
    AstroDateTime? initialRealtime,
  }) : _engine = engine,
       _eclipseEngine = eclipseEngine,
       _locationService = locationService,
       _preferencesStorage = preferencesStorage ?? locationStorage,
       _reverseGeocodingService = reverseGeocodingService,
       _environmentalService = environmentalService ?? EnvironmentalService() {
    _timezoneService = timezoneService ?? TimezoneService();
    _realtime = initialRealtime ?? _systemNow();
    if (initialDate != null) {
      _expected = initialDate;
      _timeMode = TimeMode.expected;
    } else {
      _expected = _realtime;
      _timeMode = TimeMode.realtime;
    }
    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tickRealtime(),
    );
    _preferencesReady = _loadPersistedPreferences();
  }

  final CalendarEngine _engine;
  final EclipseEngine _eclipseEngine;
  final LocationService _locationService;
  final PreferencesStorage _preferencesStorage;
  final ReverseGeocodingService _reverseGeocodingService;
  final EnvironmentalService _environmentalService;
  late final TimezoneService _timezoneService;
  late AstroDateTime _realtime;
  late AstroDateTime _expected;
  late TimeMode _timeMode;
  bool _disposed = false;
  late final Future<void> _preferencesReady;
  Timer? _clockTimer;
  final ValueNotifier<bool> darkModeNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<AppThemePreset> themePresetNotifier =
      ValueNotifier<AppThemePreset>(AppThemePreset.deepSpace);
  final ValueNotifier<AppLanguage> languageNotifier =
      ValueNotifier<AppLanguage>(AppLanguage.system);
  ObserverPlace _place = ObserverPlace.beijing;
  AppThemePreset _themePreset = AppThemePreset.deepSpace;
  bool _darkMode = true;
  AppLanguage _language = AppLanguage.system;
  bool _automaticTimezone = false;
  String? _timezoneName;
  bool _showFestivals = false;
  bool _showSolarTerms = true;
  bool _showCycles = true;

  DaySnapshot? _cachedSnapshot;
  CalendarDayDetails? _cachedCalendarDetails;
  List<CalendarDay>? _cachedMonth;
  String? _monthCacheKey;
  List<SkySample>? _cachedSkySamples;
  SubsolarPoint? _cachedSubsolarPoint;
  EclipseEvent? _cachedActiveEclipse;
  EclipseEvent? _cachedNextEclipse;
  EclipseEvent? _cachedNextSolarEclipse;
  EclipseMapState? _cachedEclipseMapState;
  bool _activeEclipseReady = false;
  bool _nextEclipseReady = false;
  bool _nextSolarEclipseReady = false;
  bool _eclipseMapStateReady = false;
  LocationRequestState _locationState = LocationRequestState.idle;
  AppNotice? _locationMessage;
  AtmosphericConditions _atmosphere = const AtmosphericConditions();
  bool _environmentLoading = false;
  AppNotice? _environmentMessage;
  ({AstroDateTime? sunrise, AstroDateTime? sunset})? _cachedUpcomingSolarEvents;
  String? _upcomingSolarEventsDateKey;

  AstroDateTime get selected =>
      _timeMode == TimeMode.realtime ? _realtime : _expected;
  AstroDateTime get realtime => _realtime;
  AstroDateTime get expected => _expected;
  TimeMode get timeMode => _timeMode;
  bool get isRealtime => _timeMode == TimeMode.realtime;
  ObserverPlace get place => _place;
  AppThemePreset get themePreset => _themePreset;
  bool get darkMode => _darkMode;
  AppLanguage get language => _language;
  bool get automaticTimezone => _automaticTimezone;
  String? get timezoneName => _timezoneName;
  bool get showFestivals => _showFestivals;
  bool get showSolarTerms => _showSolarTerms;
  bool get showCycles => _showCycles;
  LocationRequestState get locationState => _locationState;
  AppNotice? get locationMessage => _locationMessage;
  bool get canAutoLocate => _locationService.isSupported;
  AtmosphericConditions get atmosphere => _atmosphere;
  bool get environmentLoading => _environmentLoading;
  AppNotice? get environmentMessage => _environmentMessage;

  DaySnapshot get snapshot => _cachedSnapshot ??= _engine.day(
    selected,
    _place,
    atmosphere: _atmosphere,
  );

  ({AstroDateTime? sunrise, AstroDateTime? sunset}) get upcomingSolarEvents {
    final dateKey = '${_realtime.year}-${_realtime.month}-${_realtime.day}';
    final cached = _cachedUpcomingSolarEvents;
    if (cached != null &&
        _upcomingSolarEventsDateKey == dateKey &&
        (cached.sunrise == null || cached.sunrise!.isAfter(_realtime)) &&
        (cached.sunset == null || cached.sunset!.isAfter(_realtime))) {
      return cached;
    }

    AstroDateTime? sunrise;
    AstroDateTime? sunset;
    var date = AstroDateTime(
      _realtime.year,
      _realtime.month,
      _realtime.day,
      12,
    );
    for (var day = 0; day <= 370; day++) {
      if (date.year < minimumSupportedYear ||
          date.year > maximumSupportedYear) {
        break;
      }
      final events = _engine.sunEvents(date, _place, atmosphere: _atmosphere);
      final rise = events.rise;
      final set = events.set;
      if (sunrise == null && rise != null && rise.isAfter(_realtime)) {
        sunrise = rise;
      }
      if (sunset == null && set != null && set.isAfter(_realtime)) {
        sunset = set;
      }
      if (sunrise != null && sunset != null) break;
      date = date.add(const Duration(days: 1));
    }

    final result = (sunrise: sunrise, sunset: sunset);
    _cachedUpcomingSolarEvents = result;
    _upcomingSolarEventsDateKey = dateKey;
    return result;
  }

  CalendarDayDetails get calendarDetails =>
      _cachedCalendarDetails ??= _engine.calendarDetails(snapshot);

  List<SkySample> get skySamples => _cachedSkySamples ??= _engine.skySamples(
    selected,
    _place,
    intervalMinutes: 10,
    atmosphere: _atmosphere,
  );

  SubsolarPoint get subsolarPoint =>
      _cachedSubsolarPoint ??= _engine.subsolarPoint(selected, _place);

  EclipseEvent? get activeEclipse {
    if (!_activeEclipseReady) {
      _cachedActiveEclipse = _eclipseEngine.activeEclipse(
        selected,
        _place.timezone,
      );
      _activeEclipseReady = true;
    }
    return _cachedActiveEclipse;
  }

  EclipseEvent? get nextEclipse {
    if (!_nextEclipseReady) {
      _cachedNextEclipse = _eclipseEngine.nextEclipse(
        selected,
        _place.timezone,
      );
      _nextEclipseReady = true;
    }
    return _cachedNextEclipse;
  }

  EclipseEvent? get nextSolarEclipse {
    if (!_nextSolarEclipseReady) {
      _cachedNextSolarEclipse = _eclipseEngine.nextEclipse(
        selected,
        _place.timezone,
        kind: EclipseKind.solar,
      );
      _nextSolarEclipseReady = true;
    }
    return _cachedNextSolarEclipse;
  }

  EclipseMapState? get eclipseMapState {
    if (_eclipseMapStateReady) return _cachedEclipseMapState;
    final event = activeEclipse;
    _cachedEclipseMapState = event == null
        ? null
        : _eclipseEngine.mapState(selected, _place.timezone, event);
    _eclipseMapStateReady = true;
    return _cachedEclipseMapState;
  }

  List<CalendarDay> get monthDays {
    final key = '${selected.year}-${selected.month}';
    if (_cachedMonth == null || _monthCacheKey != key) {
      _cachedMonth = _engine.month(selected.year, selected.month);
      _monthCacheKey = key;
    }
    return _cachedMonth!;
  }

  void selectDate(AstroDateTime value) {
    if (_timeMode == TimeMode.expected &&
        _expected.year == value.year &&
        _expected.month == value.month &&
        _expected.day == value.day &&
        _expected.hour == value.hour &&
        _expected.minute == value.minute &&
        _expected.second == value.second) {
      return;
    }
    final previous = selected;
    _expected = value;
    _timeMode = TimeMode.expected;
    _applyAutomaticTimezone(value);
    _invalidateForTimeChange(previous, value);
  }

  void setTimeMode(TimeMode value) {
    if (_timeMode == value) return;
    final previous = selected;
    _timeMode = value;
    _applyAutomaticTimezone(selected);
    _invalidateForTimeChange(previous, selected);
  }

  void useRealtime() {
    _expected = _realtime;
    setTimeMode(TimeMode.realtime);
  }

  void useExpected() => setTimeMode(TimeMode.expected);

  void setExpectedToRealtime() {
    final previous = selected;
    _expected = _realtime;
    _timeMode = TimeMode.expected;
    _invalidateForTimeChange(previous, _expected);
  }

  void setMinuteOfDay(double value) {
    final minute = value.round().clamp(0, 1439);
    final active = selected;
    selectDate(
      AstroDateTime(
        active.year,
        active.month,
        active.day,
        minute ~/ 60,
        minute % 60,
      ),
    );
  }

  void setMoonPhase(double targetAngle) {
    final active = selected;
    final currentAngle = _engine.moonStateAt(active).angle;
    final cycle = math.pi * 2;
    var target = targetAngle % cycle;
    if (target < 0) target += cycle;
    var delta = target - currentAngle;
    if (delta > math.pi) delta -= cycle;
    if (delta < -math.pi) delta += cycle;
    if (delta.abs() < 1e-10) return;
    final minutes = delta / cycle * 29.530588853 * 1440;
    selectDate(active.add(Duration(minutes: minutes.round())));
  }

  void jumpToEclipse(EclipseEvent event) {
    selectDate(event.localMaximum(_place.timezone));
  }

  void jumpToNextEclipse({EclipseKind? kind}) {
    final event = _eclipseEngine.nextEclipse(
      selected,
      _place.timezone,
      kind: kind,
      includeActive: false,
    );
    if (event != null) jumpToEclipse(event);
  }

  void jumpToPreviousEclipse({EclipseKind? kind}) {
    final event = _eclipseEngine.previousEclipse(
      selected,
      _place.timezone,
      kind: kind,
    );
    if (event != null) jumpToEclipse(event);
  }

  void shiftDays(int days) {
    selectDate(selected.add(Duration(days: days)));
  }

  void goToToday() => useRealtime();

  void changeMonth(int delta) {
    var year = selected.year;
    var month = selected.month + delta;
    while (month < 1) {
      month += 12;
      year--;
    }
    while (month > 12) {
      month -= 12;
      year++;
    }
    year = year.clamp(minimumSupportedYear, maximumSupportedYear);
    final candidate = AstroDateTime(year, month, 1, 12);
    final next = month == 12
        ? AstroDateTime(year + 1, 1, 1, 12)
        : AstroDateTime(year, month + 1, 1, 12);
    final days = (next.toJ2000() - candidate.toJ2000()).round();
    selectDate(
      AstroDateTime(
        year,
        month,
        selected.day.clamp(1, days),
        selected.hour,
        selected.minute,
      ),
    );
  }

  void setPlace(ObserverPlace value) {
    final timezoneChanged = _place.timezone != value.timezone;
    _place = value;
    if (timezoneChanged) {
      _realtime = _systemNow();
    }
    _preferencesStorage.savePlace(value);
    _invalidateDay();
  }

  Future<void> _loadPersistedPreferences() async {
    final prefs = await _preferencesStorage.loadAll();
    var needsNotify = false;
    if (prefs.place != null) {
      _place = prefs.place!;
      _realtime = _systemNow();
      _invalidateDay();
      needsNotify = true;
    }
    if (prefs.darkMode != null) {
      _darkMode = prefs.darkMode!;
      darkModeNotifier.value = _darkMode;
      needsNotify = true;
    }
    if (prefs.themePreset != null) {
      _themePreset = prefs.themePreset!;
      themePresetNotifier.value = _themePreset;
      needsNotify = true;
    }
    if (prefs.atmosphere != null) {
      _atmosphere = prefs.atmosphere!;
      _invalidateDay();
      needsNotify = true;
    }
    if (prefs.language != null) {
      _language = prefs.language!;
      languageNotifier.value = _language;
      needsNotify = true;
    }
    if (prefs.automaticTimezone != null) {
      _automaticTimezone = prefs.automaticTimezone!;
      if (_automaticTimezone) {
        _applyAutomaticTimezone(selected, notify: false);
      }
      needsNotify = true;
    }
    if (prefs.showFestivals != null) {
      _showFestivals = prefs.showFestivals!;
      needsNotify = true;
    }
    if (prefs.showSolarTerms != null) {
      _showSolarTerms = prefs.showSolarTerms!;
      needsNotify = true;
    }
    if (prefs.showCycles != null) {
      _showCycles = prefs.showCycles!;
      needsNotify = true;
    }
    if (needsNotify && !_disposed) {
      notifyListeners();
    }
    if (_place.geonameId != null) {
      unawaited(_refreshLocalizedPlaceName());
    }
  }

  void setCoordinates({
    required String name,
    required double longitude,
    required double latitude,
    int? geonameId,
  }) {
    setPlace(
      ObserverPlace(
        name: name,
        longitude: longitude,
        latitude: latitude,
        timezone: _place.timezone,
        geonameId: geonameId,
      ),
    );
    _applyAutomaticTimezone(selected);
  }

  void setTimezone(double value) {
    if (_automaticTimezone) {
      _automaticTimezone = false;
      _timezoneName = null;
      _preferencesStorage.saveAutomaticTimezone(false);
    }
    setPlace(
      ObserverPlace(
        name: _place.name,
        longitude: _place.longitude,
        latitude: _place.latitude,
        timezone: value,
        geonameId: _place.geonameId,
      ),
    );
  }

  void setAutomaticTimezone(bool value) {
    if (_automaticTimezone == value) return;
    _automaticTimezone = value;
    _preferencesStorage.saveAutomaticTimezone(value);
    if (value) {
      _applyAutomaticTimezone(selected);
    } else {
      _timezoneName = null;
      notifyListeners();
    }
  }

  void _applyAutomaticTimezone(AstroDateTime date, {bool notify = true}) {
    if (!_automaticTimezone) return;
    final resolved = _timezoneService.resolve(
      latitude: _place.latitude,
      longitude: _place.longitude,
      year: date.year,
      month: date.month,
      day: date.day,
      hour: date.hour,
      minute: date.minute,
    );
    if (resolved == null) {
      if (notify) notifyListeners();
      return;
    }
    _timezoneName = resolved.name;
    if (_place.timezone != resolved.offset) {
      setPlace(
        ObserverPlace(
          name: _place.name,
          longitude: _place.longitude,
          latitude: _place.latitude,
          timezone: resolved.offset,
          geonameId: _place.geonameId,
        ),
      );
    } else if (notify) {
      notifyListeners();
    }
  }

  Future<String?> reverseGeocodeCoordinates(double lat, double lon) async {
    return _reverseGeocodingService.reverseGeocode(
      lat,
      lon,
      locale: _language.locale ?? PlatformDispatcher.instance.locale,
    );
  }

  Future<void> locate() async {
    await _preferencesReady;
    if (_disposed || _locationState == LocationRequestState.checking) return;
    _locationState = LocationRequestState.checking;
    _locationMessage = const AppNotice(AppNoticeKind.locating);
    notifyListeners();
    try {
      final result = await _locationService.determinePosition();
      if (_disposed) return;
      final locale = _language.locale ?? PlatformDispatcher.instance.locale;
      final reversed = await _reverseGeocodingService.reverseGeocodeDetails(
        result.latitude,
        result.longitude,
        locale: locale,
      );
      if (_disposed) return;
      final placeName =
          reversed?.displayName() ??
          ReverseGeocodingService.coordinateLabel(
            result.latitude,
            result.longitude,
          );

      setPlace(
        ObserverPlace(
          name: placeName,
          longitude: result.longitude,
          latitude: result.latitude,
          timezone: _place.timezone,
          geonameId: reversed?.place.effectiveGeonameId,
        ),
      );
      _applyAutomaticTimezone(selected);
      _locationState = LocationRequestState.located;
      _locationMessage = AppNotice(
        AppNoticeKind.locationResolved,
        placeName: placeName,
        accuracyMeters: result.accuracy.round(),
      );
      notifyListeners();
      unawaited(refreshEnvironment(position: result));
    } on LocationServiceException catch (error) {
      if (_disposed) return;
      _locationState = error.state;
      _locationMessage = AppNotice(_noticeKindForLocationState(error.state));
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      _locationState = LocationRequestState.failed;
      _locationMessage = const AppNotice(AppNoticeKind.locationFailed);
      notifyListeners();
    }
  }

  Future<bool> openSystemSettings() async {
    if (_locationState == LocationRequestState.deniedForever) {
      return _locationService.openAppSettings();
    }
    return _locationService.openSettings();
  }

  void setAtmosphereManually({
    required double pressureHpa,
    required double altitudeMeters,
  }) {
    _setAtmosphere(
      _atmosphere.copyWith(
        pressureHpa: pressureHpa.clamp(100, 1200),
        altitudeMeters: altitudeMeters.clamp(-500, 10000),
      ),
    );
    _environmentMessage = const AppNotice(AppNoticeKind.environmentManual);
    notifyListeners();
  }

  Future<void> refreshEnvironment({LocatedPosition? position}) async {
    if (_environmentLoading) return;
    _environmentLoading = true;
    _environmentMessage = const AppNotice(AppNoticeKind.environmentReading);
    notifyListeners();
    final pressure = await _environmentalService.readPressureHpa();
    if (_disposed) return;
    final altitude = position?.altitude;
    final hasAltitude = altitude != null && altitude.isFinite;
    final hasPressure = pressure != null;
    if (hasPressure || hasAltitude) {
      _setAtmosphere(
        _atmosphere.copyWith(
          pressureHpa: pressure ?? _atmosphere.pressureHpa,
          altitudeMeters: hasAltitude ? altitude : _atmosphere.altitudeMeters,
        ),
        notify: false,
      );
      _environmentMessage = AppNotice(
        AppNoticeKind.environmentUpdated,
        hasPressure: hasPressure,
        hasAltitude: hasAltitude,
      );
    } else {
      _environmentMessage = const AppNotice(
        AppNoticeKind.environmentUnavailable,
      );
    }
    _environmentLoading = false;
    notifyListeners();
  }

  AppNoticeKind _noticeKindForLocationState(LocationRequestState state) =>
      switch (state) {
        LocationRequestState.unsupported => AppNoticeKind.locationUnsupported,
        LocationRequestState.serviceDisabled =>
          AppNoticeKind.locationServiceDisabled,
        LocationRequestState.denied => AppNoticeKind.locationPermissionDenied,
        LocationRequestState.deniedForever =>
          AppNoticeKind.locationPermissionDeniedForever,
        LocationRequestState.timedOut => AppNoticeKind.locationTimedOut,
        _ => AppNoticeKind.locationFailed,
      };

  void _setAtmosphere(AtmosphericConditions value, {bool notify = true}) {
    if (_atmosphere == value) return;
    _atmosphere = value;
    _preferencesStorage.saveAtmosphere(value);
    _cachedSnapshot = null;
    _cachedSkySamples = null;
    _invalidateUpcomingSolarEvents();
    if (notify) notifyListeners();
  }

  Future<void> openLocationSettings() async {
    if (_locationState == LocationRequestState.deniedForever) {
      await _locationService.openAppSettings();
    } else {
      await _locationService.openSettings();
    }
  }

  void setDarkMode(bool value) {
    if (_darkMode == value) return;
    _darkMode = value;
    darkModeNotifier.value = value;
    _preferencesStorage.saveDarkMode(value);
    notifyListeners();
  }

  void setThemePreset(AppThemePreset value) {
    if (_themePreset == value) return;
    _themePreset = value;
    themePresetNotifier.value = value;
    _preferencesStorage.saveThemePreset(value);
    notifyListeners();
  }

  void setShowFestivals(bool value) {
    if (_showFestivals == value) return;
    _showFestivals = value;
    _preferencesStorage.saveShowFestivals(value);
    notifyListeners();
  }

  void setShowSolarTerms(bool value) {
    if (_showSolarTerms == value) return;
    _showSolarTerms = value;
    _preferencesStorage.saveShowSolarTerms(value);
    notifyListeners();
  }

  void setShowCycles(bool value) {
    if (_showCycles == value) return;
    _showCycles = value;
    _preferencesStorage.saveShowCycles(value);
    notifyListeners();
  }

  void setLanguage(AppLanguage value) {
    if (_language == value) return;
    _language = value;
    languageNotifier.value = value;
    _preferencesStorage.saveLanguage(value);
    notifyListeners();
    unawaited(_refreshLocalizedPlaceName());
  }

  Future<void> _refreshLocalizedPlaceName() async {
    final geonameId = _place.geonameId;
    if (geonameId == null) return;
    final name = await _reverseGeocodingService.resolvePlaceName(
      geonameId,
      locale: _language.locale ?? PlatformDispatcher.instance.locale,
    );
    if (_disposed || name == null || name == _place.name) return;
    setPlace(
      ObserverPlace(
        name: name,
        longitude: _place.longitude,
        latitude: _place.latitude,
        timezone: _place.timezone,
        geonameId: geonameId,
      ),
    );
  }

  void _invalidateDay() {
    _cachedSnapshot = null;
    _cachedCalendarDetails = null;
    _cachedMonth = null;
    _monthCacheKey = null;
    _cachedSkySamples = null;
    _cachedSubsolarPoint = null;
    _invalidateUpcomingSolarEvents();
    _invalidateEclipse();
    notifyListeners();
  }

  void _invalidateUpcomingSolarEvents() {
    _cachedUpcomingSolarEvents = null;
    _upcomingSolarEventsDateKey = null;
  }

  void _invalidateForTimeChange(AstroDateTime previous, AstroDateTime current) {
    _cachedSnapshot = null;
    _cachedCalendarDetails = null;
    _cachedSubsolarPoint = null;
    _cachedActiveEclipse = null;
    _cachedEclipseMapState = null;
    _activeEclipseReady = false;
    _eclipseMapStateReady = false;
    if (previous.year != current.year || previous.month != current.month) {
      _cachedNextEclipse = null;
      _cachedNextSolarEclipse = null;
      _nextEclipseReady = false;
      _nextSolarEclipseReady = false;
      _cachedMonth = null;
      _monthCacheKey = null;
    }
    final changedDay =
        previous.year != current.year ||
        previous.month != current.month ||
        previous.day != current.day;
    if (changedDay) {
      _cachedSkySamples = null;
    }
    notifyListeners();
  }

  void _invalidateEclipse() {
    _cachedActiveEclipse = null;
    _cachedNextEclipse = null;
    _cachedNextSolarEclipse = null;
    _cachedEclipseMapState = null;
    _activeEclipseReady = false;
    _nextEclipseReady = false;
    _nextSolarEclipseReady = false;
    _eclipseMapStateReady = false;
  }

  void _tickRealtime() {
    final previous = _realtime;
    _realtime = _systemNow();
    final minuteChanged =
        previous.year != _realtime.year ||
        previous.month != _realtime.month ||
        previous.day != _realtime.day ||
        previous.hour != _realtime.hour ||
        previous.minute != _realtime.minute;
    if (!minuteChanged) return;
    if (_automaticTimezone &&
        (previous.day != _realtime.day || previous.month != _realtime.month)) {
      _applyAutomaticTimezone(_realtime);
    }
    if (_timeMode == TimeMode.realtime) {
      _invalidateForTimeChange(previous, _realtime);
    } else {
      // Keep the minute-level realtime readout alive while the astronomical
      // view remains frozen at the user's expected time.
      notifyListeners();
    }
  }

  AstroDateTime _systemNow() =>
      observerNow(DateTime.now().toUtc(), _place.timezone);

  @visibleForTesting
  static AstroDateTime observerNow(DateTime utcNow, double timezone) {
    final now = utcNow.toUtc().add(Duration(minutes: (timezone * 60).round()));
    return AstroDateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _clockTimer?.cancel();
    darkModeNotifier.dispose();
    themePresetNotifier.dispose();
    languageNotifier.dispose();
    super.dispose();
  }
}
