import 'package:archive/archive.dart';
import 'package:flutter/services.dart';

const geographyDatabaseAsset = 'assets/geography/geography.sqlite3.zip';
const geographyManifestAsset = 'assets/geography/geography.manifest.json';

Future<Uint8List> loadGeographyDatabaseBytes() async {
  final data = await rootBundle.load(geographyDatabaseAsset);
  final archive = ZipDecoder().decodeBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    verify: true,
  );
  final files = archive.files.where((file) => file.isFile).toList();
  if (files.length != 1 || files.single.name != 'geography.sqlite3') {
    throw const FormatException('Invalid geography database bundle');
  }
  final bytes = files.single.readBytes();
  if (bytes == null) {
    throw const FormatException('Empty geography database bundle');
  }
  return bytes;
}
