import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class GeoCoordinate {
  const GeoCoordinate(this.longitude, this.latitude);

  final double longitude;
  final double latitude;
}

class WorldPolygon {
  const WorldPolygon(this.rings);

  final List<List<GeoCoordinate>> rings;
}

class WorldMapGeometry {
  const WorldMapGeometry(this.polygons);

  final List<WorldPolygon> polygons;

  static Future<WorldMapGeometry>? _cached;
  static Future<Float32List>? _cachedGlobeVertices;

  static Future<WorldMapGeometry> load() async {
    try {
      return await (_cached ??= _loadAsset(
        'assets/maps/ne_50m_admin_0_countries.geojson',
      ));
    } catch (_) {
      _cached = null;
      rethrow;
    }
  }

  static Future<Float32List> loadGlobeVertices() async {
    try {
      return await (_cachedGlobeVertices ??= _loadGlobeVertices(
        'assets/maps/ne_10m_admin_0_countries.geojson',
      ));
    } catch (_) {
      _cachedGlobeVertices = null;
      rethrow;
    }
  }

  static Future<WorldMapGeometry> _loadAsset(String path) async {
    final source = await _loadStringWithRetry(path);
    return compute(
      _parseWorldMapGeometry,
      source,
      debugLabel: 'parse-world-map-geometry',
    );
  }

  static Future<Float32List> _loadGlobeVertices(String path) async {
    final source = await _loadStringWithRetry(path);
    return compute(
      _parseGlobeVertices,
      source,
      debugLabel: 'parse-globe-line-vertices',
    );
  }

  static Future<String> _loadStringWithRetry(String path) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    for (var attempt = 0; attempt < 6; attempt++) {
      try {
        return await rootBundle.loadString(path);
      } catch (error, stackTrace) {
        if (!error.toString().contains('Unable to load asset')) rethrow;
        lastError = error;
        lastStackTrace = stackTrace;
        if (attempt < 5) {
          await Future<void>.delayed(
            Duration(milliseconds: 200 * (1 << attempt)),
          );
        }
      }
    }
    Error.throwWithStackTrace(lastError!, lastStackTrace!);
  }
}

// Keep the 4.7 MB GeoJSON decode and object construction away from the UI
// isolate. This is deliberately top-level so Flutter can run it via compute.
WorldMapGeometry _parseWorldMapGeometry(String source) {
  final root = jsonDecode(source) as Map<String, dynamic>;
  final polygons = <WorldPolygon>[];
  for (final feature in root['features'] as List<dynamic>) {
    final geometry =
        (feature as Map<String, dynamic>)['geometry'] as Map<String, dynamic>?;
    if (geometry == null) continue;
    final coordinates = geometry['coordinates'] as List<dynamic>;
    switch (geometry['type']) {
      case 'Polygon':
        polygons.add(WorldPolygon(_parseRings(coordinates)));
      case 'MultiPolygon':
        for (final polygon in coordinates) {
          polygons.add(WorldPolygon(_parseRings(polygon as List<dynamic>)));
        }
    }
  }
  return WorldMapGeometry(polygons);
}

List<List<GeoCoordinate>> _parseRings(List<dynamic> value) {
  return [
    for (final ring in value)
      [
        for (final point in ring as List<dynamic>)
          GeoCoordinate(
            ((point as List<dynamic>)[0] as num).toDouble(),
            (point[1] as num).toDouble(),
          ),
      ],
  ];
}

// Produce the exact GPU line buffer in the worker isolate. Returning one typed
// array avoids copying a 100k-object coordinate graph to the UI isolate and
// avoids creating roughly 200k temporary Vector3 objects on the UI thread.
Float32List _parseGlobeVertices(String source) {
  const radius = 1.0015;
  const polarRatio = 0.99664719;
  const eccentricitySquared = 1 - polarRatio * polarRatio;
  final root = jsonDecode(source) as Map<String, dynamic>;
  final vertices = <double>[];

  void appendPoint(List<dynamic> point) {
    final longitude = (point[0] as num).toDouble() * math.pi / 180;
    final latitude = (point[1] as num).toDouble() * math.pi / 180;
    final sinLatitude = math.sin(latitude);
    final primeVertical =
        1 / math.sqrt(1 - eccentricitySquared * sinLatitude * sinLatitude);
    final horizontal = radius * primeVertical * math.cos(latitude);
    vertices
      ..add(horizontal * math.cos(longitude))
      ..add(radius * primeVertical * (1 - eccentricitySquared) * sinLatitude)
      ..add(-horizontal * math.sin(longitude));
  }

  void appendPolygon(List<dynamic> polygon) {
    for (final dynamic ringValue in polygon) {
      final ring = ringValue as List<dynamic>;
      for (var index = 1; index < ring.length; index++) {
        final previous = ring[index - 1] as List<dynamic>;
        final current = ring[index] as List<dynamic>;
        final previousLongitude = (previous[0] as num).toDouble();
        final currentLongitude = (current[0] as num).toDouble();
        if ((currentLongitude - previousLongitude).abs() > 180) continue;
        appendPoint(previous);
        appendPoint(current);
      }
    }
  }

  for (final dynamic featureValue in root['features'] as List<dynamic>) {
    final feature = featureValue as Map<String, dynamic>;
    final geometry = feature['geometry'] as Map<String, dynamic>?;
    if (geometry == null) continue;
    final coordinates = geometry['coordinates'] as List<dynamic>;
    switch (geometry['type']) {
      case 'Polygon':
        appendPolygon(coordinates);
      case 'MultiPolygon':
        for (final dynamic polygon in coordinates) {
          appendPolygon(polygon as List<dynamic>);
        }
    }
  }

  return Float32List.fromList(vertices);
}
