import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'geography_bundle.dart';

QueryExecutor openGeographyExecutor() {
  return driftDatabase(
    name: 'yaoji_geography',
    native: DriftNativeOptions(
      databasePath: () async {
        final manifest =
            jsonDecode(await rootBundle.loadString(geographyManifestAsset))
                as Map<String, dynamic>;
        final digest = manifest['sha256'] as String;
        final directory = await getApplicationSupportDirectory();
        final target = File(
          '${directory.path}${Platform.pathSeparator}'
          'yaoji_geography_${digest.substring(0, 16)}.sqlite3',
        );
        if (!await target.exists() ||
            await target.length() != manifest['byteLength']) {
          await directory.create(recursive: true);
          final bytes = await loadGeographyDatabaseBytes();
          final temporary = File('${target.path}.tmp');
          await temporary.writeAsBytes(bytes, flush: true);
          final actualDigest = await sha256.bind(temporary.openRead()).first;
          if (actualDigest.toString() != digest) {
            await temporary.delete();
            throw StateError('Bundled geography database checksum mismatch');
          }
          if (await target.exists()) await target.delete();
          await temporary.rename(target.path);
        }
        await for (final entity in directory.list()) {
          if (entity is! File ||
              entity.path == target.path ||
              !entity.uri.pathSegments.last.startsWith('yaoji_geography_') ||
              !entity.path.endsWith('.sqlite3')) {
            continue;
          }
          await entity.delete();
        }
        return target.path;
      },
      setup: (database) {
        database.execute('PRAGMA query_only=ON');
        database.execute('PRAGMA foreign_keys=ON');
      },
    ),
  );
}
