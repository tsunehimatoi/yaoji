import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ar_observation.dart';
import 'calendar_engine.dart';

class ArDeviceCapabilities {
  const ArDeviceCapabilities({
    required this.platformSupported,
    this.orientationSensorAvailable,
  });

  final bool platformSupported;
  final bool? orientationSensorAvailable;
}

class ArSensorService {
  const ArSensorService();

  static const _events = EventChannel('app.yaoji.mobile/ar_pose');
  static const _methods = MethodChannel('app.yaoji.mobile/ar_camera');

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<ArDeviceCapabilities> capabilities() async {
    if (!isSupported) {
      return const ArDeviceCapabilities(platformSupported: false);
    }
    try {
      final result = await _methods.invokeMapMethod<String, Object?>(
        'capabilities',
      );
      return ArDeviceCapabilities(
        platformSupported: true,
        orientationSensorAvailable:
            result?['orientationSensorAvailable'] as bool?,
      );
    } on PlatformException {
      // Keep AR usable with an older native host. The event stream still
      // reports a precise sensor error if orientation data is unavailable.
      return const ArDeviceCapabilities(platformSupported: true);
    } on MissingPluginException {
      // Keep AR usable with an older native host. The event stream still
      // reports a precise sensor error if orientation data is unavailable.
      return const ArDeviceCapabilities(platformSupported: true);
    }
  }

  Stream<DevicePose> poses(ObserverPlace place, double altitudeMeters) {
    if (!isSupported) return const Stream.empty();
    return _events
        .receiveBroadcastStream({
          'latitude': place.latitude,
          'longitude': place.longitude,
          'altitude': altitudeMeters,
        })
        .map((event) {
          final values = Map<Object?, Object?>.from(event as Map);
          return DevicePose(
            x: (values['x'] as num).toDouble(),
            y: (values['y'] as num).toDouble(),
            z: (values['z'] as num).toDouble(),
            w: (values['w'] as num).toDouble(),
            timestampMicros: (values['timestampMicros'] as num).toInt(),
            headingAccuracy:
                (values['headingAccuracy'] as num?)?.toDouble() ?? -1,
            sensorAccuracy: (values['sensorAccuracy'] as num?)?.toInt() ?? 0,
          );
        });
  }

  Future<CameraProjection> cameraProjection({
    required String cameraName,
    required bool isFrontFacing,
  }) async {
    if (!isSupported) return const CameraProjection();
    try {
      final result = await _methods.invokeMapMethod<String, Object?>(
        'cameraProjection',
        {'cameraName': cameraName, 'isFrontFacing': isFrontFacing},
      );
      if (result == null) return const CameraProjection();
      final horizontal = (result['horizontalFov'] as num?)?.toDouble();
      final vertical = (result['verticalFov'] as num?)?.toDouble();
      if (horizontal == null ||
          vertical == null ||
          horizontal <= 1 ||
          vertical <= 1) {
        return const CameraProjection();
      }
      return CameraProjection(
        horizontalFovDegrees: horizontal,
        verticalFovDegrees: vertical,
        isEstimated: result['estimated'] == true,
        focalLengthMm: (result['focalLengthMm'] as num?)?.toDouble(),
        cameraName: cameraName,
        isFrontFacing: isFrontFacing,
        opticalZoomStops:
            (result['opticalZoomStops'] as List<Object?>?)
                ?.whereType<num>()
                .map((value) => value.toDouble())
                .where((value) => value > 0)
                .toList(growable: false) ??
            const [1],
      );
    } on PlatformException {
      return const CameraProjection();
    }
  }
}
