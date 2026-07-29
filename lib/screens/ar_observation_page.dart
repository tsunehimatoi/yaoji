import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';

import '../core/app_controller.dart';
import '../core/ar_gallery_service.dart';
import '../core/ar_observation.dart';
import '../core/ar_photo_composer.dart';
import '../core/ar_photo_store.dart';
import '../core/ar_sensor_service.dart';
import '../core/calendar_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../ui/app_theme.dart';

enum _ArIssue {
  unsupportedPlatform,
  noRearCamera,
  cameraDenied,
  cameraRestricted,
  cameraFailure,
  sensorUnavailable,
}

typedef _ArHudStatus = ({bool lowAccuracy, TrajectoryHit? hit});

class _ArHudFrame extends ChangeNotifier {
  DevicePose? pose;
  TrajectoryHit? hit;

  void update({required DevicePose nextPose, required TrajectoryHit? nextHit}) {
    pose = nextPose;
    hit = nextHit;
    notifyListeners();
  }

  void clearHit() {
    if (hit == null) return;
    hit = null;
    notifyListeners();
  }
}

class ArObservationPage extends StatefulWidget {
  const ArObservationPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ArObservationPage> createState() => _ArObservationPageState();
}

class _ArObservationPageState extends State<ArObservationPage>
    with WidgetsBindingObserver {
  static const _engine = ArObservationEngine();
  static const _sensors = ArSensorService();

  CameraController? _camera;
  DeviceOrientation _deviceOrientation = DeviceOrientation.portraitUp;
  bool _poseOrientationReady = false;
  List<CameraDescription> _cameras = const [];
  final Map<String, CameraProjection> _cameraProjections = {};
  final Map<String, double> _cameraBaseZooms = {};
  StreamSubscription<DevicePose>? _poseSubscription;
  final _hudFrame = _ArHudFrame();
  final ValueNotifier<_ArHudStatus> _hudStatus = ValueNotifier((
    lowAccuracy: false,
    hit: null,
  ));
  DevicePose? _pose;
  DevicePose? _pendingPose;
  int? _poseFrameCallbackId;
  Duration? _lastHitTestAt;
  CameraProjection _projection = const CameraProjection();
  List<CelestialTrajectory> _trajectories = const [];
  List<TrajectoryMarker> _solarMarkers = const [];
  late AstroDateTime _trajectoryCenter;
  static const Set<CelestialBody> _visibleBodies = {
    CelestialBody.sun,
    CelestialBody.moon,
  };
  TrajectoryHit? _hit;
  Size _viewport = Size.zero;
  _ArIssue? _issue;
  String? _issueDetails;
  bool _loading = true;
  bool _initializing = false;
  bool _capturing = false;
  bool _flashEnabled = false;
  bool _changingFlash = false;
  double _minZoom = 1;
  double _maxZoom = 1;
  double _zoom = 1;
  double _controllerZoom = 1;
  double _cameraBaseZoom = 1;
  double _zoomAtScaleStart = 1;
  bool _zoomDialExpanded = false;
  Timer? _zoomDialTimer;
  Timer? _trajectoryTimer;
  int? _lastZoomHapticStep;
  double _zoomDialRadius = 160;
  int? _zoomPointer;
  double _zoomPointerStartX = 0;
  double _zoomPointerStartZoom = 1;
  bool _zoomPointerMoved = false;
  bool _zoomPointerWasExpanded = false;
  double? _pendingControllerZoom;
  bool _applyingControllerZoom = false;
  bool _appInForeground = true;
  int _cameraSession = 0;
  Future<void> _cameraLifecycleTask = Future<void>.value();
  CameraDescription? _resumeCameraDescription;
  double _resumeDisplayZoom = 1;

  @override
  void initState() {
    super.initState();
    _trajectoryCenter = _observerNow();
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]),
    );
    _trajectoryTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted && _appInForeground) {
        unawaited(_loadTrajectories(manageLoading: false));
      }
    });
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  Future<void> _initialize() async {
    if (_initializing) return;
    _initializing = true;
    if (mounted) {
      setState(() {
        _loading = true;
        _issue = null;
        _issueDetails = null;
      });
    }
    try {
      final capabilities = await _sensors.capabilities();
      if (!mounted) return;
      if (!capabilities.platformSupported) {
        setState(() => _issue = _ArIssue.unsupportedPlatform);
        return;
      }
      if (capabilities.orientationSensorAvailable == false) {
        setState(() => _issue = _ArIssue.sensorUnavailable);
        return;
      }
      unawaited(cleanupArPhotos());
      await _loadTrajectories(manageLoading: false);
      await _initializeCamera();
      if (!mounted || _issue != null) return;
      await _initializeSensors();
    } finally {
      _initializing = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _initializeCamera([
    CameraDescription? preferred,
    double? requestedDisplayZoom,
  ]) async {
    final session = ++_cameraSession;
    try {
      final cameras = await availableCameras();
      if (!mounted || !_appInForeground || session != _cameraSession) return;
      _cameraProjections.clear();
      for (final camera in cameras) {
        _cameraProjections[camera.name] = await _sensors.cameraProjection(
          cameraName: camera.name,
          isFrontFacing: camera.lensDirection == CameraLensDirection.front,
        );
      }
      _cameras = [...cameras]
        ..sort((a, b) {
          final direction = _cameraDirectionOrder(
            a.lensDirection,
          ).compareTo(_cameraDirectionOrder(b.lensDirection));
          if (direction != 0) return direction;
          final lensOrder = _cameraLensOrder(
            a.lensType,
          ).compareTo(_cameraLensOrder(b.lensType));
          if (lensOrder != 0) return lensOrder;
          return (_cameraProjections[b.name]?.horizontalFovDegrees ?? 0)
              .compareTo(_cameraProjections[a.name]?.horizontalFovDegrees ?? 0);
        });
      _calculateCameraBaseZooms();
      final backCameras = _cameras
          .where((item) => item.lensDirection == CameraLensDirection.back)
          .toList();
      if (backCameras.isEmpty) {
        setState(() => _issue = _ArIssue.noRearCamera);
        return;
      }
      final defaultBack = backCameras.reduce((a, b) {
        final aDistance =
            ((_cameraProjections[a.name]?.horizontalFovDegrees ?? 65) - 65)
                .abs();
        final bDistance =
            ((_cameraProjections[b.name]?.horizontalFovDegrees ?? 65) - 65)
                .abs();
        return aDistance <= bDistance ? a : b;
      });
      final validPreferred =
          preferred != null &&
              backCameras.any((camera) => camera.name == preferred.name)
          ? preferred
          : null;
      final description =
          validPreferred ??
          _cameras
              .where(
                (item) =>
                    item.lensDirection == CameraLensDirection.back &&
                    item.lensType == CameraLensType.wide,
              )
              .firstOrNull ??
          defaultBack;
      final oldCamera = _camera;
      _camera = null;
      _pendingControllerZoom = null;
      oldCamera?.removeListener(_handleCameraValueChanged);
      await oldCamera?.dispose();
      final controller = CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);
      if (!mounted || !_appInForeground || session != _cameraSession) {
        await controller.dispose();
        return;
      }
      _camera = controller;
      _deviceOrientation = controller.value.deviceOrientation;
      controller.addListener(_handleCameraValueChanged);
      _projection =
          _cameraProjections[description.name] ??
          await _sensors.cameraProjection(
            cameraName: description.name,
            isFrontFacing:
                description.lensDirection == CameraLensDirection.front,
          );
      _cameraBaseZoom = _cameraBaseZooms[description.name] ?? 1;
      final controllerMin = await controller.getMinZoomLevel();
      final controllerMax = await controller.getMaxZoomLevel();
      _minZoom = _cameraBaseZoom * controllerMin;
      _maxZoom = _cameraBaseZoom * controllerMax;
      _zoom = (requestedDisplayZoom ?? _cameraBaseZoom).clamp(
        _minZoom,
        _maxZoom,
      );
      _controllerZoom = _zoom / _cameraBaseZoom;
      await controller.setZoomLevel(_controllerZoom);
      if (mounted) {
        setState(() {
          _flashEnabled = false;
          _changingFlash = false;
          _issue = null;
          _issueDetails = null;
        });
      }
    } on CameraException catch (error) {
      if (!mounted || !_appInForeground || session != _cameraSession) return;
      setState(() {
        _issue = switch (error.code) {
          'CameraAccessDenied' ||
          'CameraAccessDeniedWithoutPrompt' => _ArIssue.cameraDenied,
          'CameraAccessRestricted' => _ArIssue.cameraRestricted,
          _ => _ArIssue.cameraFailure,
        };
        _issueDetails = error.description ?? error.code;
      });
    } catch (error) {
      if (mounted && _appInForeground && session == _cameraSession) {
        setState(() {
          _issue = _ArIssue.cameraFailure;
          _issueDetails = error.toString();
        });
      }
    }
  }

  void _calculateCameraBaseZooms() {
    _cameraBaseZooms.clear();
    final backs = _cameras
        .where((camera) => camera.lensDirection == CameraLensDirection.back)
        .toList();
    if (backs.isEmpty) return;
    final explicitWide = backs
        .where((camera) => camera.lensType == CameraLensType.wide)
        .toList();
    final referenceCandidates = explicitWide.isEmpty ? backs : explicitWide;
    final reference = referenceCandidates.reduce((a, b) {
      final aDistance =
          ((_cameraProjections[a.name]?.horizontalFovDegrees ?? 65) - 65).abs();
      final bDistance =
          ((_cameraProjections[b.name]?.horizontalFovDegrees ?? 65) - 65).abs();
      return aDistance <= bDistance ? a : b;
    });
    final referenceFov =
        _cameraProjections[reference.name]?.horizontalFovDegrees ?? 65;
    final referenceTangent = math.tan(referenceFov * math.pi / 360);
    for (final camera in _cameras) {
      if (camera.lensDirection != CameraLensDirection.back) {
        _cameraBaseZooms[camera.name] = 1;
        continue;
      }
      final fov =
          _cameraProjections[camera.name]?.horizontalFovDegrees ?? referenceFov;
      final tangent = math.tan(fov * math.pi / 360);
      _cameraBaseZooms[camera.name] = tangent <= 0
          ? 1
          : (referenceTangent / tangent).clamp(0.2, 20);
    }
  }

  void _handleCameraValueChanged() {
    final orientation = _camera?.value.deviceOrientation;
    if (!mounted ||
        _poseOrientationReady ||
        orientation == null ||
        orientation == _deviceOrientation) {
      return;
    }
    setState(() => _deviceOrientation = orientation);
  }

  Future<void> _initializeSensors() async {
    await _poseSubscription?.cancel();
    _poseOrientationReady = false;
    try {
      _poseSubscription = _sensors
          .poses(
            widget.controller.place,
            widget.controller.atmosphere.altitudeMeters,
          )
          .listen(
            _handlePose,
            onError: (_) {
              if (mounted && _pose == null) {
                setState(() => _issue = _ArIssue.sensorUnavailable);
              }
            },
          );
    } catch (_) {
      if (mounted) setState(() => _issue = _ArIssue.sensorUnavailable);
    }
  }

  void _handlePose(DevicePose next) {
    if (!mounted || !next.isValid) return;
    _pendingPose = next;
    _poseFrameCallbackId ??= SchedulerBinding.instance.scheduleFrameCallback(
      _consumePendingPose,
    );
  }

  void _consumePendingPose(Duration frameTime) {
    _poseFrameCallbackId = null;
    if (!mounted) return;
    final next = _pendingPose;
    _pendingPose = null;
    if (next == null) return;
    final previous = _pose;
    final elapsedMicros = previous == null
        ? 30000
        : (next.timestampMicros - previous.timestampMicros).clamp(1000, 100000);
    final smoothing = 1 - math.pow(0.72, elapsedMicros / 30000);
    final smoothed = previous == null
        ? next.normalized()
        : previous.slerp(next, smoothing.toDouble());
    final orientation = deviceOrientationFromPose(
      smoothed,
      fallback: _deviceOrientation,
    );
    _poseOrientationReady = true;
    if (orientation != _deviceOrientation) {
      _deviceOrientation = orientation;
      setState(() {});
    }
    final radius = _hit == null ? 20.0 : 28.0;
    var hit = _hit;
    final lastHitTestAt = _lastHitTestAt;
    if (lastHitTestAt == null ||
        frameTime - lastHitTestAt >= const Duration(milliseconds: 30)) {
      _lastHitTestAt = frameTime;
      hit = _viewport.isEmpty
          ? null
          : _engine.hitTest(
              trajectories: _trajectories,
              pose: smoothed,
              projection: _orientedProjection(_viewport),
              size: _viewport,
              place: widget.controller.place,
              atmosphere: widget.controller.atmosphere,
              visibleBodies: _visibleBodies,
              radius: radius,
            );
      _hit = hit;
      _hudStatus.value = (lowAccuracy: smoothed.isLowAccuracy, hit: hit);
    } else if (_hudStatus.value.lowAccuracy != smoothed.isLowAccuracy) {
      _hudStatus.value = (lowAccuracy: smoothed.isLowAccuracy, hit: hit);
    }
    _pose = smoothed;
    _hudFrame.update(nextPose: smoothed, nextHit: hit);
  }

  CameraProjection _orientedProjection(
    Size targetSize, {
    bool accountForPreviewCrop = true,
    bool forCapture = false,
    bool captureMirrorX = false,
  }) {
    const deviceOrientation = DeviceOrientation.portraitUp;
    final portrait =
        deviceOrientation == DeviceOrientation.portraitUp ||
        deviceOrientation == DeviceOrientation.portraitDown;
    var horizontal = portrait
        ? _projection.verticalFovDegrees
        : _projection.horizontalFovDegrees;
    var vertical = portrait
        ? _projection.horizontalFovDegrees
        : _projection.verticalFovDegrees;
    horizontal =
        2 *
        math.atan(math.tan(horizontal * math.pi / 360) / _controllerZoom) *
        180 /
        math.pi;
    vertical =
        2 *
        math.atan(math.tan(vertical * math.pi / 360) / _controllerZoom) *
        180 /
        math.pi;
    final quarterTurns = switch (deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 1,
      DeviceOrientation.portraitDown => 2,
      DeviceOrientation.landscapeRight => 3,
    };

    final previewSize = _camera?.value.previewSize;
    if (accountForPreviewCrop && previewSize != null && !targetSize.isEmpty) {
      final source = portrait
          ? Size(previewSize.height, previewSize.width)
          : Size(previewSize.width, previewSize.height);
      final scale = math.max(
        targetSize.width / source.width,
        targetSize.height / source.height,
      );
      final horizontalFraction = targetSize.width / (source.width * scale);
      final verticalFraction = targetSize.height / (source.height * scale);
      horizontal =
          2 *
          math.atan(math.tan(horizontal * math.pi / 360) * horizontalFraction) *
          180 /
          math.pi;
      vertical =
          2 *
          math.atan(math.tan(vertical * math.pi / 360) * verticalFraction) *
          180 /
          math.pi;
    }
    return CameraProjection(
      horizontalFovDegrees: horizontal,
      verticalFovDegrees: vertical,
      isEstimated: _projection.isEstimated,
      quarterTurns: quarterTurns,
      isFrontFacing:
          _camera?.description.lensDirection == CameraLensDirection.front,
      mirrorX: forCapture
          ? captureMirrorX
          : _camera?.description.lensDirection == CameraLensDirection.front,
      zoomLevel: _zoom,
      focalLengthMm: _projection.focalLengthMm,
      cameraName: _camera?.description.name,
    );
  }

  Future<void> _switchCamera(
    CameraDescription description, [
    double? requestedDisplayZoom,
  ]) async {
    if (_capturing) return;
    if (_camera?.description == description) {
      if (requestedDisplayZoom != null) {
        await _setZoom(requestedDisplayZoom);
      }
      return;
    }
    _clearHit();
    setState(() {
      _loading = true;
    });
    await _initializeCamera(description, requestedDisplayZoom);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setZoom(double value) async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return;
    final next = value.clamp(_minZoom, _maxZoom);
    if ((next - _zoom).abs() < 0.00001) return;
    _clearHit();
    setState(() {
      _zoom = next;
      _controllerZoom = next / _cameraBaseZoom;
    });
    _pendingControllerZoom = _controllerZoom;
    if (!_applyingControllerZoom) {
      unawaited(_drainControllerZoom());
    }
  }

  Future<void> _drainControllerZoom() async {
    if (_applyingControllerZoom) return;
    _applyingControllerZoom = true;
    try {
      while (_pendingControllerZoom != null) {
        final target = _pendingControllerZoom!;
        _pendingControllerZoom = null;
        final camera = _camera;
        await Future<void>.delayed(const Duration(milliseconds: 16));
        if (camera == null ||
            _camera != camera ||
            !camera.value.isInitialized) {
          continue;
        }
        try {
          await camera.setZoomLevel(target);
        } on CameraException {
          // Camera replacement or lifecycle changes can invalidate an
          // in-flight zoom request. The latest pending value will be retried.
        }
      }
    } finally {
      _applyingControllerZoom = false;
      if (_pendingControllerZoom != null) {
        unawaited(_drainControllerZoom());
      }
    }
  }

  Future<void> _activateZoomPreset(double target) async {
    if (_capturing) return;
    final current = _camera?.description;
    if (current == null || current.lensDirection != CameraLensDirection.back) {
      final back = _bestCameraForZoom(target);
      if (back != null) await _switchCamera(back, target);
      return;
    }
    if (target >= _minZoom && target <= _maxZoom) {
      await _setZoom(target);
      return;
    }
    final best = _bestCameraForZoom(target);
    if (best != null && best != current) {
      await _switchCamera(best, target);
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.l10n.zoom_unavailable} ${_formatZoom(target)}×',
          ),
        ),
      );
    }
  }

  CameraDescription? _bestCameraForZoom(double target) {
    final backs = _cameras
        .where((camera) => camera.lensDirection == CameraLensDirection.back)
        .toList();
    if (backs.isEmpty) return null;
    backs.sort(
      (a, b) => ((_cameraBaseZooms[a.name] ?? 1) - target).abs().compareTo(
        ((_cameraBaseZooms[b.name] ?? 1) - target).abs(),
      ),
    );
    return backs.first;
  }

  List<double> get _opticalStops {
    return normalizeOpticalZoomStops({
      for (final item in _cameras)
        if (item.lensDirection == CameraLensDirection.back)
          _cameraBaseZooms[item.name] ?? 1,
      for (final item in _cameras)
        if (item.lensDirection == CameraLensDirection.back)
          for (final stop
              in _cameraProjections[item.name]?.opticalZoomStops ?? const [1])
            stop * (_cameraBaseZooms[item.name] ?? 1),
      // Some vendors expose an ultra-wide endpoint through the logical
      // camera's zoom range without publishing its physical camera ID.
      if (_camera?.description.lensDirection == CameraLensDirection.back &&
          _minZoom < 0.95)
        _minZoom,
    });
  }

  double get _activeOpticalStop {
    final stops = _opticalStops;
    if (stops.isEmpty) return _cameraBaseZoom;
    return stops.reduce((a, b) {
      final aScore = a <= _zoom ? (_zoom - a) : 100 + (a - _zoom);
      final bScore = b <= _zoom ? (_zoom - b) : 100 + (b - _zoom);
      return aScore <= bScore ? a : b;
    });
  }

  Future<void> _loadTrajectories({bool manageLoading = true}) async {
    if (manageLoading && mounted) setState(() => _loading = true);
    final center = _observerNow();
    final value = _engine.trajectories(
      selected: center,
      place: widget.controller.place,
      atmosphere: widget.controller.atmosphere,
    );
    final markers = _engine.solarMarkers(
      selected: center,
      place: widget.controller.place,
      atmosphere: widget.controller.atmosphere,
    );
    if (!mounted) return;
    _clearHit();
    setState(() {
      _trajectoryCenter = center;
      _trajectories = value;
      _solarMarkers = markers;
      if (manageLoading) _loading = false;
    });
  }

  void _clearHit() {
    _hit = null;
    _hudFrame.clearHit();
    final status = _hudStatus.value;
    if (status.hit != null) {
      _hudStatus.value = (lowAccuracy: status.lowAccuracy, hit: null);
    }
  }

  Future<void> _refreshLocation() async {
    await widget.controller.locate();
    if (!mounted) return;
    await _loadTrajectories();
    await _initializeSensors();
    final message = widget.controller.locationMessage;
    if (message != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.localizeNotice(message))),
      );
    }
  }

  Future<void> _toggleFlash() async {
    final camera = _camera;
    if (camera == null ||
        !camera.value.isInitialized ||
        _capturing ||
        _changingFlash) {
      return;
    }
    final enabled = !_flashEnabled;
    setState(() => _changingFlash = true);
    try {
      await camera.setFlashMode(enabled ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashEnabled = enabled);
    } on CameraException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${context.l10n.camera_error}: ${error.code}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _changingFlash = false);
    }
  }

  Future<void> _capture() async {
    final camera = _camera;
    final pose = _pose;
    if (camera == null ||
        !camera.value.isInitialized ||
        pose == null ||
        _capturing) {
      return;
    }
    final captureSunColor = context.astroTheme.sunColor;
    final captureMoonColor = context.astroTheme.moonColor;
    final captureAccentColor = Theme.of(context).colorScheme.primary;
    final captureL10n = context.l10n;
    setState(() => _capturing = true);
    try {
      final source = await camera.takePicture();
      final originalBytes = await source.readAsBytes();
      final exifOrientation = jpegExifOrientation(originalBytes);
      final captureMirrorX = const {2, 4, 5, 7}.contains(exifOrientation);
      final normalizedBytes = await compute(
        normalizeJpegForOverlay,
        originalBytes,
      );
      final codec = await ui.instantiateImageCodec(normalizedBytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final size = Size(image.width.toDouble(), image.height.toDouble());
      final observerNow = _observerNow();
      final frozenProjection = _orientedProjection(
        size,
        accountForPreviewCrop: false,
        forCapture: true,
        captureMirrorX: captureMirrorX,
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImage(image, Offset.zero, Paint());
      ArHudPainter(
        l10n: captureL10n,
        engine: _engine,
        trajectories: _trajectories,
        solarMarkers: _solarMarkers,
        pose: pose,
        projection: frozenProjection,
        visibleBodies: _visibleBodies,
        hit: _hit,
        lowAccuracy: pose.isLowAccuracy,
        placeName: widget.controller.place.name,
        date: observerNow,
        currentPositions: _positionsAt(observerNow),
        sunColor: captureSunColor,
        moonColor: captureMoonColor,
        accentColor: captureAccentColor,
        captureScale: size.width / _viewport.width.clamp(1, double.infinity),
      ).paint(canvas, size);
      final composed = await recorder.endRecording().toImage(
        image.width,
        image.height,
      );
      final png = await composed.toByteData(format: ui.ImageByteFormat.png);
      final outputBytes = await compute(encodeArExifJpeg, {
        'png': png!.buffer.asUint8List(),
        'original': originalBytes,
        'width': image.width,
        'height': image.height,
        'latitude': widget.controller.place.latitude,
        'longitude': widget.controller.place.longitude,
        'altitude': widget.controller.atmosphere.altitudeMeters,
        'place': widget.controller.place.name,
        'cameraName': camera.description.name,
        'lensDirection': camera.description.lensDirection.name,
        'lensType': camera.description.lensType.name,
        'zoom': _zoom,
        'opticalBaseZoom': _activeOpticalStop,
        'digitalZoom': _zoom / _activeOpticalStop,
        'horizontalFov': frozenProjection.horizontalFovDegrees,
        'verticalFov': frozenProjection.verticalFovDegrees,
        'focalLengthMm': frozenProjection.focalLengthMm,
        'pose': [pose.x, pose.y, pose.z, pose.w],
        'selectedTime': _isoAstro(_trajectoryCenter),
        'captureTime': _isoAstro(observerNow),
        'hit': _hit == null
            ? null
            : {
                'body': _hit!.body.name,
                'time': _isoAstro(_hit!.time),
                'azimuth': _hit!.position.azimuth,
                'altitude': _hit!.position.altitude,
              },
      });
      final outputPath = await persistArPhoto(outputBytes);
      image.dispose();
      composed.dispose();
      codec.dispose();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              ArPhotoPreviewPage(bytes: outputBytes, path: outputPath),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${context.l10n.capture_failed}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appInForeground = true;
      if (_issue == _ArIssue.unsupportedPlatform ||
          _issue == _ArIssue.noRearCamera ||
          _issue == _ArIssue.sensorUnavailable) {
        return;
      }
      final preferred = _resumeCameraDescription;
      final displayZoom = _resumeDisplayZoom;
      _cameraLifecycleTask = _cameraLifecycleTask
          .catchError((Object _) {})
          .then((_) async {
            if (!mounted || !_appInForeground) return;
            setState(() {
              _loading = true;
              _issue = null;
              _issueDetails = null;
            });
            await _initializeCamera(preferred, displayZoom);
            if (mounted && _appInForeground) {
              setState(() => _loading = false);
            }
          });
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _appInForeground = false;
      _cameraSession++;
      final camera = _camera;
      if (camera == null) return;
      _resumeCameraDescription = camera.description;
      _resumeDisplayZoom = _zoom;
      camera.removeListener(_handleCameraValueChanged);
      _camera = null;
      _pendingControllerZoom = null;
      if (mounted) setState(() {});
      _cameraLifecycleTask = _cameraLifecycleTask
          .catchError((Object _) {})
          .then((_) => camera.dispose());
    }
  }

  @override
  void dispose() {
    _appInForeground = false;
    _cameraSession++;
    final poseFrameCallbackId = _poseFrameCallbackId;
    if (poseFrameCallbackId != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(poseFrameCallbackId);
    }
    WidgetsBinding.instance.removeObserver(this);
    _poseSubscription?.cancel();
    _camera?.removeListener(_handleCameraValueChanged);
    _camera?.dispose();
    _zoomDialTimer?.cancel();
    _trajectoryTimer?.cancel();
    _hudFrame.dispose();
    _hudStatus.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cameraReady = _camera?.value.isInitialized == true;
    final contentQuarterTurns = _contentQuarterTurns(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (cameraReady)
            _cameraPreview()
          else
            const ColoredBox(color: Colors.black),
          LayoutBuilder(
            builder: (context, constraints) {
              _viewport = constraints.biggest;
              return CustomPaint(
                painter: _LiveArHudPainter(
                  frame: _hudFrame,
                  l10n: context.l10n,
                  engine: _engine,
                  trajectories: _trajectories,
                  solarMarkers: _solarMarkers,
                  projection: _orientedProjection(_viewport),
                  visibleBodies: _visibleBodies,
                  placeName: widget.controller.place.name,
                  date: _trajectoryCenter,
                  currentPositions: _currentPositions(),
                  sunColor: context.astroTheme.sunColor,
                  moonColor: context.astroTheme.moonColor,
                  accentColor: Theme.of(context).colorScheme.primary,
                ),
              );
            },
          ),
          const _ViewfinderShade(),
          SafeArea(
            left: false,
            right: false,
            bottom: false,
            child: Column(
              children: [
                _topBar(),
                ValueListenableBuilder<_ArHudStatus>(
                  valueListenable: _hudStatus,
                  builder: (context, status, _) => status.lowAccuracy
                      ? const _CalibrationBanner()
                      : const SizedBox.shrink(),
                ),
                if (_projection.isEstimated)
                  _StatusPill(label: context.l10n.camera_fov_estimated),
                const Spacer(),
                const SizedBox(height: 12),
                _bottomControls(),
              ],
            ),
          ),
          _hitInformation(contentQuarterTurns),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: AppColors.sun),
            ),
          if (_issue != null) _errorPanel(),
          if (_capturing)
            ColoredBox(
              color: const Color(0x66000000),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 14),
                    Text(
                      context.l10n.hud_compositing,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _contentQuarterTurns(BuildContext context) {
    return arContentQuarterTurns(
      uiIsPortrait: MediaQuery.orientationOf(context) == Orientation.portrait,
      deviceOrientation: _deviceOrientation,
    );
  }

  Widget _hitInformation(int quarterTurns) {
    final safe = MediaQuery.paddingOf(context);
    final topClearance = safe.top + (_projection.isEstimated ? 102.0 : 72.0);
    final bottomClearance = safe.bottom + (_zoomDialExpanded ? 240.0 : 136.0);
    final landscapeLeft = quarterTurns % 4 == 1;
    final landscapeRight = quarterTurns % 4 == 3;
    final cardWidth = math.min(320.0, MediaQuery.sizeOf(context).width - 24);
    return Positioned(
      left: landscapeLeft ? null : math.max(12, safe.left),
      right: landscapeLeft ? math.max(12, safe.right) : null,
      top: landscapeRight ? null : topClearance,
      bottom: landscapeRight ? bottomClearance : null,
      child: ValueListenableBuilder<_ArHudStatus>(
        valueListenable: _hudStatus,
        builder: (context, status, _) {
          final hit = status.hit;
          if (hit == null) return const SizedBox.shrink();
          final calibrationOffset = status.lowAccuracy ? 34.0 : 0.0;
          return IgnorePointer(
            child: Padding(
              padding: EdgeInsets.only(
                top: landscapeRight ? 0 : calibrationOffset,
                bottom: landscapeRight ? calibrationOffset : 0,
              ),
              child: RotatedBox(
                quarterTurns: quarterTurns,
                child: SizedBox(
                  width: cardWidth,
                  child: _HitCard(hit: hit, now: _observerNow()),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _cameraPreview() {
    final camera = _camera!;
    const orientation = DeviceOrientation.portraitUp;
    final portrait =
        orientation == DeviceOrientation.portraitUp ||
        orientation == DeviceOrientation.portraitDown;
    final preview = camera.value.previewSize!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (_) => _zoomAtScaleStart = _zoom,
      onScaleUpdate: (details) =>
          unawaited(_setZoom(_zoomAtScaleStart * details.scale)),
      onDoubleTap: () => unawaited(_activateZoomPreset(1)),
      child: Center(
        child: SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: portrait ? preview.height : preview.width,
              height: portrait ? preview.width : preview.height,
              child: CameraPreview(camera),
            ),
          ),
        ),
      ),
    );
  }

  Map<CelestialBody, HorizontalPosition> _currentPositions() {
    return _positionsAt(_trajectoryCenter);
  }

  Map<CelestialBody, HorizontalPosition> _positionsAt(AstroDateTime time) {
    return {
      CelestialBody.sun: _engine.calendarEngine.horizontalPosition(
        time,
        widget.controller.place,
        isMoon: false,
        atmosphere: widget.controller.atmosphere,
      ),
      CelestialBody.moon: _engine.calendarEngine.horizontalPosition(
        time,
        widget.controller.place,
        isMoon: true,
        atmosphere: widget.controller.atmosphere,
      ),
    };
  }

  AstroDateTime _observerNow() {
    final utc = AstroDateTime.fromDateTime(DateTime.now().toUtc());
    return utc.add(
      Duration(minutes: (widget.controller.place.timezone * 60).round()),
    );
  }

  Widget _topBar() {
    final date = _trajectoryCenter;
    final safePadding = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        math.max(12, safePadding.left),
        8,
        math.max(12, safePadding.right),
        6,
      ),
      child: _GlassPanel(
        opacity: 0.34,
        themedBorder: false,
        child: Row(
          children: [
            IconButton(
              tooltip: context.l10n.back_tooltip,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.controller.place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${_date(date)}  ${_time(date)}',
                    style: const TextStyle(
                      color: Color(0xBFFFFFFF),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.l10n.refresh_gps,
              onPressed: widget.controller.locationState.name == 'checking'
                  ? null
                  : _refreshLocation,
              icon: const Icon(Icons.my_location_rounded, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomControls() {
    final safePadding = MediaQuery.paddingOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    final zoomControl = _zoomControl(accent);
    final contentQuarterTurns = _contentQuarterTurns(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_zoomDialExpanded)
          zoomControl
        else
          Padding(
            padding: EdgeInsets.only(
              left: math.max(12, safePadding.left),
              right: math.max(12, safePadding.right),
            ),
            child: zoomControl,
          ),
        if (!_zoomDialExpanded) const SizedBox(height: 8),
        _BottomPanel(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              math.max(12, safePadding.left),
              10,
              math.max(12, safePadding.right),
              math.max(12, safePadding.bottom),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Align(
                    child: Tooltip(
                      message: _flashEnabled
                          ? context.l10n.camera_torch_off
                          : context.l10n.camera_torch_on,
                      child: IconButton(
                        onPressed:
                            _camera?.value.isInitialized == true &&
                                !_capturing &&
                                !_changingFlash
                            ? () => unawaited(_toggleFlash())
                            : null,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: _flashEnabled
                              ? accent.withValues(alpha: 0.18)
                              : Colors.white.withValues(alpha: 0.06),
                          foregroundColor: _flashEnabled
                              ? accent
                              : Colors.white70,
                          disabledForegroundColor: Colors.white24,
                          side: BorderSide(
                            color: _flashEnabled
                                ? accent.withValues(alpha: 0.65)
                                : Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        icon: AnimatedRotation(
                          turns: contentQuarterTurns / 4,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            _flashEnabled
                                ? Icons.flashlight_on_rounded
                                : Icons.flashlight_off_rounded,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: _ShutterButton(onPressed: _capture, accent: accent),
                ),
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _zoomControl(Color accent) {
    final availableWidth = math.max(1.0, MediaQuery.sizeOf(context).width);
    _zoomDialRadius = zoomDialRadius(width: availableWidth, height: 148);
    final canZoom =
        _camera?.description.lensDirection == CameraLensDirection.back &&
        _maxZoom > _minZoom;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: canZoom ? _beginZoomPointer : null,
      onPointerMove: canZoom ? _moveZoomPointer : null,
      onPointerUp: canZoom ? _endZoomPointer : null,
      onPointerCancel: canZoom ? _cancelZoomPointer : null,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        reverseDuration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SizeTransition(
            sizeFactor: animation,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        ),
        child: _zoomDialExpanded
            ? SizedBox(
                key: const ValueKey('zoom-dial'),
                height: 148,
                width: double.infinity,
                child: CustomPaint(
                  painter: _ZoomDialPainter(
                    minZoom: _minZoom,
                    maxZoom: _maxZoom,
                    zoom: _zoom,
                    opticalStops: _opticalStops,
                    accent: accent,
                    opticalLabel: context.l10n.optical_zoom,
                  ),
                ),
              )
            : KeyedSubtree(
                key: const ValueKey('lens-capsule'),
                child: _lensCapsule(accent),
              ),
      ),
    );
  }

  Widget _lensCapsule(Color accent) {
    final fronts = _cameras
        .where((camera) => camera.lensDirection == CameraLensDirection.front)
        .toList();
    return Container(
      height: 46,
      constraints: const BoxConstraints(maxWidth: 330),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x4D000000),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < fronts.length; index++)
              _capsuleItem(
                label: fronts.length == 1
                    ? context.l10n.front_camera
                    : '${context.l10n.front_camera} ${index + 1}',
                icon: Icons.cameraswitch_rounded,
                selected: _camera?.description == fronts[index],
                accent: accent,
                onTap: () => _switchCamera(fronts[index]),
              ),
            if (fronts.isNotEmpty && _opticalStops.isNotEmpty)
              Container(
                width: 1,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: Colors.white24,
              ),
            for (final stop in _opticalStops)
              _capsuleItem(
                label: '${_formatZoom(stop)}×',
                selected:
                    _camera?.description.lensDirection ==
                        CameraLensDirection.back &&
                    (_zoom - stop).abs() < 0.08,
                accent: accent,
                onTap: () => _activateZoomPreset(stop),
              ),
            if (_camera?.description.lensDirection ==
                    CameraLensDirection.back &&
                !_opticalStops.any((stop) => (_zoom - stop).abs() < 0.08))
              _capsuleItem(
                label: '${_formatZoom(_zoom)}×',
                selected: true,
                accent: accent,
                onTap: _beginZoomDial,
              ),
            if (_camera?.description.lensDirection == CameraLensDirection.back)
              _capsuleItem(
                label: 'n×',
                selected: false,
                accent: accent,
                onTap: _beginZoomDial,
              ),
          ],
        ),
      ),
    );
  }

  Widget _capsuleItem({
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(19),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(horizontal: icon == null ? 13 : 10),
        height: 36,
        decoration: BoxDecoration(
          color: selected ? const Color(0x99191A1D) : null,
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              _rotatingContent(
                Icon(icon, size: 15, color: selected ? accent : Colors.white70),
              ),
              const SizedBox(width: 5),
            ],
            _rotatingContent(
              Text(
                label,
                style: TextStyle(
                  color: selected ? accent : Colors.white,
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rotatingContent(Widget child) {
    return AnimatedRotation(
      turns: _contentQuarterTurns(context) / 4,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: child,
    );
  }

  void _beginZoomDial() {
    if (_camera?.description.lensDirection != CameraLensDirection.back ||
        _maxZoom <= _minZoom) {
      return;
    }
    _zoomDialTimer?.cancel();
    _lastZoomHapticStep = _nearestZoomTickIndex(_zoom);
    if (!_zoomDialExpanded) {
      setState(() => _zoomDialExpanded = true);
    }
  }

  void _beginZoomPointer(PointerDownEvent event) {
    if (_zoomPointer != null) return;
    _zoomPointer = event.pointer;
    _zoomPointerStartX = event.localPosition.dx;
    _zoomPointerStartZoom = _zoom;
    _zoomPointerMoved = false;
    _zoomPointerWasExpanded = _zoomDialExpanded;
    _zoomDialTimer?.cancel();
  }

  void _moveZoomPointer(PointerMoveEvent event) {
    if (_zoomPointer != event.pointer) return;
    final horizontalDelta = event.localPosition.dx - _zoomPointerStartX;
    if (horizontalDelta == 0) return;
    if (!_zoomPointerMoved) {
      _zoomPointerMoved = true;
      _beginZoomDial();
    }
    final nextZoom = zoomFromDialDrag(
      minZoom: _minZoom,
      maxZoom: _maxZoom,
      startZoom: _zoomPointerStartZoom,
      horizontalDelta: horizontalDelta,
      radius: _zoomDialRadius,
    );
    final hapticStep = _nearestZoomTickIndex(nextZoom);
    if (hapticStep != _lastZoomHapticStep) {
      _lastZoomHapticStep = hapticStep;
      unawaited(HapticFeedback.selectionClick());
    }
    unawaited(_setZoom(nextZoom));
  }

  void _endZoomPointer(PointerUpEvent event) {
    if (_zoomPointer != event.pointer) return;
    final moved = _zoomPointerMoved;
    final wasExpanded = _zoomPointerWasExpanded;
    _clearZoomPointer();
    if (moved) {
      _scheduleZoomDialCollapse();
    } else if (wasExpanded && mounted) {
      setState(() => _zoomDialExpanded = false);
    }
  }

  void _cancelZoomPointer(PointerCancelEvent event) {
    if (_zoomPointer != event.pointer) return;
    final moved = _zoomPointerMoved;
    _clearZoomPointer();
    if (moved) _scheduleZoomDialCollapse();
  }

  void _clearZoomPointer() {
    _zoomPointer = null;
    _zoomPointerMoved = false;
    _zoomPointerWasExpanded = false;
  }

  int? _nearestZoomTickIndex(double value) {
    final ticks = buildZoomDialTicks(
      minZoom: _minZoom,
      maxZoom: _maxZoom,
      opticalStops: _opticalStops,
    );
    if (ticks.isEmpty) return null;
    final target = math.log(value);
    var bestIndex = 0;
    var bestDistance = double.infinity;
    for (var index = 0; index < ticks.length; index++) {
      final distance = (math.log(ticks[index].value) - target).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = index;
      }
    }
    return bestIndex;
  }

  void _scheduleZoomDialCollapse() {
    _zoomDialTimer?.cancel();
    _zoomDialTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _zoomDialExpanded = false);
    });
  }

  String _issueTitle(GeneratedAppLocalizations l10n, _ArIssue issue) =>
      switch (issue) {
        _ArIssue.unsupportedPlatform => l10n.ar_platform_unsupported_title,
        _ArIssue.noRearCamera ||
        _ArIssue.sensorUnavailable => l10n.ar_device_unsupported_title,
        _ArIssue.cameraDenied => l10n.camera_denied_title,
        _ArIssue.cameraRestricted => l10n.camera_restricted_title,
        _ArIssue.cameraFailure => l10n.camera_error,
      };

  String _issueMessage(GeneratedAppLocalizations l10n, _ArIssue issue) =>
      switch (issue) {
        _ArIssue.unsupportedPlatform => l10n.ar_platform_unsupported_detail,
        _ArIssue.noRearCamera => l10n.ar_no_rear_camera,
        _ArIssue.sensorUnavailable => l10n.attitude_unavailable,
        _ArIssue.cameraDenied => l10n.camera_denied,
        _ArIssue.cameraRestricted => l10n.camera_restricted,
        _ArIssue.cameraFailure =>
          _issueDetails == null
              ? l10n.ar_camera_retry_detail
              : '${l10n.ar_camera_retry_detail}\n$_issueDetails',
      };

  Widget _errorPanel() {
    final issue = _issue!;
    final l10n = context.l10n;
    final canRetry =
        issue == _ArIssue.cameraDenied || issue == _ArIssue.cameraFailure;
    final canOpenSettings = issue == _ArIssue.cameraDenied;
    final icon = switch (issue) {
      _ArIssue.unsupportedPlatform => Icons.phone_android_rounded,
      _ArIssue.noRearCamera => Icons.no_photography_rounded,
      _ArIssue.sensorUnavailable => Icons.sensors_off_rounded,
      _ => Icons.camera_alt_outlined,
    };
    return ColoredBox(
      color: const Color(0xE6000000),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: _GlassPanel(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: AppColors.warning, size: 48),
                      const SizedBox(height: 14),
                      Text(
                        _issueTitle(l10n, issue),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _issueMessage(l10n, issue),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xCCFFFFFF),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.arrow_back_rounded),
                            label: Text(l10n.back_tooltip),
                          ),
                          if (canOpenSettings)
                            FilledButton.icon(
                              onPressed: () => unawaited(
                                GeolocatorPlatform.instance.openAppSettings(),
                              ),
                              icon: const Icon(Icons.settings_rounded),
                              label: Text(l10n.system_settings),
                            ),
                          if (canRetry)
                            FilledButton.tonalIcon(
                              onPressed: _initializing
                                  ? null
                                  : () => unawaited(_initialize()),
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(l10n.retry),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveArHudPainter extends CustomPainter {
  _LiveArHudPainter({
    required this.frame,
    required this.l10n,
    required this.engine,
    required this.trajectories,
    required this.solarMarkers,
    required this.projection,
    required this.visibleBodies,
    required this.placeName,
    required this.date,
    required this.currentPositions,
    required this.sunColor,
    required this.moonColor,
    required this.accentColor,
  }) : super(repaint: frame);

  final _ArHudFrame frame;
  final GeneratedAppLocalizations l10n;
  final ArObservationEngine engine;
  final List<CelestialTrajectory> trajectories;
  final List<TrajectoryMarker> solarMarkers;
  final CameraProjection projection;
  final Set<CelestialBody> visibleBodies;
  final String placeName;
  final AstroDateTime date;
  final Map<CelestialBody, HorizontalPosition> currentPositions;
  final Color sunColor;
  final Color moonColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = frame.pose;
    if (pose == null) return;
    ArHudPainter(
      l10n: l10n,
      engine: engine,
      trajectories: trajectories,
      solarMarkers: solarMarkers,
      pose: pose,
      projection: projection,
      visibleBodies: visibleBodies,
      hit: frame.hit,
      lowAccuracy: pose.isLowAccuracy,
      placeName: placeName,
      date: date,
      currentPositions: currentPositions,
      sunColor: sunColor,
      moonColor: moonColor,
      accentColor: accentColor,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_LiveArHudPainter oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.l10n != l10n ||
      oldDelegate.trajectories != trajectories ||
      oldDelegate.solarMarkers != solarMarkers ||
      oldDelegate.projection != projection ||
      oldDelegate.visibleBodies != visibleBodies ||
      oldDelegate.placeName != placeName ||
      oldDelegate.date != date ||
      oldDelegate.currentPositions != currentPositions ||
      oldDelegate.sunColor != sunColor ||
      oldDelegate.moonColor != moonColor ||
      oldDelegate.accentColor != accentColor;
}

class ArHudPainter extends CustomPainter {
  ArHudPainter({
    required this.l10n,
    required this.engine,
    required this.trajectories,
    required this.solarMarkers,
    required this.pose,
    required this.projection,
    required this.visibleBodies,
    required this.hit,
    required this.lowAccuracy,
    required this.placeName,
    required this.date,
    required this.currentPositions,
    this.sunColor = AppColors.sun,
    this.moonColor = AppColors.moon,
    this.accentColor = AppColors.teal,
    this.captureScale = 1,
  });

  final GeneratedAppLocalizations l10n;
  final ArObservationEngine engine;
  final List<CelestialTrajectory> trajectories;
  final List<TrajectoryMarker> solarMarkers;
  final DevicePose pose;
  final CameraProjection projection;
  final Set<CelestialBody> visibleBodies;
  final TrajectoryHit? hit;
  final bool lowAccuracy;
  final String placeName;
  final AstroDateTime date;
  final Map<CelestialBody, HorizontalPosition> currentPositions;
  final Color sunColor;
  final Color moonColor;
  final Color accentColor;
  final double captureScale;

  @override
  void paint(Canvas canvas, Size size) {
    final lineWidth = 2.0 * captureScale.clamp(1, 4);
    for (final trajectory in trajectories) {
      if (!visibleBodies.contains(trajectory.body)) continue;
      final color = trajectory.body == CelestialBody.sun ? sunColor : moonColor;
      final abovePath = Path();
      final belowPath = Path();
      var aboveActive = false;
      var belowActive = false;
      Offset? firstVisible;
      Offset? lastVisible;
      final projectedPoints = [
        for (final point in trajectory.points)
          engine.project(
            position: point.position,
            pose: pose,
            projection: projection,
            size: size,
          ),
      ];
      bool usable(Offset? point) =>
          point != null &&
          point.dx >= -size.width &&
          point.dx <= size.width * 2 &&
          point.dy >= -size.height &&
          point.dy <= size.height * 2;
      final horizonAltitude = trajectory.body == CelestialBody.sun
          ? -50 / 60
          : 0.0;
      for (var index = 1; index < trajectory.points.length; index++) {
        final previous = trajectory.points[index - 1];
        final current = trajectory.points[index];
        final a = projectedPoints[index - 1];
        final b = projectedPoints[index];
        if (!usable(a) || !usable(b)) {
          aboveActive = false;
          belowActive = false;
          continue;
        }
        firstVisible ??= a;
        lastVisible = b;
        final previousAbove = previous.position.altitude >= horizonAltitude;
        final currentAbove = current.position.altitude >= horizonAltitude;
        if (previousAbove == currentAbove) {
          final path = currentAbove ? abovePath : belowPath;
          final active = currentAbove ? aboveActive : belowActive;
          if (!active) path.moveTo(a!.dx, a.dy);
          path.lineTo(b!.dx, b.dy);
          if (currentAbove) {
            aboveActive = true;
            belowActive = false;
          } else {
            belowActive = true;
            aboveActive = false;
          }
          continue;
        }
        final fraction =
            ((horizonAltitude - previous.position.altitude) /
                    (current.position.altitude - previous.position.altitude))
                .clamp(0.0, 1.0);
        final crossing = Offset.lerp(a, b, fraction)!;
        if (previousAbove) {
          if (!aboveActive) abovePath.moveTo(a!.dx, a.dy);
          abovePath.lineTo(crossing.dx, crossing.dy);
          belowPath
            ..moveTo(crossing.dx, crossing.dy)
            ..lineTo(b!.dx, b.dy);
          aboveActive = false;
          belowActive = true;
        } else {
          if (!belowActive) belowPath.moveTo(a!.dx, a.dy);
          belowPath.lineTo(crossing.dx, crossing.dy);
          abovePath
            ..moveTo(crossing.dx, crossing.dy)
            ..lineTo(b!.dx, b.dy);
          belowActive = false;
          aboveActive = true;
        }
      }
      canvas.drawPath(
        belowPath,
        Paint()
          ..color = color.withValues(alpha: lowAccuracy ? 0.16 : 0.32)
          ..strokeWidth = lineWidth * 0.85
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      canvas.drawPath(
        abovePath,
        Paint()
          ..color = color.withValues(alpha: lowAccuracy ? 0.42 : 0.9)
          ..strokeWidth = lineWidth * 3
          ..style = PaintingStyle.stroke
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, lineWidth * 4),
      );
      canvas.drawPath(
        abovePath,
        Paint()
          ..color = color.withValues(alpha: lowAccuracy ? 0.55 : 1)
          ..strokeWidth = lineWidth
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      if (firstVisible != null) {
        _dot(canvas, firstVisible, color, lineWidth);
      }
      if (lastVisible != null) _dot(canvas, lastVisible, color, lineWidth);

      for (var index = 1; index < trajectory.points.length - 1; index++) {
        final point = trajectory.points[index];
        if (point.time.minute != 0) continue;
        final center = engine.project(
          position: point.position,
          pose: pose,
          projection: projection,
          size: size,
        );
        final before = engine.project(
          position: trajectory.points[index - 1].position,
          pose: pose,
          projection: projection,
          size: size,
        );
        final after = engine.project(
          position: trajectory.points[index + 1].position,
          pose: pose,
          projection: projection,
          size: size,
        );
        if (center == null ||
            before == null ||
            after == null ||
            center.dx < -20 ||
            center.dx > size.width + 20 ||
            center.dy < -20 ||
            center.dy > size.height + 20) {
          continue;
        }
        final tangent = after - before;
        if (tangent.distanceSquared < 0.01) continue;
        final normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
        final tickLength = 6.0 * captureScale.clamp(1, 3);
        final pale = point.position.altitude < 0;
        final tickColor = color.withValues(alpha: pale ? 0.42 : 0.95);
        canvas.drawLine(
          center - normal * tickLength,
          center + normal * tickLength,
          Paint()
            ..color = tickColor
            ..strokeWidth = 1.2 * captureScale.clamp(1, 3),
        );
        final annotation = _annotationLayout(
          point.position,
          size,
          center: center,
          before: before,
          after: after,
        );
        final nearSolarEvent =
            trajectory.body == CelestialBody.sun &&
            solarMarkers.any(
              (marker) =>
                  marker.time.difference(point.time).inSeconds.abs() <= 5 * 60,
            );
        final labelDirection = nearSolarEvent
            ? -annotation.outward
            : annotation.outward;
        _smallLabel(
          canvas,
          center + labelDirection * (tickLength + captureScale.clamp(1, 3)),
          point.time.hour == 0
              ? '${l10n.formatMonthDay(point.time)}  00:00'
              : '${point.time.hour.toString().padLeft(2, '0')}:00',
          tickColor,
          angle: annotation.angle,
          outward: labelDirection,
        );
      }

      if (trajectory.body == CelestialBody.sun) {
        _drawSolarMarkers(canvas, size, trajectory, projectedPoints, color);
      }

      final current = currentPositions[trajectory.body];
      if (current != null) {
        final marker = engine.project(
          position: current,
          pose: pose,
          projection: projection,
          size: size,
        );
        if (marker != null &&
            marker.dx >= 0 &&
            marker.dx <= size.width &&
            marker.dy >= 0 &&
            marker.dy <= size.height) {
          _drawCelestialBody(canvas, size, marker, trajectory.body, date);
        }
      }
    }

    final selectedHit = hit;
    if (selectedHit != null) {
      final selectedPoint = engine.project(
        position: selectedHit.position,
        pose: pose,
        projection: projection,
        size: size,
      );
      if (selectedPoint != null) {
        _drawCelestialBody(
          canvas,
          size,
          selectedPoint,
          selectedHit.body,
          selectedHit.time,
          selected: true,
        );
      }
    }

    final center = size.center(Offset.zero);
    final crosshairScale = captureScale.clamp(1, 3).toDouble();
    final extent = 18.0 * crosshairScale;
    final gap = 4.5 * crosshairScale;
    final crosshair = Paint()
      ..color = hit == null ? Colors.white : accentColor
      ..strokeWidth = 1.5 * crosshairScale
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      center.translate(-extent, 0),
      center.translate(-gap, 0),
      crosshair,
    );
    canvas.drawLine(
      center.translate(gap, 0),
      center.translate(extent, 0),
      crosshair,
    );
    canvas.drawLine(
      center.translate(0, -extent),
      center.translate(0, -gap),
      crosshair,
    );
    canvas.drawLine(
      center.translate(0, gap),
      center.translate(0, extent),
      crosshair,
    );

    if (captureScale > 1) {
      _captureLabel(canvas, size);
    }
  }

  void _drawCelestialBody(
    Canvas canvas,
    Size size,
    Offset center,
    CelestialBody body,
    AstroDateTime time, {
    bool selected = false,
  }) {
    final angularDiameter = body == CelestialBody.sun ? 0.533 : 0.518;
    final radius = projection.angularRadiusPixels(size, angularDiameter);
    final visibleRadius = math.max(radius, 12.0 * captureScale.clamp(1, 3));
    final opacity = selected ? 0.82 : 0.68;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (body == CelestialBody.sun) {
      canvas.drawCircle(
        center,
        visibleRadius * 3.2,
        Paint()
          ..color = const Color(0xFFFFB22E).withValues(alpha: 0.16 * opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, visibleRadius * 1.9),
      );
      canvas.drawCircle(
        center,
        visibleRadius,
        Paint()
          ..shader = ui.Gradient.radial(
            center.translate(-visibleRadius * 0.22, -visibleRadius * 0.22),
            visibleRadius * 1.35,
            [
              Colors.white.withValues(alpha: opacity),
              const Color(0xFFFFE082).withValues(alpha: opacity),
              const Color(0xFFFF9800).withValues(alpha: opacity * 0.82),
            ],
            const [0, 0.48, 1],
          ),
      );
    } else {
      canvas.drawCircle(
        center,
        visibleRadius * 1.7,
        Paint()
          ..color = const Color(0xFFBFD7FF).withValues(alpha: 0.1 * opacity)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            visibleRadius * 0.75,
          ),
      );
      canvas.drawCircle(
        center,
        visibleRadius,
        Paint()
          ..color = const Color(0xFF1D2635).withValues(alpha: opacity * 0.72),
      );
      final phase = engine.moonState(time).angle;
      final waxing = phase <= math.pi;
      final phaseCos = math.cos(phase);
      final path = Path();
      const samples = 48;
      for (var index = 0; index <= samples; index++) {
        final y = -visibleRadius + 2 * visibleRadius * index / samples;
        final edge = math.sqrt(
          math.max(0, visibleRadius * visibleRadius - y * y),
        );
        final x = waxing ? edge : -edge;
        if (index == 0) {
          path.moveTo(center.dx + x, center.dy + y);
        } else {
          path.lineTo(center.dx + x, center.dy + y);
        }
      }
      for (var index = samples; index >= 0; index--) {
        final y = -visibleRadius + 2 * visibleRadius * index / samples;
        final edge = math.sqrt(
          math.max(0, visibleRadius * visibleRadius - y * y),
        );
        final terminator = waxing ? phaseCos * edge : -phaseCos * edge;
        path.lineTo(center.dx + terminator, center.dy + y);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            center.translate(-visibleRadius, -visibleRadius),
            center.translate(visibleRadius, visibleRadius),
            [
              const Color(0xFFD5DEEB).withValues(alpha: opacity * 0.72),
              const Color(0xFFF5F7FA).withValues(alpha: opacity),
            ],
          ),
      );
      canvas.drawCircle(
        center.translate(-visibleRadius * 0.16, visibleRadius * 0.18),
        visibleRadius * 0.1,
        Paint()
          ..color = const Color(0xFF7F8998).withValues(alpha: opacity * 0.3),
      );
    }
    canvas.restore();
  }

  void _drawSolarMarkers(
    Canvas canvas,
    Size size,
    CelestialTrajectory trajectory,
    List<Offset?> projectedPoints,
    Color color,
  ) {
    for (final marker in solarMarkers) {
      final center = engine.project(
        position: marker.position,
        pose: pose,
        projection: projection,
        size: size,
      );
      if (center == null ||
          center.dx < -20 ||
          center.dx > size.width + 20 ||
          center.dy < -20 ||
          center.dy > size.height + 20) {
        continue;
      }
      var nearest = 0;
      var nearestSeconds = 1 << 30;
      for (var index = 0; index < trajectory.points.length; index++) {
        final seconds = trajectory.points[index].time
            .difference(marker.time)
            .inSeconds
            .abs();
        if (seconds < nearestSeconds) {
          nearestSeconds = seconds;
          nearest = index;
        }
      }
      final before = projectedPoints[math.max(0, nearest - 1)];
      final after =
          projectedPoints[math.min(projectedPoints.length - 1, nearest + 1)];
      final scale = captureScale.clamp(1, 3).toDouble();
      canvas.drawCircle(
        center,
        3.6 * scale,
        Paint()
          ..color = color.withValues(alpha: 0.9)
          ..style = PaintingStyle.fill,
      );
      final anotherDay =
          marker.time.year != date.year ||
          marker.time.month != date.month ||
          marker.time.day != date.day;
      final dayPrefix = anotherDay
          ? '${marker.time.month}/${marker.time.day} '
          : '';
      final annotation = _annotationLayout(
        marker.position,
        size,
        center: center,
        before: before,
        after: after,
      );
      _smallLabel(
        canvas,
        center + annotation.outward * (4.6 * scale),
        '$dayPrefix${l10n.translateSolarEvent(marker.label)} ${_time(marker.time)}',
        color.withValues(alpha: 0.9),
        angle: annotation.angle,
        outward: annotation.outward,
      );
    }
  }

  void _dot(Canvas canvas, Offset point, Color color, double width) {
    canvas.drawCircle(
      point,
      width * 2.4,
      Paint()..color = color.withValues(alpha: 0.9),
    );
  }

  ({double angle, Offset outward}) _annotationLayout(
    HorizontalPosition position,
    Size size, {
    required Offset center,
    required Offset? before,
    required Offset? after,
  }) {
    Offset? trajectoryTangent;
    var outward = center - size.center(Offset.zero);
    if (before != null && after != null) {
      trajectoryTangent = after - before;
      final incoming = center - before;
      final outgoing = after - center;
      if (incoming.distanceSquared > 0.01 && outgoing.distanceSquared > 0.01) {
        final curvature =
            outgoing / outgoing.distance - incoming / incoming.distance;
        if (curvature.distanceSquared > 0.00001) {
          outward = -curvature / curvature.distance;
        }
      }
    }
    if (outward.distanceSquared < 0.00001) {
      final tangent = trajectoryTangent;
      if (tangent != null && tangent.distanceSquared > 0.01) {
        outward = Offset(-tangent.dy, tangent.dx) / tangent.distance;
      } else {
        outward = const Offset(0, -1);
      }
    } else {
      outward = outward / outward.distance;
    }

    const azimuthDelta = 0.2;
    final horizonBefore = engine.project(
      position: HorizontalPosition(
        altitude: position.altitude,
        azimuth: position.azimuth - azimuthDelta,
      ),
      pose: pose,
      projection: projection,
      size: size,
    );
    final horizonAfter = engine.project(
      position: HorizontalPosition(
        altitude: position.altitude,
        azimuth: position.azimuth + azimuthDelta,
      ),
      pose: pose,
      projection: projection,
      size: size,
    );
    var horizonAngle = 0.0;
    if (horizonBefore != null && horizonAfter != null) {
      final horizonTangent = horizonAfter - horizonBefore;
      if (horizonTangent.distanceSquared > 0.01) {
        horizonAngle = math.atan2(horizonTangent.dy, horizonTangent.dx);
      }
    }
    final lineAngle =
        trajectoryTangent == null || trajectoryTangent.distanceSquared < 0.01
        ? readableLineAngle(horizonAngle)
        : horizonAnnotationAngle(
            horizonAngle: horizonAngle,
            trajectoryAngle: math.atan2(
              trajectoryTangent.dy,
              trajectoryTangent.dx,
            ),
          );
    return (
      angle: orientLineAngleForReading(
        lineAngle: lineAngle,
        readingAngle: deviceReadingAngleFromPose(pose),
      ),
      outward: outward,
    );
  }

  void _smallLabel(
    Canvas canvas,
    Offset point,
    String text,
    Color color, {
    required double angle,
    required Offset outward,
  }) {
    final scale = captureScale.clamp(1, 3).toDouble();
    final paragraph =
        (ui.ParagraphBuilder(
                ui.ParagraphStyle(
                  textDirection: TextDirection.ltr,
                  fontSize: 10 * scale,
                ),
              )
              ..pushStyle(ui.TextStyle(color: color))
              ..addText(text))
            .build();
    final maximumWidth = 90 * scale;
    paragraph.layout(ui.ParagraphConstraints(width: maximumWidth));
    final actualWidth = paragraph.maxIntrinsicWidth
        .clamp(1, maximumWidth)
        .toDouble();
    if (actualWidth < maximumWidth) {
      paragraph.layout(ui.ParagraphConstraints(width: actualWidth));
    }
    final topLeft = annotationTopLeftFromAnchor(
      width: paragraph.width,
      height: paragraph.height,
      angle: angle,
      outward: outward,
    );
    canvas
      ..save()
      ..translate(point.dx, point.dy)
      ..rotate(angle)
      ..drawParagraph(paragraph, topLeft)
      ..restore();
  }

  void _captureLabel(Canvas canvas, Size size) {
    final scale = captureScale.clamp(1, 4).toDouble();
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textDirection: TextDirection.ltr,
              fontSize: 13 * scale,
              maxLines: 4,
            ),
          )
          ..pushStyle(
            ui.TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          )
          ..addText(
            '$placeName · ${l10n.app_title}\n'
            '${l10n.formatDate(date)} ${_time(date)} · ${l10n.ar_trajectory}'
            '${hit == null ? '' : '\n${hit!.body == CelestialBody.sun ? l10n.sun_label : l10n.moon_label} '
                      '${_date(hit!.time)} ${_time(hit!.time)} · '
                      '${l10n.azimuth_label} ${hit!.position.azimuth.toStringAsFixed(1)}° '
                      '${l10n.altitude_angle_label} ${hit!.position.altitude.toStringAsFixed(1)}°'}',
          );
    final paragraph = builder.build()
      ..layout(ui.ParagraphConstraints(width: size.width - 40 * scale));
    final backgroundWidth = math.min(
      paragraph.maxIntrinsicWidth + 24 * scale,
      size.width - 32 * scale,
    );
    final background = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        16 * scale,
        size.height - paragraph.height - 32 * scale,
        backgroundWidth,
        paragraph.height + 16 * scale,
      ),
      Radius.circular(12 * scale),
    );
    canvas.drawRRect(background, Paint()..color = const Color(0xB3000000));
    canvas.drawParagraph(
      paragraph,
      Offset(28 * scale, size.height - paragraph.height - 24 * scale),
    );
  }

  @override
  bool shouldRepaint(ArHudPainter oldDelegate) =>
      oldDelegate.pose.timestampMicros != pose.timestampMicros ||
      oldDelegate.trajectories != trajectories ||
      oldDelegate.visibleBodies != visibleBodies ||
      oldDelegate.hit != hit ||
      oldDelegate.l10n != l10n ||
      oldDelegate.projection != projection;
}

class ArPhotoPreviewPage extends StatefulWidget {
  const ArPhotoPreviewPage({
    super.key,
    required this.bytes,
    required this.path,
  });

  final Uint8List bytes;
  final String? path;

  @override
  State<ArPhotoPreviewPage> createState() => _ArPhotoPreviewPageState();
}

class _ArPhotoPreviewPageState extends State<ArPhotoPreviewPage> {
  bool _saving = false;
  bool _saved = false;

  Future<void> _save() async {
    final path = widget.path;
    if (path == null) return;
    setState(() => _saving = true);
    try {
      await saveArPhotoToGallery(path);
      if (!mounted) return;
      setState(() => _saved = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.photo_saved)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${context.l10n.photo_save_failed}：$error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(context.l10n.ar_preview_title),
      ),
      body: Column(
        children: [
          Expanded(child: InteractiveViewer(child: Image.memory(widget.bytes))),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 110,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(context.l10n.retake),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: const Color(0xFF303236),
                        disabledForegroundColor: Colors.white70,
                      ),
                      onPressed: widget.path == null || _saving || _saved
                          ? null
                          : _save,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _saved
                                  ? Icons.check_rounded
                                  : Icons.save_alt_rounded,
                            ),
                      label: Text(
                        _saved ? context.l10n.saved : context.l10n.save_album,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(
                          title: context.l10n.ar_observation,
                          text: context.l10n.ar_observation,
                          files: [
                            if (widget.path != null)
                              XFile(widget.path!)
                            else
                              XFile.fromData(
                                widget.bytes,
                                mimeType: 'image/jpeg',
                                name: 'riyuedi_ar.jpg',
                              ),
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.ios_share_rounded),
                      label: Text(context.l10n.share),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomDialPainter extends CustomPainter {
  const _ZoomDialPainter({
    required this.minZoom,
    required this.maxZoom,
    required this.zoom,
    required this.opticalStops,
    required this.accent,
    required this.opticalLabel,
  });

  final double minZoom;
  final double maxZoom;
  final double zoom;
  final List<double> opticalStops;
  final Color accent;
  final String opticalLabel;

  @override
  void paint(Canvas canvas, Size size) {
    if (maxZoom <= minZoom || minZoom <= 0) return;
    canvas.clipRect(Offset.zero & size);
    final sag = size.height * 0.62;
    final radius = zoomDialRadius(width: size.width, height: size.height);
    final center = Offset(size.width / 2, size.height + radius - sag);
    const pointerAngle = -math.pi / 2;
    final endpointY = size.height - center.dy;
    final visibleStart = math.atan2(endpointY, -size.width / 2);
    final visibleEnd = math.atan2(endpointY, size.width / 2);
    const radiansPerUnit = 2.72;
    final logarithmicRange = math.log(maxZoom / minZoom);
    double unitFor(double value) =>
        (math.log(value.clamp(minZoom, maxZoom) / minZoom) / logarithmicRange)
            .clamp(0.0, 1.0);
    final currentUnit = unitFor(zoom);
    double angleForUnit(double unit) =>
        pointerAngle + (unit - currentUnit) * radiansPerUnit;
    Offset point(double angle, double distance) =>
        center + Offset(math.cos(angle), math.sin(angle)) * distance;

    final arcRect = Rect.fromCircle(center: center, radius: radius);
    final interior = Path()
      ..moveTo(0, size.height)
      ..arcTo(arcRect, visibleStart, visibleEnd - visibleStart, false)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(interior, Paint()..color = const Color(0x70000000));
    canvas.drawArc(
      arcRect,
      visibleStart,
      visibleEnd - visibleStart,
      false,
      Paint()
        ..color = const Color(0x38FFFFFF)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );

    final sortedStops =
        opticalStops
            .where((value) => value >= minZoom && value <= maxZoom)
            .toList()
          ..sort();

    final ticks = buildZoomDialTicks(
      minZoom: minZoom,
      maxZoom: maxZoom,
      opticalStops: sortedStops,
    );
    for (final tick in ticks) {
      final angle = angleForUnit(unitFor(tick.value));
      if (angle < visibleStart || angle > visibleEnd) continue;
      final length = switch (tick.level) {
        ZoomDialTickLevel.major => 21.0,
        ZoomDialTickLevel.medium => 13.0,
        ZoomDialTickLevel.minor => 8.0,
      };
      final alpha = switch (tick.level) {
        ZoomDialTickLevel.major => 0.96,
        ZoomDialTickLevel.medium => 0.54,
        ZoomDialTickLevel.minor => 0.23,
      };
      final strokeWidth = switch (tick.level) {
        ZoomDialTickLevel.major => 2.25,
        ZoomDialTickLevel.medium => 1.35,
        ZoomDialTickLevel.minor => 0.9,
      };
      canvas.drawLine(
        point(angle, radius - length),
        point(angle, radius - 1),
        Paint()
          ..color = Colors.white.withValues(alpha: alpha)
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
      if (tick.level != ZoomDialTickLevel.major ||
          angle < visibleStart + 0.06 ||
          angle > visibleEnd - 0.06) {
        continue;
      }
      final optical = sortedStops.any(
        (stop) => (stop - tick.value).abs() < 0.001,
      );
      final labelPoint = point(angle, radius - 42);
      final label = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: '${_formatZoom(tick.value)}×',
              style: TextStyle(
                color: Colors.white.withValues(alpha: optical ? 1 : 0.78),
                fontSize: optical ? 13 : 11,
                fontWeight: optical ? FontWeight.w800 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (optical)
              TextSpan(
                text: '\n$opticalLabel',
                style: TextStyle(
                  color: Color(0x8FFFFFFF),
                  fontSize: 8,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        labelPoint - Offset(label.width / 2, label.height / 2),
      );
    }

    final pointerTop = point(pointerAngle, radius + 3);
    final pointerBottom = point(pointerAngle, radius - 29);
    canvas.drawLine(
      pointerTop,
      pointerBottom,
      Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..strokeWidth = 7
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      pointerTop,
      pointerBottom,
      Paint()
        ..color = accent
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    final current = TextPainter(
      text: TextSpan(
        text: '${_formatZoom(zoom)}×',
        style: TextStyle(
          color: accent,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
          shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    current.paint(
      canvas,
      Offset((size.width - current.width) / 2, size.height - 28),
    );
  }

  @override
  bool shouldRepaint(covariant _ZoomDialPainter oldDelegate) =>
      minZoom != oldDelegate.minZoom ||
      maxZoom != oldDelegate.maxZoom ||
      zoom != oldDelegate.zoom ||
      opticalStops != oldDelegate.opticalStops ||
      accent != oldDelegate.accent;
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: Colors.black, child: child);
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    this.opacity = 0.38,
    this.themedBorder = true,
  });

  final Widget child;
  final double opacity;
  final bool themedBorder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: themedBorder
                  ? theme.colorScheme.primary.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.13),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _HitCard extends StatelessWidget {
  const _HitCard({required this.hit, required this.now});

  final TrajectoryHit hit;
  final AstroDateTime now;

  @override
  Widget build(BuildContext context) {
    final sun = hit.body == CelestialBody.sun;
    final astroTheme = context.astroTheme;
    final difference = hit.differenceFrom(now);
    final absoluteMinutes = difference.inMinutes.abs();
    final relative =
        '${difference.isNegative ? context.l10n.time_passed : context.l10n.time_remaining} '
        '${absoluteMinutes ~/ 60}${context.l10n.hour_unit}${absoluteMinutes % 60}${context.l10n.minute_unit}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: _GlassPanel(
        opacity: 0.34,
        themedBorder: false,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                sun ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                color: sun ? astroTheme.sunColor : astroTheme.moonColor,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${sun ? context.l10n.sun_label : context.l10n.moon_label} · ${_date(hit.time)} ${_time(hit.time)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$relative\n${context.l10n.solar_azimuth} ${hit.position.azimuth.toStringAsFixed(1)}° · '
                      '${context.l10n.solar_altitude} ${hit.position.altitude.toStringAsFixed(1)}°',
                      style: const TextStyle(
                        color: Color(0xCCFFFFFF),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewfinderShade extends StatelessWidget {
  const _ViewfinderShade();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x40000000), Colors.transparent, Color(0x52000000)],
          stops: [0, 0.35, 1],
        ),
      ),
    ),
  );
}

class _CalibrationBanner extends StatelessWidget {
  const _CalibrationBanner();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    child: _StatusPill(label: context.l10n.heading_low_accuracy),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed, required this.accent});

  final VoidCallback onPressed;
  final Color accent;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.l10n.take_hud_photo,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onPressed,
      child: Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: accent, width: 3),
          boxShadow: [
            BoxShadow(color: accent.withValues(alpha: 0.28), blurRadius: 14),
          ],
        ),
        padding: const EdgeInsets.all(5),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );
}

int _cameraDirectionOrder(CameraLensDirection value) => switch (value) {
  CameraLensDirection.back => 0,
  CameraLensDirection.front => 1,
  CameraLensDirection.external => 2,
};

int _cameraLensOrder(CameraLensType value) => switch (value) {
  CameraLensType.ultraWide => 0,
  CameraLensType.wide => 1,
  CameraLensType.telephoto => 2,
  CameraLensType.unknown => 3,
};

String _formatZoom(double value) {
  if ((value - value.round()).abs() < 0.04) return value.round().toString();
  return value.toStringAsFixed(1);
}

String _isoAstro(AstroDateTime value) =>
    '${_date(value)}T${_time(value)}:'
    '${value.second.toString().padLeft(2, '0')}';

String _date(AstroDateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _time(AstroDateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
