import 'package:flutter/widgets.dart';

enum GeoLevel {
  country(0),
  admin1(1),
  admin2(2),
  admin3(3),
  locality(4);

  const GeoLevel(this.databaseValue);

  final int databaseValue;

  static GeoLevel fromDatabase(int value) =>
      GeoLevel.values.firstWhere((level) => level.databaseValue == value);
}

class GeoPlace {
  const GeoPlace({
    required this.geonameId,
    required this.level,
    required this.featureCode,
    required this.countryIso2,
    required this.countryIso3,
    required this.countryIsoNumeric,
    required this.sourceCountryIso2,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.population,
    required this.timezone,
    required this.hasChildren,
    this.parentId,
    this.selectionGeonameId,
  });

  final int geonameId;
  final GeoLevel level;
  final String featureCode;
  final int? parentId;
  final int? selectionGeonameId;
  final String countryIso2;
  final String countryIso3;
  final String countryIsoNumeric;
  final String sourceCountryIso2;
  final String name;
  final double latitude;
  final double longitude;
  final int population;
  final String timezone;
  final bool hasChildren;

  int get effectiveGeonameId => selectionGeonameId ?? geonameId;
}

class GeoPlacePath {
  const GeoPlacePath(this.places);

  final List<GeoPlace> places;

  GeoPlace get leaf => places.last;

  String displayName({String separator = ' → '}) =>
      places.map((place) => place.name).join(separator);
}

class GeoSearchResult {
  const GeoSearchResult({required this.place, required this.path});

  final GeoPlace place;
  final GeoPlacePath path;
}

class GeocodedLocation {
  const GeocodedLocation({
    required this.place,
    required this.path,
    required this.distanceKm,
  });

  final GeoPlace place;
  final GeoPlacePath path;
  final double distanceKm;

  String displayName({String separator = '，'}) =>
      path.places.reversed.map((place) => place.name).join(separator);
}

extension GeoLocaleCode on Locale {
  String get geographyLanguageTag {
    final parts = <String>[
      languageCode,
      if (scriptCode != null && scriptCode!.isNotEmpty) scriptCode!,
      if (countryCode != null && countryCode!.isNotEmpty) countryCode!,
    ];
    return parts.join('-').toLowerCase();
  }
}
