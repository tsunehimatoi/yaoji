import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';

import 'geography_bundle.dart';

QueryExecutor openGeographyExecutor() {
  return DatabaseConnection.delayed(
    Future(() async {
      final manifest =
          jsonDecode(await rootBundle.loadString(geographyManifestAsset))
              as Map<String, dynamic>;
      final digest = manifest['sha256'] as String;
      final executor = driftDatabase(
        name: 'yaoji_geography_${digest.substring(0, 16)}',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
          initializeDatabase: () async {
            return loadGeographyDatabaseBytes();
          },
        ),
      );
      return DatabaseConnection(executor);
    }),
  );
}
