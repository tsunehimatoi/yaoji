import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String?> persistArPhoto(Uint8List bytes) async {
  final directory = await getTemporaryDirectory();
  final output = File(
    '${directory.path}${Platform.pathSeparator}'
    'riyuedi_ar_${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  await output.writeAsBytes(bytes, flush: true);
  return output.path;
}

Future<void> cleanupArPhotos() async {
  try {
    final directory = await getTemporaryDirectory();
    final cutoff = DateTime.now().subtract(const Duration(days: 1));
    await for (final entity in directory.list()) {
      if (entity is! File ||
          !entity.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('riyuedi_ar_')) {
        continue;
      }
      final modified = await entity.lastModified();
      if (modified.isBefore(cutoff)) await entity.delete();
    }
  } catch (_) {
    // Cache cleanup is best effort and must never block observation.
  }
}
