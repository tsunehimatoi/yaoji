import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

int? jpegExifOrientation(Uint8List bytes) =>
    img.decodeJpgExif(bytes)?.imageIfd.orientation;

Uint8List normalizeJpegForOverlay(Uint8List bytes) {
  final decoded = img.decodeJpg(bytes);
  if (decoded == null) throw const FormatException('无法读取相机 JPEG');
  final normalized = img.bakeOrientation(decoded);
  return img.encodePng(normalized);
}

Uint8List encodeArExifJpeg(Map<String, Object?> input) {
  final values = Map<String, Object?>.from(input);
  final png = values.remove('png')! as Uint8List;
  final originalBytes = values.remove('original')! as Uint8List;
  final composed = img.decodePng(png);
  if (composed == null) throw const FormatException('无法编码 HUD 照片');

  final exif = img.ExifData.from(img.decodeJpgExif(originalBytes));
  final width = values['width']! as int;
  final height = values['height']! as int;
  exif.imageIfd
    ..orientation = 1
    ..imageWidth = width
    ..imageHeight = height
    ..software = '曜迹 5.0.2'
    ..imageDescription = 'AR 日月轨迹观测 · ${values['place']}';
  exif.exifIfd
    ..['PixelXDimension'] = width
    ..['PixelYDimension'] = height
    ..userComment = 'RiyuediAR ${jsonEncode(values)}';
  if (exif.exifIfd['DateTimeOriginal'] == null) {
    final capture = values['captureTime']! as String;
    exif.exifIfd['DateTimeOriginal'] =
        '${capture.substring(0, 4)}:${capture.substring(5, 7)}:'
        '${capture.substring(8, 10)} ${capture.substring(11, 19)}';
  }
  if (exif.exifIfd['LensModel'] == null) {
    exif.exifIfd['LensModel'] =
        '${values['lensDirection']} ${values['lensType']} ${values['cameraName']}';
  }
  exif.gpsIfd
    ..setGpsLocation(
      latitude: values['latitude']! as double,
      longitude: values['longitude']! as double,
    )
    ..gpsDate = (values['captureTime']! as String).substring(0, 10);
  composed.exif = exif;
  return img.encodeJpg(composed, quality: 95);
}
