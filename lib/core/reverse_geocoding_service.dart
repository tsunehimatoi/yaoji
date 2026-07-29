// ignore_for_file: prefer_initializing_formals

import 'package:flutter/widgets.dart';

import 'geography_models.dart';
import 'geography_repository.dart';

export 'geography_models.dart' show GeocodedLocation;

class ReverseGeocodingService {
  // A public parameter keeps the service easy to replace in tests.
  const ReverseGeocodingService({GeographyRepository? repository})
    : _repository = repository;

  final GeographyRepository? _repository;

  GeographyRepository get _resolvedRepository =>
      _repository ?? GeographyRepository.shared;

  Future<GeocodedLocation?> reverseGeocodeDetails(
    double latitude,
    double longitude, {
    Locale locale = const Locale('en'),
  }) {
    if (!_validCoordinates(latitude, longitude)) {
      return Future.value(null);
    }
    return _resolvedRepository.reverseGeocode(latitude, longitude, locale);
  }

  Future<String?> reverseGeocode(
    double latitude,
    double longitude, {
    Locale locale = const Locale('en'),
  }) async {
    if (!_validCoordinates(latitude, longitude)) return null;
    final result = await reverseGeocodeDetails(
      latitude,
      longitude,
      locale: locale,
    );
    return result?.displayName() ?? _formatCoordinates(latitude, longitude);
  }

  Future<String?> resolvePlaceName(
    int geonameId, {
    Locale locale = const Locale('en'),
  }) async {
    final value = await _resolvedRepository.path(geonameId, locale);
    return value?.places.reversed.map((place) => place.name).join('，');
  }

  static String coordinateLabel(double latitude, double longitude) =>
      _formatCoordinates(latitude, longitude);

  static bool _validCoordinates(double latitude, double longitude) =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  static String _formatCoordinates(double lat, double lon) {
    final latStr = lat >= 0
        ? '北纬 ${lat.toStringAsFixed(2)}°'
        : '南纬 ${(-lat).toStringAsFixed(2)}°';
    final lonStr = lon >= 0
        ? '东经 ${lon.toStringAsFixed(2)}°'
        : '西经 ${(-lon).toStringAsFixed(2)}°';
    return '$latStr, $lonStr';
  }
}
