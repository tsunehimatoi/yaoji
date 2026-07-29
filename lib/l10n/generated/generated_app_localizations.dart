import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'generated_app_localizations_de.dart';
import 'generated_app_localizations_en.dart';
import 'generated_app_localizations_es.dart';
import 'generated_app_localizations_fr.dart';
import 'generated_app_localizations_ja.dart';
import 'generated_app_localizations_ko.dart';
import 'generated_app_localizations_ru.dart';
import 'generated_app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of GeneratedAppLocalizations
/// returned by `GeneratedAppLocalizations.of(context)`.
///
/// Applications need to include `GeneratedAppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/generated_app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: GeneratedAppLocalizations.localizationsDelegates,
///   supportedLocales: GeneratedAppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the GeneratedAppLocalizations.supportedLocales
/// property.
abstract class GeneratedAppLocalizations {
  GeneratedAppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static GeneratedAppLocalizations of(BuildContext context) {
    return Localizations.of<GeneratedAppLocalizations>(
      context,
      GeneratedAppLocalizations,
    )!;
  }

  static const LocalizationsDelegate<GeneratedAppLocalizations> delegate =
      _GeneratedAppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ja'),
    Locale('ko'),
    Locale('ru'),
    Locale('zh'),
    Locale('zh', 'TW'),
  ];

  /// No description provided for @app_title.
  ///
  /// In en, this message translates to:
  /// **'YaoJi Astronomical Calendar'**
  String get app_title;

  /// No description provided for @nav_today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get nav_today;

  /// No description provided for @nav_orbit.
  ///
  /// In en, this message translates to:
  /// **'Sky & Orbit'**
  String get nav_orbit;

  /// No description provided for @nav_calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get nav_calendar;

  /// No description provided for @nav_earth.
  ///
  /// In en, this message translates to:
  /// **'Earth'**
  String get nav_earth;

  /// No description provided for @nav_settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get nav_settings;

  /// No description provided for @settings_title.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings_title;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @select_language.
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get select_language;

  /// No description provided for @language_system.
  ///
  /// In en, this message translates to:
  /// **'Follow System'**
  String get language_system;

  /// No description provided for @theme_mode.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get theme_mode;

  /// No description provided for @calendar_display.
  ///
  /// In en, this message translates to:
  /// **'Calendar Display'**
  String get calendar_display;

  /// No description provided for @solar_terms.
  ///
  /// In en, this message translates to:
  /// **'Solar Terms'**
  String get solar_terms;

  /// No description provided for @theme_dark.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get theme_dark;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Professional astronomy, calendar, and observation tools'**
  String get description;

  /// No description provided for @prev_day.
  ///
  /// In en, this message translates to:
  /// **'Previous Day'**
  String get prev_day;

  /// No description provided for @next_day.
  ///
  /// In en, this message translates to:
  /// **'Next Day'**
  String get next_day;

  /// No description provided for @mode_realtime.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get mode_realtime;

  /// No description provided for @mode_expected.
  ///
  /// In en, this message translates to:
  /// **'Simulate'**
  String get mode_expected;

  /// No description provided for @locating.
  ///
  /// In en, this message translates to:
  /// **'Locating…'**
  String get locating;

  /// No description provided for @use_gps.
  ///
  /// In en, this message translates to:
  /// **'Use GPS Location'**
  String get use_gps;

  /// No description provided for @ar_observation.
  ///
  /// In en, this message translates to:
  /// **'AR Observation'**
  String get ar_observation;

  /// No description provided for @drag_clock_hint.
  ///
  /// In en, this message translates to:
  /// **'Drag along the clock outer ring to change time'**
  String get drag_clock_hint;

  /// No description provided for @bc_prefix.
  ///
  /// In en, this message translates to:
  /// **'BC '**
  String get bc_prefix;

  /// No description provided for @bc_suffix.
  ///
  /// In en, this message translates to:
  /// **''**
  String get bc_suffix;

  /// No description provided for @year_suffix.
  ///
  /// In en, this message translates to:
  /// **''**
  String get year_suffix;

  /// No description provided for @month_suffix.
  ///
  /// In en, this message translates to:
  /// **''**
  String get month_suffix;

  /// No description provided for @day_suffix.
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get day_suffix;

  /// No description provided for @hour_unit.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get hour_unit;

  /// No description provided for @minute_unit.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get minute_unit;

  /// No description provided for @jump_to_date.
  ///
  /// In en, this message translates to:
  /// **'Jump to Date'**
  String get jump_to_date;

  /// No description provided for @select_date_time.
  ///
  /// In en, this message translates to:
  /// **'Select date and time'**
  String get select_date_time;

  /// No description provided for @global_time_axis.
  ///
  /// In en, this message translates to:
  /// **'Global time axis'**
  String get global_time_axis;

  /// No description provided for @hour_label.
  ///
  /// In en, this message translates to:
  /// **'Hour'**
  String get hour_label;

  /// No description provided for @minute_label.
  ///
  /// In en, this message translates to:
  /// **'Minute'**
  String get minute_label;

  /// No description provided for @invalid_date_time.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date and time within the supported range'**
  String get invalid_date_time;

  /// No description provided for @astro_year_hint.
  ///
  /// In en, this message translates to:
  /// **'Astronomical year numbering: 1 BC is Year 0, 2 BC is Year -1.'**
  String get astro_year_hint;

  /// No description provided for @year_label.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year_label;

  /// No description provided for @month_label.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month_label;

  /// No description provided for @day_label.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get day_label;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save_button.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save_button;

  /// No description provided for @not_supported.
  ///
  /// In en, this message translates to:
  /// **'Location Not Supported'**
  String get not_supported;

  /// No description provided for @system_settings.
  ///
  /// In en, this message translates to:
  /// **'System Settings'**
  String get system_settings;

  /// No description provided for @locate_gps.
  ///
  /// In en, this message translates to:
  /// **'Use GPS Location'**
  String get locate_gps;

  /// No description provided for @select_city.
  ///
  /// In en, this message translates to:
  /// **'Select Location'**
  String get select_city;

  /// No description provided for @custom_coordinates.
  ///
  /// In en, this message translates to:
  /// **'Custom Coordinates'**
  String get custom_coordinates;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @today_button.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today_button;

  /// No description provided for @festival.
  ///
  /// In en, this message translates to:
  /// **'Holiday'**
  String get festival;

  /// No description provided for @polar_day.
  ///
  /// In en, this message translates to:
  /// **'Midnight Sun · 24h Daylight'**
  String get polar_day;

  /// No description provided for @polar_night.
  ///
  /// In en, this message translates to:
  /// **'Polar Night · 0h Daylight'**
  String get polar_night;

  /// No description provided for @sunshine_duration.
  ///
  /// In en, this message translates to:
  /// **'Sunlight'**
  String get sunshine_duration;

  /// No description provided for @sun_label.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun_label;

  /// No description provided for @moon_label.
  ///
  /// In en, this message translates to:
  /// **'Moon'**
  String get moon_label;

  /// No description provided for @sun_short_label.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun_short_label;

  /// No description provided for @moon_short_label.
  ///
  /// In en, this message translates to:
  /// **'Moon'**
  String get moon_short_label;

  /// No description provided for @earth_label.
  ///
  /// In en, this message translates to:
  /// **'Earth'**
  String get earth_label;

  /// No description provided for @sunlight_label.
  ///
  /// In en, this message translates to:
  /// **'Sunlight'**
  String get sunlight_label;

  /// No description provided for @horizon_label.
  ///
  /// In en, this message translates to:
  /// **'Horizon 0°'**
  String get horizon_label;

  /// No description provided for @new_moon.
  ///
  /// In en, this message translates to:
  /// **'New Moon'**
  String get new_moon;

  /// No description provided for @first_quarter.
  ///
  /// In en, this message translates to:
  /// **'First Quarter'**
  String get first_quarter;

  /// No description provided for @full_moon.
  ///
  /// In en, this message translates to:
  /// **'Full Moon'**
  String get full_moon;

  /// No description provided for @third_quarter.
  ///
  /// In en, this message translates to:
  /// **'Third Quarter'**
  String get third_quarter;

  /// No description provided for @waxing_crescent.
  ///
  /// In en, this message translates to:
  /// **'Waxing Crescent'**
  String get waxing_crescent;

  /// No description provided for @waxing_gibbous.
  ///
  /// In en, this message translates to:
  /// **'Waxing Gibbous'**
  String get waxing_gibbous;

  /// No description provided for @waning_gibbous.
  ///
  /// In en, this message translates to:
  /// **'Waning Gibbous'**
  String get waning_gibbous;

  /// No description provided for @waning_crescent.
  ///
  /// In en, this message translates to:
  /// **'Waning Crescent'**
  String get waning_crescent;

  /// No description provided for @north.
  ///
  /// In en, this message translates to:
  /// **'N'**
  String get north;

  /// No description provided for @south.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get south;

  /// No description provided for @east.
  ///
  /// In en, this message translates to:
  /// **'E'**
  String get east;

  /// No description provided for @west.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get west;

  /// No description provided for @northeast.
  ///
  /// In en, this message translates to:
  /// **'NE'**
  String get northeast;

  /// No description provided for @southeast.
  ///
  /// In en, this message translates to:
  /// **'SE'**
  String get southeast;

  /// No description provided for @southwest.
  ///
  /// In en, this message translates to:
  /// **'SW'**
  String get southwest;

  /// No description provided for @northwest.
  ///
  /// In en, this message translates to:
  /// **'NW'**
  String get northwest;

  /// No description provided for @dawn_astronomical.
  ///
  /// In en, this message translates to:
  /// **'Astro Dawn'**
  String get dawn_astronomical;

  /// No description provided for @dawn_nautical.
  ///
  /// In en, this message translates to:
  /// **'Naut Dawn'**
  String get dawn_nautical;

  /// No description provided for @dawn_civil.
  ///
  /// In en, this message translates to:
  /// **'Civil Dawn'**
  String get dawn_civil;

  /// No description provided for @dusk_civil.
  ///
  /// In en, this message translates to:
  /// **'Civil Dusk'**
  String get dusk_civil;

  /// No description provided for @dusk_nautical.
  ///
  /// In en, this message translates to:
  /// **'Naut Dusk'**
  String get dusk_nautical;

  /// No description provided for @dusk_astronomical.
  ///
  /// In en, this message translates to:
  /// **'Astro Dusk'**
  String get dusk_astronomical;

  /// No description provided for @solar_noon.
  ///
  /// In en, this message translates to:
  /// **'Solar Noon'**
  String get solar_noon;

  /// No description provided for @lunar_noon.
  ///
  /// In en, this message translates to:
  /// **'Lunar Noon'**
  String get lunar_noon;

  /// No description provided for @load_failed.
  ///
  /// In en, this message translates to:
  /// **'Load Failed'**
  String get load_failed;

  /// No description provided for @moon_shadow_magnitude.
  ///
  /// In en, this message translates to:
  /// **'Moon Shadow · Instant Magnitude'**
  String get moon_shadow_magnitude;

  /// No description provided for @lunar_eclipse_visible_hemisphere.
  ///
  /// In en, this message translates to:
  /// **'Lunar Eclipse Hemisphere · Instant Magnitude'**
  String get lunar_eclipse_visible_hemisphere;

  /// No description provided for @lunar_calendar.
  ///
  /// In en, this message translates to:
  /// **'Lunar Calendar'**
  String get lunar_calendar;

  /// No description provided for @sunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get sunrise;

  /// No description provided for @sunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get sunset;

  /// No description provided for @moonrise.
  ///
  /// In en, this message translates to:
  /// **'Moonrise'**
  String get moonrise;

  /// No description provided for @moonset.
  ///
  /// In en, this message translates to:
  /// **'Moonset'**
  String get moonset;

  /// No description provided for @solar_altitude.
  ///
  /// In en, this message translates to:
  /// **'Solar Altitude'**
  String get solar_altitude;

  /// No description provided for @solar_azimuth.
  ///
  /// In en, this message translates to:
  /// **'Solar Azimuth'**
  String get solar_azimuth;

  /// No description provided for @lunar_altitude.
  ///
  /// In en, this message translates to:
  /// **'Lunar Altitude'**
  String get lunar_altitude;

  /// No description provided for @distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get distance;

  /// No description provided for @precision_constrained.
  ///
  /// In en, this message translates to:
  /// **'Observational Constrained Zone'**
  String get precision_constrained;

  /// No description provided for @precision_modelled.
  ///
  /// In en, this message translates to:
  /// **'High Confidence Model Zone'**
  String get precision_modelled;

  /// No description provided for @precision_speculative.
  ///
  /// In en, this message translates to:
  /// **'Speculative Extrapolation Zone'**
  String get precision_speculative;

  /// No description provided for @precision_extrapolated.
  ///
  /// In en, this message translates to:
  /// **'Extended Validation Zone'**
  String get precision_extrapolated;

  /// No description provided for @st_lichun.
  ///
  /// In en, this message translates to:
  /// **'Lichun (Beginning of Spring)'**
  String get st_lichun;

  /// No description provided for @st_yushui.
  ///
  /// In en, this message translates to:
  /// **'Yushui (Rain Water)'**
  String get st_yushui;

  /// No description provided for @st_jingzhe.
  ///
  /// In en, this message translates to:
  /// **'Jingzhe (Insects Awaken)'**
  String get st_jingzhe;

  /// No description provided for @st_chunfen.
  ///
  /// In en, this message translates to:
  /// **'Chunfen (Vernal Equinox)'**
  String get st_chunfen;

  /// No description provided for @st_qingming.
  ///
  /// In en, this message translates to:
  /// **'Qingming (Clear and Bright)'**
  String get st_qingming;

  /// No description provided for @st_guyu.
  ///
  /// In en, this message translates to:
  /// **'Guyu (Grain Rain)'**
  String get st_guyu;

  /// No description provided for @st_lixiang.
  ///
  /// In en, this message translates to:
  /// **'Lixia (Summer Commences)'**
  String get st_lixiang;

  /// No description provided for @st_xiaoman.
  ///
  /// In en, this message translates to:
  /// **'Xiaoman (Grain Buds)'**
  String get st_xiaoman;

  /// No description provided for @st_mangzhong.
  ///
  /// In en, this message translates to:
  /// **'Mangzhong (Grain in Ear)'**
  String get st_mangzhong;

  /// No description provided for @st_xiazhi.
  ///
  /// In en, this message translates to:
  /// **'Xiazhi (Summer Solstice)'**
  String get st_xiazhi;

  /// No description provided for @st_xiaoshu.
  ///
  /// In en, this message translates to:
  /// **'Xiaoshu (Minor Heat)'**
  String get st_xiaoshu;

  /// No description provided for @st_dashu.
  ///
  /// In en, this message translates to:
  /// **'Dashu (Major Heat)'**
  String get st_dashu;

  /// No description provided for @st_liqiu.
  ///
  /// In en, this message translates to:
  /// **'Liqiu (Autumn Commences)'**
  String get st_liqiu;

  /// No description provided for @st_chushu.
  ///
  /// In en, this message translates to:
  /// **'Chushu (End of Heat)'**
  String get st_chushu;

  /// No description provided for @st_bailu.
  ///
  /// In en, this message translates to:
  /// **'Bailu (White Dew)'**
  String get st_bailu;

  /// No description provided for @st_qiufen.
  ///
  /// In en, this message translates to:
  /// **'Qiufen (Autumnal Equinox)'**
  String get st_qiufen;

  /// No description provided for @st_hanlu.
  ///
  /// In en, this message translates to:
  /// **'Hanlu (Cold Dew)'**
  String get st_hanlu;

  /// No description provided for @st_shuangjiang.
  ///
  /// In en, this message translates to:
  /// **'Shuangjiang (Frost\'s Descent)'**
  String get st_shuangjiang;

  /// No description provided for @st_lidong.
  ///
  /// In en, this message translates to:
  /// **'Lidong (Winter Commences)'**
  String get st_lidong;

  /// No description provided for @st_xiaoxue.
  ///
  /// In en, this message translates to:
  /// **'Xiaoxue (Minor Snow)'**
  String get st_xiaoxue;

  /// No description provided for @st_daxue.
  ///
  /// In en, this message translates to:
  /// **'Daxue (Major Snow)'**
  String get st_daxue;

  /// No description provided for @st_dongzhi.
  ///
  /// In en, this message translates to:
  /// **'Dongzhi (Winter Solstice)'**
  String get st_dongzhi;

  /// No description provided for @st_xiaohan.
  ///
  /// In en, this message translates to:
  /// **'Xiaohan (Minor Cold)'**
  String get st_xiaohan;

  /// No description provided for @st_dahan.
  ///
  /// In en, this message translates to:
  /// **'Dahan (Major Cold)'**
  String get st_dahan;

  /// No description provided for @eclipse_total_solar.
  ///
  /// In en, this message translates to:
  /// **'Total Solar Eclipse'**
  String get eclipse_total_solar;

  /// No description provided for @eclipse_annular_solar.
  ///
  /// In en, this message translates to:
  /// **'Annular Solar Eclipse'**
  String get eclipse_annular_solar;

  /// No description provided for @eclipse_partial_solar.
  ///
  /// In en, this message translates to:
  /// **'Partial Solar Eclipse'**
  String get eclipse_partial_solar;

  /// No description provided for @eclipse_hybrid_solar.
  ///
  /// In en, this message translates to:
  /// **'Hybrid Solar Eclipse'**
  String get eclipse_hybrid_solar;

  /// No description provided for @eclipse_total_lunar.
  ///
  /// In en, this message translates to:
  /// **'Total Lunar Eclipse'**
  String get eclipse_total_lunar;

  /// No description provided for @eclipse_partial_lunar.
  ///
  /// In en, this message translates to:
  /// **'Partial Lunar Eclipse'**
  String get eclipse_partial_lunar;

  /// No description provided for @eclipse_penumbral_lunar.
  ///
  /// In en, this message translates to:
  /// **'Penumbral Lunar Eclipse'**
  String get eclipse_penumbral_lunar;

  /// No description provided for @eclipse_magnitude.
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get eclipse_magnitude;

  /// No description provided for @eclipse_contact_partial_start.
  ///
  /// In en, this message translates to:
  /// **'Partial Eclipse Begins'**
  String get eclipse_contact_partial_start;

  /// No description provided for @eclipse_contact_central_start.
  ///
  /// In en, this message translates to:
  /// **'Central Eclipse Begins'**
  String get eclipse_contact_central_start;

  /// No description provided for @eclipse_contact_maximum.
  ///
  /// In en, this message translates to:
  /// **'Greatest Eclipse'**
  String get eclipse_contact_maximum;

  /// No description provided for @eclipse_contact_apparent_noon.
  ///
  /// In en, this message translates to:
  /// **'Apparent Noon'**
  String get eclipse_contact_apparent_noon;

  /// No description provided for @eclipse_contact_central_end.
  ///
  /// In en, this message translates to:
  /// **'Central Eclipse Ends'**
  String get eclipse_contact_central_end;

  /// No description provided for @eclipse_contact_partial_end.
  ///
  /// In en, this message translates to:
  /// **'Partial Eclipse Ends'**
  String get eclipse_contact_partial_end;

  /// No description provided for @eclipse_contact_penumbral_start.
  ///
  /// In en, this message translates to:
  /// **'Penumbral Eclipse Begins'**
  String get eclipse_contact_penumbral_start;

  /// No description provided for @eclipse_contact_partiality_start.
  ///
  /// In en, this message translates to:
  /// **'Partial Eclipse Begins'**
  String get eclipse_contact_partiality_start;

  /// No description provided for @eclipse_contact_totality_start.
  ///
  /// In en, this message translates to:
  /// **'Totality Begins'**
  String get eclipse_contact_totality_start;

  /// No description provided for @eclipse_contact_totality_end.
  ///
  /// In en, this message translates to:
  /// **'Totality Ends'**
  String get eclipse_contact_totality_end;

  /// No description provided for @eclipse_contact_partiality_end.
  ///
  /// In en, this message translates to:
  /// **'Partial Eclipse Ends'**
  String get eclipse_contact_partiality_end;

  /// No description provided for @eclipse_contact_penumbral_end.
  ///
  /// In en, this message translates to:
  /// **'Penumbral Eclipse Ends'**
  String get eclipse_contact_penumbral_end;

  /// No description provided for @geographic_place_hint.
  ///
  /// In en, this message translates to:
  /// **'Browse or search countries, administrative areas and localities'**
  String get geographic_place_hint;

  /// No description provided for @timezone_title.
  ///
  /// In en, this message translates to:
  /// **'Timezone'**
  String get timezone_title;

  /// No description provided for @timezone_auto_title.
  ///
  /// In en, this message translates to:
  /// **'Automatic timezone'**
  String get timezone_auto_title;

  /// No description provided for @timezone_auto_hint.
  ///
  /// In en, this message translates to:
  /// **'Use IANA boundaries and daylight-saving rules for the observer location'**
  String get timezone_auto_hint;

  /// No description provided for @timezone_resolving.
  ///
  /// In en, this message translates to:
  /// **'Resolving timezone…'**
  String get timezone_resolving;

  /// No description provided for @timezone_manual_hint.
  ///
  /// In en, this message translates to:
  /// **'Manual UTC offset'**
  String get timezone_manual_hint;

  /// No description provided for @timezone_independent_hint.
  ///
  /// In en, this message translates to:
  /// **'Timezone is independent of location; GPS, map picker, or city selection will not change timezone automatically'**
  String get timezone_independent_hint;

  /// No description provided for @timezone_offset_hint.
  ///
  /// In en, this message translates to:
  /// **'Enter UTC offset for civil time (e.g. +8 for China, +5.5 for India, -3.5 for Newfoundland).'**
  String get timezone_offset_hint;

  /// No description provided for @precision_sources.
  ///
  /// In en, this message translates to:
  /// **'Algorithm & Implementation'**
  String get precision_sources;

  /// No description provided for @precision_algorithm_title.
  ///
  /// In en, this message translates to:
  /// **'Shouxing Calendar'**
  String get precision_algorithm_title;

  /// No description provided for @precision_algorithm_short.
  ///
  /// In en, this message translates to:
  /// **'Original author · Xu Jianwei'**
  String get precision_algorithm_short;

  /// No description provided for @precision_algorithm_detail.
  ///
  /// In en, this message translates to:
  /// **'Dart port · RedSC1 / sxwnl_spa_dart'**
  String get precision_algorithm_detail;

  /// No description provided for @manual_place_title.
  ///
  /// In en, this message translates to:
  /// **'Manual Observer Location'**
  String get manual_place_title;

  /// No description provided for @place_name_label.
  ///
  /// In en, this message translates to:
  /// **'Place Name'**
  String get place_name_label;

  /// No description provided for @longitude_label.
  ///
  /// In en, this message translates to:
  /// **'Longitude (+East, -West)'**
  String get longitude_label;

  /// No description provided for @latitude_label.
  ///
  /// In en, this message translates to:
  /// **'Latitude (+North, -South)'**
  String get latitude_label;

  /// No description provided for @error_invalid_coords.
  ///
  /// In en, this message translates to:
  /// **'Please enter valid coordinates first'**
  String get error_invalid_coords;

  /// No description provided for @error_city_not_found.
  ///
  /// In en, this message translates to:
  /// **'No city found matching these coordinates'**
  String get error_city_not_found;

  /// No description provided for @reverse_geocode_button.
  ///
  /// In en, this message translates to:
  /// **'Reverse Geocode City Name'**
  String get reverse_geocode_button;

  /// No description provided for @error_check_name_coords.
  ///
  /// In en, this message translates to:
  /// **'Please verify name and coordinate boundaries'**
  String get error_check_name_coords;

  /// No description provided for @error_atmosphere_range.
  ///
  /// In en, this message translates to:
  /// **'Range: Pressure 100–1200 hPa, Altitude -500–10000 m'**
  String get error_atmosphere_range;

  /// No description provided for @timezone_dialog_title.
  ///
  /// In en, this message translates to:
  /// **'Set UTC Timezone Offset'**
  String get timezone_dialog_title;

  /// No description provided for @timezone_input_label.
  ///
  /// In en, this message translates to:
  /// **'UTC Offset (-12 to +14)'**
  String get timezone_input_label;

  /// No description provided for @error_timezone_range.
  ///
  /// In en, this message translates to:
  /// **'Please enter a timezone offset between -12 and +14'**
  String get error_timezone_range;

  /// No description provided for @select_geo_title.
  ///
  /// In en, this message translates to:
  /// **'Select Country, Administrative Area or Locality'**
  String get select_geo_title;

  /// No description provided for @geo_data_failed.
  ///
  /// In en, this message translates to:
  /// **'Geographic data failed to load, please use manual coordinates'**
  String get geo_data_failed;

  /// No description provided for @set_as_observer.
  ///
  /// In en, this message translates to:
  /// **'Set as Observer Location'**
  String get set_as_observer;

  /// No description provided for @search_country.
  ///
  /// In en, this message translates to:
  /// **'Search country...'**
  String get search_country;

  /// No description provided for @search_state.
  ///
  /// In en, this message translates to:
  /// **'Search state / province...'**
  String get search_state;

  /// No description provided for @search_city.
  ///
  /// In en, this message translates to:
  /// **'Search city...'**
  String get search_city;

  /// No description provided for @search_place.
  ///
  /// In en, this message translates to:
  /// **'Search country, region or locality...'**
  String get search_place;

  /// No description provided for @step_select_country.
  ///
  /// In en, this message translates to:
  /// **'1. Select Country'**
  String get step_select_country;

  /// No description provided for @step_select_state.
  ///
  /// In en, this message translates to:
  /// **'2. Select State/Province'**
  String get step_select_state;

  /// No description provided for @step_select_city.
  ///
  /// In en, this message translates to:
  /// **'3. Select City'**
  String get step_select_city;

  /// No description provided for @no_matching_country.
  ///
  /// In en, this message translates to:
  /// **'No matching country found'**
  String get no_matching_country;

  /// No description provided for @no_matching_state.
  ///
  /// In en, this message translates to:
  /// **'No matching state/province found'**
  String get no_matching_state;

  /// No description provided for @no_matching_city.
  ///
  /// In en, this message translates to:
  /// **'No matching city found'**
  String get no_matching_city;

  /// No description provided for @city_missing_coords.
  ///
  /// In en, this message translates to:
  /// **'Selected city lacks valid coordinates'**
  String get city_missing_coords;

  /// No description provided for @theme_preset_title.
  ///
  /// In en, this message translates to:
  /// **'Theme Style Preset'**
  String get theme_preset_title;

  /// No description provided for @theme_blue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get theme_blue;

  /// No description provided for @theme_yellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get theme_yellow;

  /// No description provided for @theme_purple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get theme_purple;

  /// No description provided for @theme_green.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get theme_green;

  /// No description provided for @theme_red.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get theme_red;

  /// No description provided for @theme_monokai.
  ///
  /// In en, this message translates to:
  /// **'Monokai'**
  String get theme_monokai;

  /// No description provided for @theme_nord.
  ///
  /// In en, this message translates to:
  /// **'Nord'**
  String get theme_nord;

  /// No description provided for @theme_solarized.
  ///
  /// In en, this message translates to:
  /// **'Solarized'**
  String get theme_solarized;

  /// No description provided for @theme_tokyo_night.
  ///
  /// In en, this message translates to:
  /// **'Tokyo Night'**
  String get theme_tokyo_night;

  /// No description provided for @theme_high_contrast.
  ///
  /// In en, this message translates to:
  /// **'High Contrast'**
  String get theme_high_contrast;

  /// No description provided for @precision_observed_detail.
  ///
  /// In en, this message translates to:
  /// **'ΔT uses historical observations and recent predictions; solar terms and lunar phases use the same ephemeris model.'**
  String get precision_observed_detail;

  /// No description provided for @precision_modelled_detail.
  ///
  /// In en, this message translates to:
  /// **'The ephemeris series is stable, but ancient and future Earth-rotation ΔT values must be reconstructed or predicted.'**
  String get precision_modelled_detail;

  /// No description provided for @precision_extrapolated_detail.
  ///
  /// In en, this message translates to:
  /// **'Cross-checked against the Shouxing calendar baseline; civil times remain affected by extrapolated ΔT uncertainty.'**
  String get precision_extrapolated_detail;

  /// No description provided for @precision_speculative_detail.
  ///
  /// In en, this message translates to:
  /// **'Beyond reliable Earth-rotation data and primary validation ranges; suitable only for observing long-term cycles.'**
  String get precision_speculative_detail;

  /// No description provided for @calendar_view_title.
  ///
  /// In en, this message translates to:
  /// **'Monthly Calendar'**
  String get calendar_view_title;

  /// No description provided for @cycle_label.
  ///
  /// In en, this message translates to:
  /// **'Cycle'**
  String get cycle_label;

  /// No description provided for @no_term_today.
  ///
  /// In en, this message translates to:
  /// **'No Solar Term Today'**
  String get no_term_today;

  /// No description provided for @no_term_next.
  ///
  /// In en, this message translates to:
  /// **'No Term Today · Next'**
  String get no_term_next;

  /// No description provided for @gregorian_calendar.
  ///
  /// In en, this message translates to:
  /// **'Gregorian Calendar'**
  String get gregorian_calendar;

  /// No description provided for @astrology.
  ///
  /// In en, this message translates to:
  /// **'Western Astrology'**
  String get astrology;

  /// No description provided for @sexagenary_calendar.
  ///
  /// In en, this message translates to:
  /// **'Ganzhi Sexagenary'**
  String get sexagenary_calendar;

  /// No description provided for @huangdi_era.
  ///
  /// In en, this message translates to:
  /// **'Huangdi Era'**
  String get huangdi_era;

  /// No description provided for @islamic_calendar.
  ///
  /// In en, this message translates to:
  /// **'Hijri Calendar'**
  String get islamic_calendar;

  /// No description provided for @astronomy.
  ///
  /// In en, this message translates to:
  /// **'Astronomy'**
  String get astronomy;

  /// No description provided for @days_from_j2000.
  ///
  /// In en, this message translates to:
  /// **'Days from J2000 approx.'**
  String get days_from_j2000;

  /// No description provided for @weekday_mon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get weekday_mon;

  /// No description provided for @weekday_tue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get weekday_tue;

  /// No description provided for @weekday_wed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get weekday_wed;

  /// No description provided for @weekday_thu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get weekday_thu;

  /// No description provided for @weekday_fri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get weekday_fri;

  /// No description provided for @weekday_sat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get weekday_sat;

  /// No description provided for @weekday_sun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get weekday_sun;

  /// No description provided for @day_details.
  ///
  /// In en, this message translates to:
  /// **'Day Details'**
  String get day_details;

  /// No description provided for @eclipse_finder.
  ///
  /// In en, this message translates to:
  /// **'Eclipse Finder & Forecast'**
  String get eclipse_finder;

  /// No description provided for @daily_altitude.
  ///
  /// In en, this message translates to:
  /// **'24-Hour Solar & Lunar Altitude'**
  String get daily_altitude;

  /// No description provided for @drag_grid_hint.
  ///
  /// In en, this message translates to:
  /// **'Drag horizontally within grid to simulate time'**
  String get drag_grid_hint;

  /// No description provided for @daytime.
  ///
  /// In en, this message translates to:
  /// **'Daytime'**
  String get daytime;

  /// No description provided for @nighttime.
  ///
  /// In en, this message translates to:
  /// **'Nighttime'**
  String get nighttime;

  /// No description provided for @sun_above_horizon.
  ///
  /// In en, this message translates to:
  /// **'Sun above horizon'**
  String get sun_above_horizon;

  /// No description provided for @sun_below_horizon.
  ///
  /// In en, this message translates to:
  /// **'Sun below horizon'**
  String get sun_below_horizon;

  /// No description provided for @moon_above_horizon.
  ///
  /// In en, this message translates to:
  /// **'Above horizon'**
  String get moon_above_horizon;

  /// No description provided for @moon_below_horizon.
  ///
  /// In en, this message translates to:
  /// **'Below horizon'**
  String get moon_below_horizon;

  /// No description provided for @moon_geometry_title.
  ///
  /// In en, this message translates to:
  /// **'Lunar Phase Geometry'**
  String get moon_geometry_title;

  /// No description provided for @moon_geometry_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Realtime sunlight direction and Earth-Moon alignment; drag along orbit to simulate phases'**
  String get moon_geometry_subtitle;

  /// No description provided for @moon_age.
  ///
  /// In en, this message translates to:
  /// **'Moon Age'**
  String get moon_age;

  /// No description provided for @moon_illumination.
  ///
  /// In en, this message translates to:
  /// **'Illumination'**
  String get moon_illumination;

  /// No description provided for @sun_moon_angle.
  ///
  /// In en, this message translates to:
  /// **'Sun-Moon Angle'**
  String get sun_moon_angle;

  /// No description provided for @moon_position.
  ///
  /// In en, this message translates to:
  /// **'Moon Position'**
  String get moon_position;

  /// No description provided for @season_spring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get season_spring;

  /// No description provided for @season_summer.
  ///
  /// In en, this message translates to:
  /// **'Summer'**
  String get season_summer;

  /// No description provided for @season_autumn.
  ///
  /// In en, this message translates to:
  /// **'Autumn'**
  String get season_autumn;

  /// No description provided for @season_winter.
  ///
  /// In en, this message translates to:
  /// **'Winter'**
  String get season_winter;

  /// No description provided for @season_year_suffix.
  ///
  /// In en, this message translates to:
  /// **' Tropical Year'**
  String get season_year_suffix;

  /// No description provided for @solar_term_year_hint.
  ///
  /// In en, this message translates to:
  /// **'Lichun to next year Dahan · Click node to jump to exact solar term moment'**
  String get solar_term_year_hint;

  /// No description provided for @jump_to_term_time.
  ///
  /// In en, this message translates to:
  /// **'Jump to the solar-term transition'**
  String get jump_to_term_time;

  /// No description provided for @terminator_line.
  ///
  /// In en, this message translates to:
  /// **'Terminator Line'**
  String get terminator_line;

  /// No description provided for @observer_location.
  ///
  /// In en, this message translates to:
  /// **'Observer Location'**
  String get observer_location;

  /// No description provided for @shadow_lab_title.
  ///
  /// In en, this message translates to:
  /// **'Earth-Moon Shadow Cone Lab'**
  String get shadow_lab_title;

  /// No description provided for @direct_sun.
  ///
  /// In en, this message translates to:
  /// **'Direct Sun'**
  String get direct_sun;

  /// No description provided for @geocentric_ref.
  ///
  /// In en, this message translates to:
  /// **'Geocentric 3D Frame'**
  String get geocentric_ref;

  /// No description provided for @subsolar_point_label.
  ///
  /// In en, this message translates to:
  /// **'Subsolar Point'**
  String get subsolar_point_label;

  /// No description provided for @observer_point_label.
  ///
  /// In en, this message translates to:
  /// **'Observer Point'**
  String get observer_point_label;

  /// No description provided for @sun_geom_alt.
  ///
  /// In en, this message translates to:
  /// **'Solar Geom Altitude'**
  String get sun_geom_alt;

  /// No description provided for @axis_landmark.
  ///
  /// In en, this message translates to:
  /// **'Shadow Axis Landmark'**
  String get axis_landmark;

  /// No description provided for @center_magnitude.
  ///
  /// In en, this message translates to:
  /// **'Instant Center Mag'**
  String get center_magnitude;

  /// No description provided for @observer_magnitude.
  ///
  /// In en, this message translates to:
  /// **'Observer Magnitude'**
  String get observer_magnitude;

  /// No description provided for @observer_obscuration.
  ///
  /// In en, this message translates to:
  /// **'Observer Obscuration'**
  String get observer_obscuration;

  /// No description provided for @time_scan.
  ///
  /// In en, this message translates to:
  /// **'Time Scrubber'**
  String get time_scan;

  /// No description provided for @time_scan_hint.
  ///
  /// In en, this message translates to:
  /// **'Dragging timeline recomputes solar illumination, terminator line and shadow geometry.'**
  String get time_scan_hint;

  /// No description provided for @eclipse_occurring.
  ///
  /// In en, this message translates to:
  /// **'Occurring Now'**
  String get eclipse_occurring;

  /// No description provided for @eclipse_next.
  ///
  /// In en, this message translates to:
  /// **'Next Eclipse'**
  String get eclipse_next;

  /// No description provided for @prev_eclipse_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous Eclipse'**
  String get prev_eclipse_tooltip;

  /// No description provided for @jump_to_max_eclipse.
  ///
  /// In en, this message translates to:
  /// **'Jump to Max'**
  String get jump_to_max_eclipse;

  /// No description provided for @next_eclipse_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Next Eclipse'**
  String get next_eclipse_tooltip;

  /// No description provided for @expand_details.
  ///
  /// In en, this message translates to:
  /// **'Expand Details'**
  String get expand_details;

  /// No description provided for @collapse_details.
  ///
  /// In en, this message translates to:
  /// **'Collapse Details'**
  String get collapse_details;

  /// No description provided for @max_magnitude.
  ///
  /// In en, this message translates to:
  /// **'Max Magnitude'**
  String get max_magnitude;

  /// No description provided for @max_eclipse_place.
  ///
  /// In en, this message translates to:
  /// **'Max Eclipse Place'**
  String get max_eclipse_place;

  /// No description provided for @sublunar_point_label.
  ///
  /// In en, this message translates to:
  /// **'Sublunar Point'**
  String get sublunar_point_label;

  /// No description provided for @earth_moon_distance.
  ///
  /// In en, this message translates to:
  /// **'Earth-Moon Distance'**
  String get earth_moon_distance;

  /// No description provided for @thousand_km.
  ///
  /// In en, this message translates to:
  /// **'k km'**
  String get thousand_km;

  /// No description provided for @rendering_paused.
  ///
  /// In en, this message translates to:
  /// **'Resizing · 3D Rendering Paused'**
  String get rendering_paused;

  /// No description provided for @panel_windows.
  ///
  /// In en, this message translates to:
  /// **'Panel Windows'**
  String get panel_windows;

  /// No description provided for @legend_3d_window.
  ///
  /// In en, this message translates to:
  /// **'3D Legend Window'**
  String get legend_3d_window;

  /// No description provided for @eclipse_hud_window.
  ///
  /// In en, this message translates to:
  /// **'Eclipse Data HUD'**
  String get eclipse_hud_window;

  /// No description provided for @annotate_coords.
  ///
  /// In en, this message translates to:
  /// **'Annotate Coordinates'**
  String get annotate_coords;

  /// No description provided for @layers_3d.
  ///
  /// In en, this message translates to:
  /// **'3D Layers'**
  String get layers_3d;

  /// No description provided for @country_borders.
  ///
  /// In en, this message translates to:
  /// **'Country Borders'**
  String get country_borders;

  /// No description provided for @graticule_grid.
  ///
  /// In en, this message translates to:
  /// **'Graticule Grid'**
  String get graticule_grid;

  /// No description provided for @eclipse_contours_shadow.
  ///
  /// In en, this message translates to:
  /// **'Contours / Shadow Cone'**
  String get eclipse_contours_shadow;

  /// No description provided for @besselian_plane.
  ///
  /// In en, this message translates to:
  /// **'Besselian Plane'**
  String get besselian_plane;

  /// No description provided for @l1_penumbra.
  ///
  /// In en, this message translates to:
  /// **'L1 Penumbra'**
  String get l1_penumbra;

  /// No description provided for @l2_umbra.
  ///
  /// In en, this message translates to:
  /// **'L2 Umbra'**
  String get l2_umbra;

  /// No description provided for @l2_antumbra.
  ///
  /// In en, this message translates to:
  /// **'L2 Antumbra'**
  String get l2_antumbra;

  /// No description provided for @path_width_duration.
  ///
  /// In en, this message translates to:
  /// **'Path Width / Duration'**
  String get path_width_duration;

  /// No description provided for @sun_distance.
  ///
  /// In en, this message translates to:
  /// **'Sun-Earth Distance'**
  String get sun_distance;

  /// No description provided for @error_search_range.
  ///
  /// In en, this message translates to:
  /// **'Year range -4712…9999, Month 1…12, Count 1…1200'**
  String get error_search_range;

  /// No description provided for @error_no_eclipses_found.
  ///
  /// In en, this message translates to:
  /// **'No eclipses detected in the specified synodic month range'**
  String get error_no_eclipses_found;

  /// No description provided for @search_algorithm_hint.
  ///
  /// In en, this message translates to:
  /// **'Filters synodic months via nodal latitude before computing shadow cone geometry'**
  String get search_algorithm_hint;

  /// No description provided for @detected_eclipses_prefix.
  ///
  /// In en, this message translates to:
  /// **'Detected'**
  String get detected_eclipses_prefix;

  /// No description provided for @detected_eclipses_suffix.
  ///
  /// In en, this message translates to:
  /// **'eclipses · Click row to inspect details'**
  String get detected_eclipses_suffix;

  /// No description provided for @besselian_overview.
  ///
  /// In en, this message translates to:
  /// **'Besselian Overview'**
  String get besselian_overview;

  /// No description provided for @surface_eclipse_limits.
  ///
  /// In en, this message translates to:
  /// **'Surface Limits'**
  String get surface_eclipse_limits;

  /// No description provided for @besselian_equatorial.
  ///
  /// In en, this message translates to:
  /// **'Equatorial'**
  String get besselian_equatorial;

  /// No description provided for @besselian_ecliptic.
  ///
  /// In en, this message translates to:
  /// **'Ecliptic'**
  String get besselian_ecliptic;

  /// No description provided for @besselian_diagram_title.
  ///
  /// In en, this message translates to:
  /// **'Besselian Plane Diagram'**
  String get besselian_diagram_title;

  /// No description provided for @surface_projection_title.
  ///
  /// In en, this message translates to:
  /// **'Surface Eclipse Limits Projection'**
  String get surface_projection_title;

  /// No description provided for @type_codes_explanation.
  ///
  /// In en, this message translates to:
  /// **'Type codes: T Total, T0 Non-central Total, T1 Partial Umbra; A/A0/A1 Annular equivalents; P Partial; H Hybrid (A-T-A), H2 (T-T-A), H3 (A-T-T). Coordinates are positive for East/North.'**
  String get type_codes_explanation;

  /// No description provided for @center_point_features.
  ///
  /// In en, this message translates to:
  /// **'Central Line Features'**
  String get center_point_features;

  /// No description provided for @feature_output_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Corresponding to standard rsGS.feature() output'**
  String get feature_output_subtitle;

  /// No description provided for @axis_geocentric_dist.
  ///
  /// In en, this message translates to:
  /// **'Axis Geocentric Distance γ'**
  String get axis_geocentric_dist;

  /// No description provided for @center_coords_label.
  ///
  /// In en, this message translates to:
  /// **'Center Landmark (Lon, Lat)'**
  String get center_coords_label;

  /// No description provided for @center_time_tm.
  ///
  /// In en, this message translates to:
  /// **'Maximum Time tm (TD)'**
  String get center_time_tm;

  /// No description provided for @solar_azimuth_altitude.
  ///
  /// In en, this message translates to:
  /// **'Solar Position (Az, Alt)'**
  String get solar_azimuth_altitude;

  /// No description provided for @eclipse_type_lx.
  ///
  /// In en, this message translates to:
  /// **'Eclipse Type LX'**
  String get eclipse_type_lx;

  /// No description provided for @central_duration.
  ///
  /// In en, this message translates to:
  /// **'Central Duration'**
  String get central_duration;

  /// No description provided for @path_width.
  ///
  /// In en, this message translates to:
  /// **'Path Width'**
  String get path_width;

  /// No description provided for @earth_moon_sun_distance.
  ///
  /// In en, this message translates to:
  /// **'Moon / Sun Distance'**
  String get earth_moon_sun_distance;

  /// No description provided for @umbra_penumbra_radii.
  ///
  /// In en, this message translates to:
  /// **'Umbra / Penumbra Radii'**
  String get umbra_penumbra_radii;

  /// No description provided for @million_km.
  ///
  /// In en, this message translates to:
  /// **'Mkm'**
  String get million_km;

  /// No description provided for @proj_oblique_orthographic.
  ///
  /// In en, this message translates to:
  /// **'Oblique Orthographic'**
  String get proj_oblique_orthographic;

  /// No description provided for @proj_oblique_equidistant.
  ///
  /// In en, this message translates to:
  /// **'Oblique Equidistant'**
  String get proj_oblique_equidistant;

  /// No description provided for @proj_oblique_equal_area.
  ///
  /// In en, this message translates to:
  /// **'Oblique Equal-Area'**
  String get proj_oblique_equal_area;

  /// No description provided for @proj_oblique_conformal.
  ///
  /// In en, this message translates to:
  /// **'Oblique Conformal'**
  String get proj_oblique_conformal;

  /// No description provided for @proj_mollweide.
  ///
  /// In en, this message translates to:
  /// **'Mollweide'**
  String get proj_mollweide;

  /// No description provided for @proj_equirectangular.
  ///
  /// In en, this message translates to:
  /// **'Equirectangular'**
  String get proj_equirectangular;

  /// No description provided for @proj_mercator.
  ///
  /// In en, this message translates to:
  /// **'Mercator'**
  String get proj_mercator;

  /// No description provided for @proj_polyconic.
  ///
  /// In en, this message translates to:
  /// **'Polyconic'**
  String get proj_polyconic;

  /// No description provided for @proj_chinese_lantern.
  ///
  /// In en, this message translates to:
  /// **'Chinese Lantern'**
  String get proj_chinese_lantern;

  /// No description provided for @map_projection_label.
  ///
  /// In en, this message translates to:
  /// **'Map Projection'**
  String get map_projection_label;

  /// No description provided for @fullscreen_view.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen View & Zoom'**
  String get fullscreen_view;

  /// No description provided for @exit_fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit Fullscreen'**
  String get exit_fullscreen;

  /// No description provided for @pinch_drag_hint.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom · Drag to pan'**
  String get pinch_drag_hint;

  /// No description provided for @contacts_overview_title.
  ///
  /// In en, this message translates to:
  /// **'Eclipse Overview (Dynamical Time)'**
  String get contacts_overview_title;

  /// No description provided for @contacts_overview_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Contact times and landmarks; JDE is Julian Ephemeris Day'**
  String get contacts_overview_subtitle;

  /// No description provided for @event_column.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get event_column;

  /// No description provided for @code_column.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code_column;

  /// No description provided for @longitude_column.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get longitude_column;

  /// No description provided for @latitude_column.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get latitude_column;

  /// No description provided for @ar_req_hint.
  ///
  /// In en, this message translates to:
  /// **'AR observation requires Android/iOS rear camera and motion sensors.'**
  String get ar_req_hint;

  /// No description provided for @ar_platform_unsupported_title.
  ///
  /// In en, this message translates to:
  /// **'AR is unavailable on this platform'**
  String get ar_platform_unsupported_title;

  /// No description provided for @ar_platform_unsupported_detail.
  ///
  /// In en, this message translates to:
  /// **'Use an Android or iOS device with a rear camera and motion sensors to start AR observation.'**
  String get ar_platform_unsupported_detail;

  /// No description provided for @ar_device_unsupported_title.
  ///
  /// In en, this message translates to:
  /// **'This device does not support AR observation'**
  String get ar_device_unsupported_title;

  /// No description provided for @ar_no_rear_camera.
  ///
  /// In en, this message translates to:
  /// **'No rear camera was detected. AR observation needs a rear camera to align paths with the live view.'**
  String get ar_no_rear_camera;

  /// No description provided for @camera_denied_title.
  ///
  /// In en, this message translates to:
  /// **'Camera access is required'**
  String get camera_denied_title;

  /// No description provided for @camera_restricted_title.
  ///
  /// In en, this message translates to:
  /// **'Camera access is unavailable'**
  String get camera_restricted_title;

  /// No description provided for @ar_camera_retry_detail.
  ///
  /// In en, this message translates to:
  /// **'The camera could not be started. Close other camera apps and try again.'**
  String get ar_camera_retry_detail;

  /// No description provided for @camera_denied.
  ///
  /// In en, this message translates to:
  /// **'Camera permission denied. Please grant camera access in system settings.'**
  String get camera_denied;

  /// No description provided for @camera_restricted.
  ///
  /// In en, this message translates to:
  /// **'Camera access restricted on this device.'**
  String get camera_restricted;

  /// No description provided for @camera_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to start camera'**
  String get camera_error;

  /// No description provided for @ar_trajectory.
  ///
  /// In en, this message translates to:
  /// **'AR Sun and Moon Paths'**
  String get ar_trajectory;

  /// No description provided for @azimuth_label.
  ///
  /// In en, this message translates to:
  /// **'Azimuth'**
  String get azimuth_label;

  /// No description provided for @altitude_angle_label.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get altitude_angle_label;

  /// No description provided for @optical_zoom.
  ///
  /// In en, this message translates to:
  /// **'Optical'**
  String get optical_zoom;

  /// No description provided for @other_ranges.
  ///
  /// In en, this message translates to:
  /// **'Other ranges'**
  String get other_ranges;

  /// No description provided for @capture_failed.
  ///
  /// In en, this message translates to:
  /// **'Capture failed'**
  String get capture_failed;

  /// No description provided for @zoom_unavailable.
  ///
  /// In en, this message translates to:
  /// **'This focal length is unavailable to third-party apps:'**
  String get zoom_unavailable;

  /// No description provided for @camera_fov_estimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated camera field of view · Limited projection accuracy'**
  String get camera_fov_estimated;

  /// No description provided for @camera_torch_on.
  ///
  /// In en, this message translates to:
  /// **'Turn flashlight on'**
  String get camera_torch_on;

  /// No description provided for @camera_torch_off.
  ///
  /// In en, this message translates to:
  /// **'Turn flashlight off'**
  String get camera_torch_off;

  /// No description provided for @attitude_unavailable.
  ///
  /// In en, this message translates to:
  /// **'Device orientation sensor unavailable; spatial trajectories stopped.'**
  String get attitude_unavailable;

  /// No description provided for @hud_compositing.
  ///
  /// In en, this message translates to:
  /// **'Compositing HUD Photo…'**
  String get hud_compositing;

  /// No description provided for @back_tooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back_tooltip;

  /// No description provided for @refresh_gps.
  ///
  /// In en, this message translates to:
  /// **'Refresh GPS'**
  String get refresh_gps;

  /// No description provided for @today_ar.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today_ar;

  /// No description provided for @tomorrow_ar.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow_ar;

  /// No description provided for @front_camera.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get front_camera;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @photo_saved.
  ///
  /// In en, this message translates to:
  /// **'Saved to System Gallery'**
  String get photo_saved;

  /// No description provided for @photo_save_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save photo'**
  String get photo_save_failed;

  /// No description provided for @ar_preview_title.
  ///
  /// In en, this message translates to:
  /// **'AR Photo Preview'**
  String get ar_preview_title;

  /// No description provided for @retake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get retake;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @save_album.
  ///
  /// In en, this message translates to:
  /// **'Save Photo'**
  String get save_album;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @heading_low_accuracy.
  ///
  /// In en, this message translates to:
  /// **'Heading accuracy low · Move away from metal and wave in figure 8'**
  String get heading_low_accuracy;

  /// No description provided for @take_hud_photo.
  ///
  /// In en, this message translates to:
  /// **'Take HUD Photo'**
  String get take_hud_photo;

  /// No description provided for @time_passed.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get time_passed;

  /// No description provided for @time_remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get time_remaining;

  /// No description provided for @north_pole_sunlit.
  ///
  /// In en, this message translates to:
  /// **'North Pole (sunlit)'**
  String get north_pole_sunlit;

  /// No description provided for @north_pole_dark.
  ///
  /// In en, this message translates to:
  /// **'North Pole (dark)'**
  String get north_pole_dark;

  /// No description provided for @shadow_axis_besselian_line.
  ///
  /// In en, this message translates to:
  /// **'Shadow Axis – Besselian Intersection'**
  String get shadow_axis_besselian_line;

  /// No description provided for @besselian_ecliptic_line.
  ///
  /// In en, this message translates to:
  /// **'Ecliptic Intersection'**
  String get besselian_ecliptic_line;

  /// No description provided for @besselian_equatorial_line.
  ///
  /// In en, this message translates to:
  /// **'Equatorial Intersection'**
  String get besselian_equatorial_line;

  /// No description provided for @current_event_legend.
  ///
  /// In en, this message translates to:
  /// **'Current Event'**
  String get current_event_legend;

  /// No description provided for @computing_magnitude_field.
  ///
  /// In en, this message translates to:
  /// **'Computing magnitude field for all events…'**
  String get computing_magnitude_field;

  /// No description provided for @shadow_contacts_title.
  ///
  /// In en, this message translates to:
  /// **'Shadow Contacts'**
  String get shadow_contacts_title;

  /// No description provided for @central_duration_label.
  ///
  /// In en, this message translates to:
  /// **'Central Duration'**
  String get central_duration_label;

  /// No description provided for @annular_band_width.
  ///
  /// In en, this message translates to:
  /// **'Annular Band Width'**
  String get annular_band_width;

  /// No description provided for @total_band_width.
  ///
  /// In en, this message translates to:
  /// **'Total Band Width'**
  String get total_band_width;

  /// No description provided for @hybrid_band_width.
  ///
  /// In en, this message translates to:
  /// **'Central Band Width'**
  String get hybrid_band_width;

  /// No description provided for @central_band.
  ///
  /// In en, this message translates to:
  /// **'Central Band'**
  String get central_band;

  /// No description provided for @yellow_line_hint.
  ///
  /// In en, this message translates to:
  /// **'Yellow: central band boundary from umbra/antumbra internal/external contacts'**
  String get yellow_line_hint;

  /// No description provided for @syzygy_jde_prefix.
  ///
  /// In en, this message translates to:
  /// **'Syzygy JDE'**
  String get syzygy_jde_prefix;

  /// No description provided for @magnitude_field_suffix.
  ///
  /// In en, this message translates to:
  /// **'Max Eclipse Magnitude Field'**
  String get magnitude_field_suffix;

  /// No description provided for @globe_loading_renderer.
  ///
  /// In en, this message translates to:
  /// **'Initializing 3D renderer'**
  String get globe_loading_renderer;

  /// No description provided for @globe_loading_done.
  ///
  /// In en, this message translates to:
  /// **'Loaded'**
  String get globe_loading_done;

  /// No description provided for @globe_loading_error.
  ///
  /// In en, this message translates to:
  /// **'3D globe failed to load'**
  String get globe_loading_error;

  /// No description provided for @globe_loading_failed.
  ///
  /// In en, this message translates to:
  /// **'Load failed'**
  String get globe_loading_failed;

  /// No description provided for @globe_stage_build_scene.
  ///
  /// In en, this message translates to:
  /// **'Building 3D scene'**
  String get globe_stage_build_scene;

  /// No description provided for @globe_stage_decode_day.
  ///
  /// In en, this message translates to:
  /// **'Decoding 4K day texture'**
  String get globe_stage_decode_day;

  /// No description provided for @globe_asset_day.
  ///
  /// In en, this message translates to:
  /// **'4K day texture'**
  String get globe_asset_day;

  /// No description provided for @globe_stage_build_material.
  ///
  /// In en, this message translates to:
  /// **'Building 4K earth material'**
  String get globe_stage_build_material;

  /// No description provided for @globe_stage_upload_day.
  ///
  /// In en, this message translates to:
  /// **'Uploading day texture to GPU'**
  String get globe_stage_upload_day;

  /// No description provided for @globe_stage_decode_night.
  ///
  /// In en, this message translates to:
  /// **'Decoding 4K city lights'**
  String get globe_stage_decode_night;

  /// No description provided for @globe_asset_night.
  ///
  /// In en, this message translates to:
  /// **'4K city lights'**
  String get globe_asset_night;

  /// No description provided for @globe_stage_upload_night.
  ///
  /// In en, this message translates to:
  /// **'Uploading night texture to GPU'**
  String get globe_stage_upload_night;

  /// No description provided for @globe_stage_decode_surface.
  ///
  /// In en, this message translates to:
  /// **'Decoding 4K normal / height'**
  String get globe_stage_decode_surface;

  /// No description provided for @globe_asset_surface.
  ///
  /// In en, this message translates to:
  /// **'4K normal / height'**
  String get globe_asset_surface;

  /// No description provided for @globe_stage_upload_surface.
  ///
  /// In en, this message translates to:
  /// **'Uploading surface channels to GPU'**
  String get globe_stage_upload_surface;

  /// No description provided for @globe_stage_atmosphere.
  ///
  /// In en, this message translates to:
  /// **'Building atmosphere layer'**
  String get globe_stage_atmosphere;

  /// No description provided for @globe_stage_world_borders.
  ///
  /// In en, this message translates to:
  /// **'Parsing world borders'**
  String get globe_stage_world_borders;

  /// No description provided for @globe_stage_annotations.
  ///
  /// In en, this message translates to:
  /// **'Generating scientific annotations'**
  String get globe_stage_annotations;

  /// No description provided for @globe_stage_finalize.
  ///
  /// In en, this message translates to:
  /// **'Finalizing GPU scene'**
  String get globe_stage_finalize;

  /// No description provided for @globe_stage_upload_borders.
  ///
  /// In en, this message translates to:
  /// **'Uploading country borders'**
  String get globe_stage_upload_borders;

  /// Location result with reverse-geocoded name and accuracy.
  ///
  /// In en, this message translates to:
  /// **'Location: {placeName} (accuracy about {accuracyMeters} m)'**
  String location_resolved(String placeName, int accuracyMeters);

  /// No description provided for @location_failed.
  ///
  /// In en, this message translates to:
  /// **'Location failed. Try again later or enter coordinates manually.'**
  String get location_failed;

  /// No description provided for @location_unsupported.
  ///
  /// In en, this message translates to:
  /// **'Automatic location is not supported on this platform.'**
  String get location_unsupported;

  /// No description provided for @location_service_disabled.
  ///
  /// In en, this message translates to:
  /// **'System location services are turned off.'**
  String get location_service_disabled;

  /// No description provided for @location_permission_denied.
  ///
  /// In en, this message translates to:
  /// **'Location permission was denied.'**
  String get location_permission_denied;

  /// No description provided for @location_permission_denied_forever.
  ///
  /// In en, this message translates to:
  /// **'Location permission is permanently denied. Enable it in system settings.'**
  String get location_permission_denied_forever;

  /// No description provided for @location_timed_out.
  ///
  /// In en, this message translates to:
  /// **'High-accuracy location timed out. Check GPS permission and service status.'**
  String get location_timed_out;

  /// No description provided for @environment_manual.
  ///
  /// In en, this message translates to:
  /// **'Using manual environmental parameters.'**
  String get environment_manual;

  /// No description provided for @environment_reading.
  ///
  /// In en, this message translates to:
  /// **'Reading barometer…'**
  String get environment_reading;

  /// No description provided for @environment_updated_pressure.
  ///
  /// In en, this message translates to:
  /// **'Updated from barometer.'**
  String get environment_updated_pressure;

  /// No description provided for @environment_updated_altitude.
  ///
  /// In en, this message translates to:
  /// **'Updated from GNSS altitude.'**
  String get environment_updated_altitude;

  /// No description provided for @environment_updated_both.
  ///
  /// In en, this message translates to:
  /// **'Updated from barometer and GNSS altitude.'**
  String get environment_updated_both;

  /// No description provided for @environment_unavailable.
  ///
  /// In en, this message translates to:
  /// **'Automatic readings unavailable; manual/default parameters retained.'**
  String get environment_unavailable;

  /// No description provided for @zodiac_aries.
  ///
  /// In en, this message translates to:
  /// **'Aries'**
  String get zodiac_aries;

  /// No description provided for @zodiac_taurus.
  ///
  /// In en, this message translates to:
  /// **'Taurus'**
  String get zodiac_taurus;

  /// No description provided for @zodiac_gemini.
  ///
  /// In en, this message translates to:
  /// **'Gemini'**
  String get zodiac_gemini;

  /// No description provided for @zodiac_cancer.
  ///
  /// In en, this message translates to:
  /// **'Cancer'**
  String get zodiac_cancer;

  /// No description provided for @zodiac_leo.
  ///
  /// In en, this message translates to:
  /// **'Leo'**
  String get zodiac_leo;

  /// No description provided for @zodiac_virgo.
  ///
  /// In en, this message translates to:
  /// **'Virgo'**
  String get zodiac_virgo;

  /// No description provided for @zodiac_libra.
  ///
  /// In en, this message translates to:
  /// **'Libra'**
  String get zodiac_libra;

  /// No description provided for @zodiac_scorpio.
  ///
  /// In en, this message translates to:
  /// **'Scorpio'**
  String get zodiac_scorpio;

  /// No description provided for @zodiac_sagittarius.
  ///
  /// In en, this message translates to:
  /// **'Sagittarius'**
  String get zodiac_sagittarius;

  /// No description provided for @zodiac_capricorn.
  ///
  /// In en, this message translates to:
  /// **'Capricorn'**
  String get zodiac_capricorn;

  /// No description provided for @zodiac_aquarius.
  ///
  /// In en, this message translates to:
  /// **'Aquarius'**
  String get zodiac_aquarius;

  /// No description provided for @zodiac_pisces.
  ///
  /// In en, this message translates to:
  /// **'Pisces'**
  String get zodiac_pisces;
}

class _GeneratedAppLocalizationsDelegate
    extends LocalizationsDelegate<GeneratedAppLocalizations> {
  const _GeneratedAppLocalizationsDelegate();

  @override
  Future<GeneratedAppLocalizations> load(Locale locale) {
    return SynchronousFuture<GeneratedAppLocalizations>(
      lookupGeneratedAppLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'ja',
    'ko',
    'ru',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_GeneratedAppLocalizationsDelegate old) => false;
}

GeneratedAppLocalizations lookupGeneratedAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return GeneratedAppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return GeneratedAppLocalizationsDe();
    case 'en':
      return GeneratedAppLocalizationsEn();
    case 'es':
      return GeneratedAppLocalizationsEs();
    case 'fr':
      return GeneratedAppLocalizationsFr();
    case 'ja':
      return GeneratedAppLocalizationsJa();
    case 'ko':
      return GeneratedAppLocalizationsKo();
    case 'ru':
      return GeneratedAppLocalizationsRu();
    case 'zh':
      return GeneratedAppLocalizationsZh();
  }

  throw FlutterError(
    'GeneratedAppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
