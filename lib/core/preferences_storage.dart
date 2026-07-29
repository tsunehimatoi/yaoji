import 'package:shared_preferences/shared_preferences.dart';
import '../ui/app_theme.dart';
import 'atmospheric_conditions.dart';
import 'calendar_engine.dart';
import 'i18n/app_language.dart';

class AppPreferencesData {
  const AppPreferencesData({
    this.place,
    this.darkMode,
    this.themePreset,
    this.atmosphere,
    this.language,
    this.automaticTimezone,
    this.showFestivals,
    this.showSolarTerms,
    this.showCycles,
  });

  final ObserverPlace? place;
  final bool? darkMode;
  final AppThemePreset? themePreset;
  final AtmosphericConditions? atmosphere;
  final AppLanguage? language;
  final bool? automaticTimezone;
  final bool? showFestivals;
  final bool? showSolarTerms;
  final bool? showCycles;
}

class PreferencesStorage {
  const PreferencesStorage();

  static const _keyPlaceName = 'observer_place_name';
  static const _keyPlaceLongitude = 'observer_place_longitude';
  static const _keyPlaceLatitude = 'observer_place_latitude';
  static const _keyPlaceTimezone = 'observer_place_timezone';
  static const _keyPlaceGeonameId = 'observer_place_geoname_id';
  static const _keyDarkMode = 'pref_dark_mode';
  static const _keyThemePreset = 'pref_theme_preset';
  static const _keyPressureHpa = 'pref_pressure_hpa';
  static const _keyAltitudeMeters = 'pref_altitude_meters';
  static const _keyLanguage = 'pref_language';
  static const _keyAutomaticTimezone = 'pref_automatic_timezone';
  static const _keyShowFestivals = 'pref_show_festivals';
  static const _keyShowSolarTerms = 'pref_show_solar_terms';
  static const _keyShowCycles = 'pref_show_cycles';

  Future<void> savePlace(ObserverPlace place) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyPlaceName, place.name);
      await prefs.setDouble(_keyPlaceLongitude, place.longitude);
      await prefs.setDouble(_keyPlaceLatitude, place.latitude);
      await prefs.setDouble(_keyPlaceTimezone, place.timezone);
      if (place.geonameId == null) {
        await prefs.remove(_keyPlaceGeonameId);
      } else {
        await prefs.setInt(_keyPlaceGeonameId, place.geonameId!);
      }
    } catch (_) {
      // Ignore storage write errors gracefully
    }
  }

  Future<ObserverPlace?> loadPlace() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_keyPlaceName);
      final longitude = prefs.getDouble(_keyPlaceLongitude);
      final latitude = prefs.getDouble(_keyPlaceLatitude);
      final timezone = prefs.getDouble(_keyPlaceTimezone);

      if (name != null &&
          longitude != null &&
          latitude != null &&
          timezone != null) {
        return ObserverPlace(
          name: name,
          longitude: longitude,
          latitude: latitude,
          timezone: timezone,
          geonameId: prefs.getInt(_keyPlaceGeonameId),
        );
      }
    } catch (_) {
      // Ignore load errors
    }
    return null;
  }

  Future<void> saveDarkMode(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyDarkMode, value);
    } catch (_) {}
  }

  Future<bool?> loadDarkMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyDarkMode);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveThemePreset(AppThemePreset preset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyThemePreset, preset.name);
    } catch (_) {}
  }

  Future<AppThemePreset?> loadThemePreset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_keyThemePreset);
      if (name != null) {
        for (final preset in AppThemePreset.values) {
          if (preset.name == name) return preset;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveAtmosphere(AtmosphericConditions value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setDouble(_keyPressureHpa, value.pressureHpa),
        prefs.setDouble(_keyAltitudeMeters, value.altitudeMeters),
      ]);
    } catch (_) {}
  }

  Future<AtmosphericConditions?> loadAtmosphere() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pressure = prefs.getDouble(_keyPressureHpa);
      final altitude = prefs.getDouble(_keyAltitudeMeters);
      if (pressure == null && altitude == null) {
        return null;
      }
      const defaults = AtmosphericConditions();
      return AtmosphericConditions(
        pressureHpa: pressure ?? defaults.pressureHpa,
        altitudeMeters: altitude ?? defaults.altitudeMeters,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLanguage(AppLanguage language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLanguage, language.code);
    } catch (_) {}
  }

  Future<AppLanguage?> loadLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_keyLanguage);
      if (code != null) {
        return AppLanguage.fromCode(code);
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveAutomaticTimezone(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyAutomaticTimezone, value);
    } catch (_) {}
  }

  Future<bool?> loadAutomaticTimezone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyAutomaticTimezone);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveShowFestivals(bool value) =>
      _saveBool(_keyShowFestivals, value);

  Future<bool?> loadShowFestivals() => _loadBool(_keyShowFestivals);

  Future<void> saveShowSolarTerms(bool value) =>
      _saveBool(_keyShowSolarTerms, value);

  Future<bool?> loadShowSolarTerms() => _loadBool(_keyShowSolarTerms);

  Future<void> saveShowCycles(bool value) => _saveBool(_keyShowCycles, value);

  Future<bool?> loadShowCycles() => _loadBool(_keyShowCycles);

  Future<void> _saveBool(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {}
  }

  Future<bool?> _loadBool(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(key);
    } catch (_) {
      return null;
    }
  }

  Future<AppPreferencesData> loadAll() async {
    final place = await loadPlace();
    final darkMode = await loadDarkMode();
    final themePreset = await loadThemePreset();
    final atmosphere = await loadAtmosphere();
    final language = await loadLanguage();
    final automaticTimezone = await loadAutomaticTimezone();
    final showFestivals = await loadShowFestivals();
    final showSolarTerms = await loadShowSolarTerms();
    final showCycles = await loadShowCycles();

    return AppPreferencesData(
      place: place,
      darkMode: darkMode,
      themePreset: themePreset,
      atmosphere: atmosphere,
      language: language,
      automaticTimezone: automaticTimezone,
      showFestivals: showFestivals,
      showSolarTerms: showSolarTerms,
      showCycles: showCycles,
    );
  }
}
