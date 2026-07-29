import 'package:lat_lng_to_timezone/lat_lng_to_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class TimezoneResolution {
  const TimezoneResolution({required this.name, required this.offset});

  final String name;
  final double offset;
}

class TimezoneService {
  TimezoneService();

  static bool _initialized = false;

  TimezoneResolution? resolve({
    required double latitude,
    required double longitude,
    required int year,
    required int month,
    required int day,
    required int hour,
    required int minute,
  }) {
    try {
      if (!_initialized) {
        tz_data.initializeTimeZones();
        _initialized = true;
      }
      final name = latLngToTimezoneString(latitude, longitude);
      if (name == 'unknown') return null;
      final location = tz.getLocation(name);
      final local = tz.TZDateTime(location, year, month, day, hour, minute);
      return TimezoneResolution(
        name: name,
        offset: local.timeZoneOffset.inMinutes / 60,
      );
    } catch (_) {
      return null;
    }
  }
}
