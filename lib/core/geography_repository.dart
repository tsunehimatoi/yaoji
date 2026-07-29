import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' hide Table;

import 'geography_connection.dart';
import 'geography_models.dart';

const _earthRadiusKm = 6371.0088;

class _GeographyDatabase extends GeneratedDatabase {
  _GeographyDatabase(super.executor);

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  int get schemaVersion => 1;
}

class GeographyRepository {
  GeographyRepository({QueryExecutor? executor})
    : _database = _GeographyDatabase(executor ?? openGeographyExecutor());

  final _GeographyDatabase _database;

  static GeographyRepository? _shared;

  static GeographyRepository get shared => _shared ??= GeographyRepository();

  Future<void> close() => _database.close();

  Future<Map<String, String>> metadata() async {
    final rows = await _database
        .customSelect('SELECT key,value FROM metadata')
        .get();
    return {
      for (final row in rows)
        row.read<String>('key'): row.read<String>('value'),
    };
  }

  Future<List<GeoPlace>> roots(Locale locale) => _places(
    'p.public_level=0 AND p.display_parent_id IS NULL',
    const [],
    locale,
  );

  Future<List<GeoPlace>> children(int parentId, Locale locale) => _places(
    'p.display_parent_id=? AND p.public_level IS NOT NULL '
    'AND p.presentation_id IS NULL',
    [Variable.withInt(parentId)],
    locale,
  );

  Future<GeoPlace?> resolve(int geonameId, Locale locale) async {
    final rows = await _selectPlaces(
      'p.geoname_id=COALESCE('
      '(SELECT target_id FROM place_alias WHERE geoname_id=?),?)',
      [Variable.withInt(geonameId), Variable.withInt(geonameId)],
      locale,
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<GeoPlacePath?> path(int geonameId, Locale locale) async {
    final leaf = await resolve(geonameId, locale);
    if (leaf == null) return null;
    final reversed = <GeoPlace>[leaf];
    var parentId = leaf.parentId;
    final visited = <int>{leaf.geonameId};
    while (parentId != null && visited.add(parentId)) {
      final parent = await resolve(parentId, locale);
      if (parent == null) break;
      reversed.add(parent);
      parentId = parent.parentId;
    }
    return GeoPlacePath(reversed.reversed.toList(growable: false));
  }

  Future<List<GeoSearchResult>> search(
    String query,
    Locale locale, {
    int limit = 40,
  }) async {
    final normalized = _normalizeQuery(query);
    if (normalized.isEmpty) return const [];
    const match =
        'SELECT geoname_id,'
        'MIN(CASE WHEN search_name=? THEN -2.0 ELSE 0.0 END) AS score '
        'FROM place_name WHERE search_name LIKE ? COLLATE NOCASE '
        'GROUP BY geoname_id '
        'UNION SELECT geoname_id,-1.0 FROM place '
        'WHERE public_level=0 AND source_country_iso2=?';
    final variables = <Variable>[
      Variable.withString(normalized),
      Variable.withString('$normalized%'),
      Variable.withString(normalized.toUpperCase()),
    ];
    final rows = await _database
        .customSelect(
          '''
      WITH matches AS ($match)
      SELECT DISTINCT COALESCE(p.presentation_id,p.geoname_id) AS geoname_id,
             matches.score
      FROM matches JOIN place p ON p.geoname_id=matches.geoname_id
      WHERE p.public_level IS NOT NULL
      ORDER BY matches.score,p.population DESC
      LIMIT ?
      ''',
          variables: [...variables, Variable.withInt(limit)],
        )
        .get();
    final results = <GeoSearchResult>[];
    final seen = <int>{};
    for (final row in rows) {
      final id = row.read<int>('geoname_id');
      if (!seen.add(id)) continue;
      final resolvedPath = await path(id, locale);
      if (resolvedPath != null) {
        results.add(
          GeoSearchResult(place: resolvedPath.leaf, path: resolvedPath),
        );
      }
    }
    return results;
  }

  Future<GeocodedLocation?> reverseGeocode(
    double latitude,
    double longitude,
    Locale locale, {
    double maxDistanceKm = 25,
  }) async {
    if (!_validCoordinates(latitude, longitude) ||
        !maxDistanceKm.isFinite ||
        maxDistanceKm <= 0) {
      return null;
    }
    final latitudeDelta = maxDistanceKm / 110.574;
    final longitudeScale = math.cos(latitude * math.pi / 180).abs();
    final longitudeDelta =
        maxDistanceKm / (111.320 * math.max(0.01, longitudeScale));
    final minLatitude = math.max(-90.0, latitude - latitudeDelta);
    final maxLatitude = math.min(90.0, latitude + latitudeDelta);
    final candidates = <QueryRow>[];
    if (longitudeDelta >= 180) {
      candidates.addAll(
        await _spatialCandidates(minLatitude, maxLatitude, -180, 180),
      );
    } else {
      final minLongitude = longitude - longitudeDelta;
      final maxLongitude = longitude + longitudeDelta;
      if (minLongitude < -180) {
        candidates.addAll(
          await _spatialCandidates(
            minLatitude,
            maxLatitude,
            minLongitude + 360,
            180,
          ),
        );
        candidates.addAll(
          await _spatialCandidates(
            minLatitude,
            maxLatitude,
            -180,
            maxLongitude,
          ),
        );
      } else if (maxLongitude > 180) {
        candidates.addAll(
          await _spatialCandidates(minLatitude, maxLatitude, minLongitude, 180),
        );
        candidates.addAll(
          await _spatialCandidates(
            minLatitude,
            maxLatitude,
            -180,
            maxLongitude - 360,
          ),
        );
      } else {
        candidates.addAll(
          await _spatialCandidates(
            minLatitude,
            maxLatitude,
            minLongitude,
            maxLongitude,
          ),
        );
      }
    }
    QueryRow? nearest;
    var nearestDistance = double.infinity;
    for (final candidate in candidates) {
      final distance = _distanceKm(
        latitude,
        longitude,
        candidate.read<double>('latitude'),
        candidate.read<double>('longitude'),
      );
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = candidate;
      }
    }
    if (nearest == null || nearestDistance > maxDistanceKm) return null;
    final id = nearest.read<int>('geoname_id');
    final resolvedPath = await path(id, locale);
    if (resolvedPath == null) return null;
    return GeocodedLocation(
      place: resolvedPath.leaf,
      path: resolvedPath,
      distanceKm: nearestDistance,
    );
  }

  Future<List<QueryRow>> _spatialCandidates(
    double minLatitude,
    double maxLatitude,
    double minLongitude,
    double maxLongitude,
  ) {
    return _database
        .customSelect(
          '''
      SELECT p.geoname_id,p.latitude,p.longitude
      FROM place_spatial s JOIN place p ON p.geoname_id=s.geoname_id
      WHERE s.max_latitude>=? AND s.min_latitude<=?
        AND s.max_longitude>=? AND s.min_longitude<=?
      ''',
          variables: [
            Variable.withReal(minLatitude),
            Variable.withReal(maxLatitude),
            Variable.withReal(minLongitude),
            Variable.withReal(maxLongitude),
          ],
        )
        .get();
  }

  Future<List<GeoPlace>> _places(
    String where,
    List<Variable> variables,
    Locale locale,
  ) => _selectPlaces(where, variables, locale);

  Future<List<GeoPlace>> _selectPlaces(
    String where,
    List<Variable> variables,
    Locale locale, {
    int? limit,
  }) async {
    final tag = locale.geographyLanguageTag;
    final base = locale.languageCode.toLowerCase();
    const baseLanguageMatch = 'pn.language_code=?';
    final baseLanguageOrder = base == 'zh'
        ? 'pn.is_colloquial ASC,pn.is_short ASC,pn.is_preferred DESC,'
              'length(pn.name) DESC,pn.name'
        : 'pn.is_colloquial ASC,pn.is_preferred DESC,pn.is_short DESC,'
              'length(pn.name),pn.name';
    const administrativeNameFilter =
        '(p.public_level NOT BETWEEN 1 AND 3 '
        'OR pn.is_short=0 OR pn.name=p.default_name)';
    final localFallbackExpression = base == 'en'
        ? 'p.default_name'
        : 'p.local_name';
    final rows = await _database
        .customSelect(
          '''
      SELECT p.*,c.iso3 AS source_country_iso3,
        c.iso_numeric AS source_country_iso_numeric,
        COALESCE(
          (SELECT pn.name FROM place_name pn
           WHERE pn.geoname_id=p.geoname_id AND pn.language_code=?
             AND $administrativeNameFilter
           ORDER BY pn.is_colloquial ASC,pn.is_preferred DESC,pn.is_short DESC,
             length(pn.name),pn.name
           LIMIT 1),
          (SELECT pn.name FROM place_name pn
           WHERE pn.geoname_id=p.geoname_id
             AND $baseLanguageMatch
             AND $administrativeNameFilter
            ORDER BY $baseLanguageOrder
            LIMIT 1),
          CASE WHEN p.default_is_local=1 THEN p.default_name END,
          $localFallbackExpression,
          (SELECT pn.name FROM place_name pn
           WHERE pn.geoname_id=p.geoname_id
             AND (pn.language_code='en' OR pn.language_code LIKE 'en-%')
             AND $administrativeNameFilter
           ORDER BY pn.is_colloquial ASC,pn.is_preferred DESC,pn.is_short DESC,
             length(pn.name),pn.name
           LIMIT 1),
          p.default_name
        ) AS localized_name,
        EXISTS(
          SELECT 1 FROM place child
          WHERE child.display_parent_id=p.geoname_id
            AND child.public_level IS NOT NULL
            AND child.presentation_id IS NULL
        ) AS has_children,
        COALESCE(target.geoname_id,p.geoname_id) AS effective_id,
        COALESCE(target.latitude,p.latitude) AS effective_latitude,
        COALESCE(target.longitude,p.longitude) AS effective_longitude,
        COALESCE(target.population,p.population) AS effective_population,
        COALESCE(target.timezone,p.timezone) AS effective_timezone
      FROM place p
      JOIN country c ON c.iso2=p.source_country_iso2
      LEFT JOIN place target ON target.geoname_id=p.selection_target_id
      WHERE $where
      ORDER BY p.public_level,p.default_name,p.population DESC
      ${limit == null ? '' : 'LIMIT $limit'}
      ''',
          variables: [
            Variable.withString(tag),
            Variable.withString(base),
            ...variables,
          ],
        )
        .get();
    return rows.map(_mapPlace).toList(growable: false);
  }

  static GeoPlace _mapPlace(QueryRow row) => GeoPlace(
    geonameId: row.read<int>('geoname_id'),
    level: GeoLevel.fromDatabase(row.read<int>('public_level')),
    featureCode: row.read<String>('feature_code'),
    parentId: row.readNullable<int>('display_parent_id'),
    selectionGeonameId: row.readNullable<int>('selection_target_id'),
    countryIso2: row.read<String>('country_iso2'),
    countryIso3: row.read<String>('source_country_iso3'),
    countryIsoNumeric: row.read<String>('source_country_iso_numeric'),
    sourceCountryIso2: row.read<String>('source_country_iso2'),
    name: row.read<String>('localized_name'),
    latitude: row.read<double>('effective_latitude'),
    longitude: row.read<double>('effective_longitude'),
    population: row.read<int>('effective_population'),
    timezone: row.read<String>('effective_timezone'),
    hasChildren: row.read<bool>('has_children'),
  );

  static String _normalizeQuery(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  static bool _validCoordinates(double latitude, double longitude) =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  static double _distanceKm(
    double latitude,
    double longitude,
    double otherLatitude,
    double otherLongitude,
  ) {
    final latitudeDelta = _radians(otherLatitude - latitude);
    final longitudeDelta = _radians(
      (otherLongitude - longitude + 540) % 360 - 180,
    );
    final latitude1 = _radians(latitude);
    final latitude2 = _radians(otherLatitude);
    final haversine =
        math.pow(math.sin(latitudeDelta / 2), 2) +
        math.cos(latitude1) *
            math.cos(latitude2) *
            math.pow(math.sin(longitudeDelta / 2), 2);
    return 2 *
        _earthRadiusKm *
        math.asin(math.sqrt((haversine as num).toDouble().clamp(0, 1)));
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}
