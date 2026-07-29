import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

typedef BarometerEventStreamFactory =
    Stream<BarometerEvent> Function({Duration samplingPeriod});

class EnvironmentalService {
  const EnvironmentalService({
    bool? supported,
    this.eventStream = barometerEventStream,
  }) : _supportedOverride = supported;

  final bool? _supportedOverride;
  final BarometerEventStreamFactory eventStream;

  /// sensors_plus only ships native barometer implementations for Android and
  /// iOS. Calling its method channels on desktop platforms produces a
  /// MissingPluginException even though the Dart API is available.
  bool get isBarometerSupported =>
      _supportedOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  Future<double?> readPressureHpa() async {
    if (!isBarometerSupported) return null;
    try {
      final event = await eventStream(
        samplingPeriod: SensorInterval.normalInterval,
      ).first.timeout(const Duration(seconds: 3));
      final pressure = event.pressure;
      return pressure.isFinite && pressure > 100 && pressure < 1200
          ? pressure
          : null;
    } catch (_) {
      return null;
    }
  }
}
