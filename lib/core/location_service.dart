// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';

enum LocationRequestState {
  idle,
  checking,
  located,
  serviceDisabled,
  denied,
  deniedForever,
  unsupported,
  timedOut,
  failed,
}

class LocatedPosition {
  const LocatedPosition({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.altitude,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final double? altitude;
}

class LocationService {
  const LocationService({
    GeolocatorPlatform? locator,
    bool? supported,
    this.maximumCachedAge = const Duration(hours: 6),
    this.maximumCachedAccuracy = 50000,
  }) : _locator = locator,
       _supportedOverride = supported;

  final GeolocatorPlatform? _locator;
  final bool? _supportedOverride;

  /// Cached fixes older than this are ignored instead of silently moving the
  /// observer to a potentially obsolete location.
  final Duration maximumCachedAge;

  /// Very coarse cached fixes are not useful for local sky calculations.
  final double maximumCachedAccuracy;

  bool get isSupported =>
      _supportedOverride ??
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  GeolocatorPlatform get _platform => _locator ?? GeolocatorPlatform.instance;

  Future<LocatedPosition> determinePosition() async {
    if (!isSupported) {
      throw const LocationServiceException(LocationRequestState.unsupported);
    }
    final locator = _platform;

    try {
      if (!await locator.isLocationServiceEnabled()) {
        throw const LocationServiceException(
          LocationRequestState.serviceDisabled,
        );
      }
    } on LocationServiceException {
      rethrow;
    } on LocationServiceDisabledException {
      throw const LocationServiceException(
        LocationRequestState.serviceDisabled,
      );
    } on UnimplementedError {
      // Some web and desktop implementations cannot report service status.
    }

    LocationPermission permission;
    try {
      permission = await locator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await locator.requestPermission();
      }
    } on PermissionDeniedException {
      throw const LocationServiceException(LocationRequestState.denied);
    } on PermissionDefinitionsNotFoundException {
      throw const LocationServiceException(LocationRequestState.failed);
    } on UnimplementedError {
      // A platform without a separate permission API may still be able to
      // request permission as part of getCurrentPosition().
      permission = LocationPermission.unableToDetermine;
    } catch (_) {
      throw const LocationServiceException(LocationRequestState.failed);
    }

    if (permission == LocationPermission.denied) {
      throw const LocationServiceException(LocationRequestState.denied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationServiceException(LocationRequestState.deniedForever);
    }

    Position? lastKnown;
    try {
      lastKnown = await locator.getLastKnownPosition();
    } catch (_) {}

    Object? firstError;
    try {
      final position = await locator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return _toLocatedPosition(position);
    } catch (error) {
      _throwIfTerminal(error);
      firstError = error;
    }

    try {
      final position = await locator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return _toLocatedPosition(position);
    } catch (error) {
      _throwIfTerminal(error);
      if (_isUsableCachedPosition(lastKnown)) {
        return _toLocatedPosition(lastKnown!);
      }
      if (firstError is TimeoutException && error is TimeoutException) {
        throw const LocationServiceException(LocationRequestState.timedOut);
      }
      throw const LocationServiceException(LocationRequestState.failed);
    }
  }

  LocatedPosition _toLocatedPosition(Position position) {
    final latitude = position.latitude;
    final longitude = position.longitude;
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const LocationServiceException(LocationRequestState.failed);
    }
    final accuracy = position.accuracy.isFinite && position.accuracy >= 0
        ? position.accuracy
        : 0.0;
    final hasReliableAltitude =
        position.altitude.isFinite &&
        position.altitudeAccuracy.isFinite &&
        position.altitudeAccuracy > 0;
    return LocatedPosition(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      altitude: hasReliableAltitude ? position.altitude : null,
    );
  }

  bool _isUsableCachedPosition(Position? position) {
    if (position == null) return false;
    final age = DateTime.now().difference(position.timestamp);
    final timestampIsReasonable =
        age <= maximumCachedAge && age >= const Duration(minutes: -5);
    final accuracyIsUsable =
        position.accuracy.isFinite &&
        position.accuracy >= 0 &&
        position.accuracy <= maximumCachedAccuracy;
    if (!timestampIsReasonable || !accuracyIsUsable) return false;
    try {
      _toLocatedPosition(position);
      return true;
    } on LocationServiceException {
      return false;
    }
  }

  void _throwIfTerminal(Object error) {
    if (error is LocationServiceDisabledException) {
      throw const LocationServiceException(
        LocationRequestState.serviceDisabled,
      );
    }
    if (error is PermissionDeniedException) {
      throw const LocationServiceException(LocationRequestState.denied);
    }
    if (error is LocationServiceException &&
        error.state != LocationRequestState.failed &&
        error.state != LocationRequestState.timedOut) {
      throw error;
    }
  }

  Future<bool> openSettings() async {
    if (!isSupported) return false;
    try {
      return await GeolocatorPlatform.instance.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppSettings() async {
    if (!isSupported) return false;
    try {
      return await GeolocatorPlatform.instance.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}

class LocationServiceException implements Exception {
  const LocationServiceException(this.state);

  final LocationRequestState state;

  @override
  String toString() => 'LocationServiceException($state)';
}
