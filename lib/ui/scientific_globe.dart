import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:three_js/three_js.dart' as three;

import '../core/calendar_engine.dart';
import '../core/eclipse_engine.dart';
import '../core/i18n/app_localizations.dart';
import '../core/world_map_geometry.dart';

/// GPU-rendered scientific globe.
///
/// Geographic data is converted to Earth-centred 3D vectors. Country borders,
/// graticules, the terminator and eclipse contours are therefore geometry in
/// the same scene, rather than a pre-rendered map wrapped around a sphere.
class ScientificGlobe extends StatefulWidget {
  const ScientificGlobe({
    super.key,
    required this.renderSize,
    required this.subsolar,
    required this.observer,
    this.eclipse,
    this.onRendererReleased,
  });

  final Size renderSize;
  final SubsolarPoint subsolar;
  final ObserverPlace observer;
  final EclipseMapState? eclipse;

  /// Called once the renderer has fully released its native and GPU resources.
  final VoidCallback? onRendererReleased;

  @override
  State<ScientificGlobe> createState() => _ScientificGlobeState();
}

class _GlobeSetupCancelled implements Exception {
  const _GlobeSetupCancelled();
}

class _ScientificGlobeState extends State<ScientificGlobe>
    with
        AutomaticKeepAliveClientMixin<ScientificGlobe>,
        WidgetsBindingObserver {
  static const _earthPolarRatio = 0.99664719;
  static const _surfaceOverlayRadius = 1.0015;

  static double _surfaceMarkerDistance(double markerRadius) =>
      1 + markerRadius * 0.25;

  @override
  bool get wantKeepAlive => true;
  late final bool _testMode;
  three.ThreeJS? _threeJs;
  three.OrbitControls? _controls;
  three.DirectionalLight? _sunLight;
  three.ShaderMaterial? _earthMaterial;
  three.ShaderMaterial? _atmosphereMaterial;
  three.Group? _countries;
  three.Group? _graticule;
  three.Group? _science;
  final ValueNotifier<List<_EdgeAnnotation>> _annotations = ValueNotifier(
    const [],
  );
  final Map<String, bool> _annotationSideCache = {};
  DateTime _lastAnnotationUpdate = DateTime.fromMillisecondsSinceEpoch(0);
  three.Vector3? _lastAnnotationCameraPosition;
  double? _lastAnnotationCameraZoom;
  List<double>? _lastAnnotationProjection;
  bool _ready = false;
  bool _showCountries = true;
  bool _showGraticule = true;
  bool _showBesselPlane = true;
  bool _showEclipseContours = true;
  bool _showSettings = false;
  bool _showLegend = true;
  bool _showScienceHud = true;
  bool _showAnnotationCoordinates = false;
  bool _setupCancelled = false;
  bool _rendererReleaseNotified = false;
  double _loadingProgress = 0.02;
  String _loadingLabel = '';
  String? _loadingError;
  late GeneratedAppLocalizations _l10n;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l10n = context.l10n;
    if (_loadingLabel.isEmpty) {
      _loadingLabel = _l10n.globe_loading_renderer;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Start the largest CPU-side asset immediately so it can decode in
    // parallel with the renderer and texture initialization.
    unawaited(WorldMapGeometry.loadGlobeVertices());
    _testMode = WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );
    if (!_testMode) {
      // Let the loading surface paint before ThreeJS allocates its renderer.
      WidgetsBinding.instance.addPostFrameCallback((_) => _startRenderer());
    }
  }

  void _startRenderer() {
    if (!mounted || _threeJs != null) return;
    _setupCancelled = false;
    _threeJs = three.ThreeJS(
      size: widget.renderSize,
      settings: three.Settings(antialias: true),
      setup: _setup,
      onSetupComplete: () {
        if (!mounted || _setupCancelled) {
          _disposeRendererAndNotify();
          return;
        }
        if (_loadingError != null) {
          _disposeRendererForRetry();
          setState(() {});
          return;
        }
        setState(() {
          _loadingProgress = 1;
          _loadingLabel = _l10n.globe_loading_done;
          _ready = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _updateEdgeAnnotations();
        });
      },
    );
    setState(() {});
  }

  void _notifyRendererReleased() {
    if (_rendererReleaseNotified) return;
    _rendererReleaseNotified = true;
    widget.onRendererReleased?.call();
  }

  void _disposeRendererAndNotify() {
    final renderer = _threeJs;
    _threeJs = null;
    try {
      if (renderer != null) renderer.dispose();
    } finally {
      _notifyRendererReleased();
    }
  }

  void _disposeRendererForRetry() {
    final renderer = _threeJs;
    _threeJs = null;
    if (renderer != null) renderer.dispose();
  }

  void _retryRenderer() {
    if (!mounted || _threeJs != null) return;
    setState(() {
      _loadingError = null;
      _loadingProgress = 0.02;
      _loadingLabel = _l10n.globe_loading_renderer;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _startRenderer());
  }

  Future<void> _showLoadingStage(double progress, String label) async {
    if (!mounted) return;
    setState(() {
      _loadingProgress = progress;
      _loadingLabel = label;
    });
    // A zero-delay task breaks up long setup chains; endOfFrame guarantees the
    // new progress state has actually reached the screen before more work.
    await Future<void>.delayed(Duration.zero);
    if (mounted) await SchedulerBinding.instance.endOfFrame;
  }

  void _prepareEarthTexture(three.Texture? texture) {
    texture?.anisotropy = 2;
    texture?.generateMipmaps = false;
    texture?.minFilter = three.LinearFilter;
    texture?.magFilter = three.LinearFilter;
    // Flutter images already use the same top-left origin as these assets.
    // three_js defaults to WebGL's additional upload flip.
    texture?.flipY = false;
    texture?.onUpdate = (dynamic uploadedTexture) {
      final image = uploadedTexture.image;
      if (image is three.ImageElement) image.data = null;
      uploadedTexture.onUpdate = null;
    };
    texture?.needsUpdate = true;
  }

  three.Texture _requireTexture(three.Texture? texture, String label) {
    if (texture == null) {
      throw StateError('Failed to decode $label');
    }
    return texture;
  }

  Future<three.Texture> _loadTextureWithRetry(
    three.TextureLoader loader,
    String path,
    String label,
  ) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    for (var attempt = 0; attempt < 6; attempt++) {
      _ensureSetupActive();
      try {
        return _requireTexture(await loader.fromAsset(path), label);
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

  void _ensureSetupActive() {
    if (_setupCancelled || !mounted) throw const _GlobeSetupCancelled();
  }

  @override
  void didUpdateWidget(covariant ScientificGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready) {
      if (oldWidget.renderSize != widget.renderSize && _threeJs != null) {
        final camera = _threeJs!.camera;
        if (camera is three.PerspectiveCamera && widget.renderSize.height > 0) {
          camera.aspect = widget.renderSize.width / widget.renderSize.height;
          camera.updateProjectionMatrix();
        }
      }
      if (oldWidget.subsolar.latitude != widget.subsolar.latitude ||
          oldWidget.subsolar.longitude != widget.subsolar.longitude ||
          oldWidget.observer.latitude != widget.observer.latitude ||
          oldWidget.observer.longitude != widget.observer.longitude ||
          oldWidget.eclipse?.jdUt != widget.eclipse?.jdUt) {
        _refreshScientificLayers();
      }
    }
  }

  @override
  void dispose() {
    _setupCancelled = true;
    WidgetsBinding.instance.removeObserver(this);
    _annotations.dispose();
    _controls?.dispose();
    final renderer = _threeJs;
    if (renderer?.mounted ?? false) {
      _disposeRendererAndNotify();
    } else if (renderer != null) {
      // ThreeJS accesses late-initialized scene fields from dispose(). If the
      // user leaves during startup, defer cleanup until setup is complete.
      // The widget slot itself is already free, so resizing must not remain
      // blocked while an asset future finishes unwinding.
      _notifyRendererReleased();
    } else {
      _notifyRendererReleased();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final renderer = _threeJs;
    if (renderer == null) return;
    renderer.visible = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      _controls?.update();
      _updateEdgeAnnotations();
    }
  }

  Future<void> _setup() async {
    try {
      await _setupScene();
    } on _GlobeSetupCancelled {
      return;
    } catch (error, stackTrace) {
      debugPrint('ScientificGlobe setup failed: $error\n$stackTrace');
      _loadingError = _l10n.globe_loading_error;
      _loadingLabel = _l10n.globe_loading_failed;
    }
  }

  Future<void> _setupScene() async {
    final renderer = _threeJs!;
    renderer.scene = three.Scene();
    renderer.scene.background = three.Color.fromHex32(0x030912);
    renderer.camera = three.PerspectiveCamera(
      38,
      renderer.width / renderer.height,
      0.01,
      50,
    );
    await _showLoadingStage(0.06, _l10n.globe_stage_build_scene);
    _ensureSetupActive();
    final cameraStart = _geographicVector(
      widget.observer.latitude,
      widget.observer.longitude,
      3.25,
    );
    renderer.camera.position.setFrom(cameraStart);
    renderer.camera.lookAt(three.Vector3.zero());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _controls != null) return;
      if (renderer.globalKey.currentContext != null) {
        _controls = three.OrbitControls(renderer.camera, renderer.globalKey)
          ..target.setValues(0, 0, 0)
          // OrbitControls keeps applying sub-pixel damping indefinitely.
          // Thin surface lines then shimmer after pointer/focus leaves the
          // globe. Direct manipulation is stable and still fully interactive.
          ..enableDamping = false
          ..enablePan = false
          ..minDistance = 1.45
          ..maxDistance = 7.5
          ..rotateSpeed = 0.62
          ..zoomSpeed = 0.82;
      }
    });
    renderer.addAnimationEvent((_) {
      _controls?.update();
      final cameraPosition = renderer.camera.position;
      final positionChanged =
          _lastAnnotationCameraPosition == null ||
          _lastAnnotationCameraPosition!.distanceToSquared(cameraPosition) >
              1e-10;
      final zoomChanged =
          _lastAnnotationCameraZoom == null ||
          (_lastAnnotationCameraZoom! - renderer.camera.zoom).abs() > 1e-10;
      if (zoomChanged && renderer.camera is three.PerspectiveCamera) {
        (renderer.camera as three.PerspectiveCamera).updateProjectionMatrix();
      }
      final projection = renderer.camera.projectionMatrix.storage;
      final projectionChanged =
          _lastAnnotationProjection == null ||
          List.generate(
            projection.length,
            (index) =>
                (_lastAnnotationProjection![index] - projection[index]).abs() >
                1e-10,
          ).any((changed) => changed);
      if (!positionChanged && !zoomChanged && !projectionChanged) return;
      final now = DateTime.now();
      if (now.difference(_lastAnnotationUpdate).inMilliseconds >= 16) {
        (_lastAnnotationCameraPosition ??= three.Vector3.zero()).setFrom(
          cameraPosition,
        );
        _lastAnnotationCameraZoom = renderer.camera.zoom;
        _lastAnnotationProjection = projection.toList(growable: false);
        _lastAnnotationUpdate = now;
        _updateEdgeAnnotations();
      }
    });

    renderer.scene.add(_buildStarField());
    renderer.scene.add(three.AmbientLight(0x24435b, 0.35));
    _sunLight = three.DirectionalLight(0xfff4dc, 2.8);
    renderer.scene.add(_sunLight!);

    final textureLoader = three.TextureLoader();
    await _showLoadingStage(0.12, _l10n.globe_stage_decode_day);
    _ensureSetupActive();
    final dayTexture = await _loadTextureWithRetry(
      textureLoader,
      'assets/earth/earth_day_4096.jpg',
      _l10n.globe_asset_day,
    );
    _ensureSetupActive();
    _prepareEarthTexture(dayTexture);

    await _showLoadingStage(0.20, _l10n.globe_stage_build_material);
    _ensureSetupActive();
    _earthMaterial = three.ShaderMaterial.fromMap({
      'uniforms': {
        'dayMap': {'value': dayTexture},
        // The loading overlay hides these temporary sampler assignments while
        // each real 4K channel is decoded and uploaded in a separate frame.
        'nightMap': {'value': dayTexture},
        'surfaceMap': {'value': dayTexture},
        'sunDirection': {'value': three.Vector3(0, 0, 1)},
      },
      'vertexShader': '''
        varying vec2 vUv;
        varying vec3 vWorldNormal;
        varying vec3 vWorldPosition;
        void main() {
          // SphereGeometry's V axis is opposite to Flutter-decoded images.
          vUv = vec2(uv.x, 1.0 - uv.y);
          vWorldNormal = normalize(mat3(modelMatrix) * normal);
          vWorldPosition = (modelMatrix * vec4(position, 1.0)).xyz;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      ''',
      'fragmentShader': '''
        precision highp float;
        uniform sampler2D dayMap;
        uniform sampler2D nightMap;
        uniform sampler2D surfaceMap;
        uniform vec3 sunDirection;
        varying vec2 vUv;
        varying vec3 vWorldNormal;
        varying vec3 vWorldPosition;
        void main() {
          vec4 packed = texture2D(surfaceMap, vUv);
          vec2 normalXY = packed.rg * 2.0 - 1.0;
          float normalZ = sqrt(max(1.0 - dot(normalXY, normalXY), 0.0));
          vec3 geometricNormal = normalize(vWorldNormal);
          vec3 tangent = normalize(
              vec3(vWorldPosition.z, 0.0, -vWorldPosition.x)
              + vec3(0.000001, 0.0, 0.0));
          vec3 bitangent = normalize(cross(geometricNormal, tangent));
          vec3 normal = normalize(
              tangent * normalXY.x
              + bitangent * normalXY.y
              + geometricNormal * normalZ);
          vec3 sun = normalize(sunDirection);
          vec3 viewDir = normalize(cameraPosition - vWorldPosition);
          vec3 halfDir = normalize(sun + viewDir);
          float nDotL = max(dot(normal, sun), 0.0);
          float nDotV = max(dot(normal, viewDir), 0.001);
          float nDotH = max(dot(normal, halfDir), 0.0);
          float vDotH = max(dot(viewDir, halfDir), 0.0);
          float height = packed.b;
          float landMask = smoothstep(0.015, 0.18, height);
          float surfaceSlope = clamp(length(normalXY), 0.0, 1.0);
          float roughness = clamp(
              mix(0.22, 0.72, landMask) + surfaceSlope * 0.16,
              0.18, 0.90);
          float alpha = roughness * roughness;
          float alpha2 = alpha * alpha;
          float denominator =
              nDotH * nDotH * (alpha2 - 1.0) + 1.0;
          float distribution =
              alpha2 / max(3.14159265 * denominator * denominator, 0.001);
          float k = (roughness + 1.0) * (roughness + 1.0) / 8.0;
          float geometryV = nDotV / (nDotV * (1.0 - k) + k);
          float geometryL = nDotL / (nDotL * (1.0 - k) + k);
          // Earth is treated as a dielectric surface. There is deliberately
          // no metallic channel or metallic workflow.
          vec3 fresnel0 = vec3(0.028);
          vec3 fresnel = fresnel0
              + (1.0 - fresnel0) * pow(1.0 - vDotH, 5.0);
          vec3 specular = distribution * geometryV * geometryL * fresnel
              / max(4.0 * nDotV * max(nDotL, 0.001), 0.001);

          float daylight = smoothstep(-0.18, 0.28, dot(geometricNormal, sun));
          vec3 albedo = texture2D(dayMap, vUv).rgb;
          vec3 day = albedo * (0.24 + nDotL * 0.92)
              + specular * nDotL * 1.45;
          day *= 1.0 + landMask * (height - 0.08) * 0.08;
          vec3 night = texture2D(nightMap, vUv).rgb * 1.35;
          float cityMask =
              1.0 - smoothstep(0.08, 0.42, dot(geometricNormal, sun));
          vec3 color = mix(night * cityMask, day, daylight);
          float rimFactor =
              pow(1.0 - max(dot(viewDir, geometricNormal), 0.0), 3.0);
          vec3 rim = mix(vec3(1.0, 0.29, 0.05), vec3(0.08, 0.55, 1.0),
              smoothstep(-0.2, 0.7, dot(geometricNormal, sun)));
          color += rim * rimFactor
              * smoothstep(-0.45, 0.65, dot(geometricNormal, sun)) * 0.32;
          gl_FragColor = vec4(color, 1.0);
        }
      ''',
    });
    final earth = three.Mesh(three.SphereGeometry(1, 128, 64), _earthMaterial);
    earth.scale.y = _earthPolarRatio;
    renderer.scene.add(earth);

    await _showLoadingStage(0.28, _l10n.globe_stage_upload_day);
    _ensureSetupActive();
    await renderer.render();
    _ensureSetupActive();

    await _showLoadingStage(0.36, _l10n.globe_stage_decode_night);
    _ensureSetupActive();
    final nightTexture = await _loadTextureWithRetry(
      textureLoader,
      'assets/earth/earth_night_4096.jpg',
      _l10n.globe_asset_night,
    );
    _ensureSetupActive();
    _prepareEarthTexture(nightTexture);
    _earthMaterial?.uniforms['nightMap']['value'] = nightTexture;
    await _showLoadingStage(0.44, _l10n.globe_stage_upload_night);
    _ensureSetupActive();
    await renderer.render();
    _ensureSetupActive();

    await _showLoadingStage(0.50, _l10n.globe_stage_decode_surface);
    _ensureSetupActive();
    final surfaceTexture = await _loadTextureWithRetry(
      textureLoader,
      'assets/earth/earth_normal_height_4096.webp',
      _l10n.globe_asset_surface,
    );
    _ensureSetupActive();
    _prepareEarthTexture(surfaceTexture);
    _earthMaterial?.uniforms['surfaceMap']['value'] = surfaceTexture;
    await _showLoadingStage(0.58, _l10n.globe_stage_upload_surface);
    _ensureSetupActive();
    await renderer.render();
    _ensureSetupActive();

    await _showLoadingStage(0.62, _l10n.globe_stage_atmosphere);
    _ensureSetupActive();
    _atmosphereMaterial = three.ShaderMaterial.fromMap({
      'uniforms': {
        'sunDirection': {'value': three.Vector3(0, 0, 1)},
      },
      'vertexShader': '''
        varying vec3 vWorldNormal;
        varying vec3 vWorldPosition;
        void main() {
          vWorldNormal = normalize(mat3(modelMatrix) * normal);
          vWorldPosition = (modelMatrix * vec4(position, 1.0)).xyz;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      ''',
      'fragmentShader': '''
        precision highp float;
        uniform vec3 sunDirection;
        varying vec3 vWorldNormal;
        varying vec3 vWorldPosition;
        void main() {
          vec3 normal = normalize(vWorldNormal);
          vec3 viewDir = normalize(cameraPosition - vWorldPosition);
          float fresnel = pow(1.0 - abs(dot(viewDir, normal)), 2.25);
          float sunFacing = dot(normal, normalize(sunDirection));
          vec3 color = mix(vec3(1.0, 0.24, 0.04), vec3(0.10, 0.60, 1.0),
              smoothstep(-0.25, 0.75, sunFacing));
          float alpha = fresnel * smoothstep(-0.55, 0.70, sunFacing) * 0.72;
          gl_FragColor = vec4(color, alpha);
        }
      ''',
      'transparent': true,
      'side': three.BackSide,
      'depthWrite': false,
      'blending': three.AdditiveBlending,
    });
    final atmosphere = three.Mesh(
      three.SphereGeometry(1.065, 96, 48),
      _atmosphereMaterial,
    );
    atmosphere.scale.y = _earthPolarRatio;
    renderer.scene.add(atmosphere);

    _graticule = _buildGraticule();
    renderer.scene.add(_graticule!);
    await _showLoadingStage(0.68, _l10n.globe_stage_world_borders);
    _ensureSetupActive();
    _countries = await _buildCountries();
    _ensureSetupActive();
    renderer.scene.add(_countries!);
    await _showLoadingStage(0.90, _l10n.globe_stage_annotations);
    _ensureSetupActive();
    renderer.scene.add(_buildReferenceAxes());
    _refreshScientificLayers();
    await _showLoadingStage(0.97, _l10n.globe_stage_finalize);
    _ensureSetupActive();
  }

  three.Points _buildStarField() {
    final random = math.Random(73421);
    final points = <three.Vector3>[];
    for (var index = 0; index < 900; index++) {
      final radius = 8 + random.nextDouble() * 10;
      final longitude = random.nextDouble() * math.pi * 2;
      final latitude = math.asin(random.nextDouble() * 2 - 1);
      points.add(
        three.Vector3(
          radius * math.cos(latitude) * math.cos(longitude),
          radius * math.sin(latitude),
          radius * math.cos(latitude) * math.sin(longitude),
        ),
      );
    }
    return three.Points(
      three.BufferGeometry().setFromPoints(points),
      three.PointsMaterial.fromMap({
        'color': 0xb9d8f2,
        'size': 0.018,
        'transparent': true,
        'opacity': 0.72,
        'depthWrite': false,
      }),
    );
  }

  three.Group _buildGraticule() {
    final group = three.Group();
    final minor = three.LineBasicMaterial.fromMap({
      'color': 0x37647b,
      'transparent': true,
      'opacity': 0.58,
      'linewidth': 2.0,
    });
    final major = three.LineBasicMaterial.fromMap({
      'color': 0x6ca7b9,
      'transparent': true,
      'opacity': 0.92,
      'linewidth': 3.0,
    });
    for (var latitude = -75; latitude <= 75; latitude += 15) {
      final points = <three.Vector3>[
        for (var longitude = -180; longitude <= 180; longitude += 3)
          _geographicVector(
            latitude.toDouble(),
            longitude.toDouble(),
            _surfaceOverlayRadius,
          ),
      ];
      group.add(
        three.Line(
          three.BufferGeometry().setFromPoints(points),
          latitude == 0 ? major : minor,
        ),
      );
    }
    for (var longitude = -165; longitude < 180; longitude += 15) {
      final points = <three.Vector3>[
        for (var latitude = -90; latitude <= 90; latitude += 3)
          _geographicVector(
            latitude.toDouble(),
            longitude.toDouble(),
            _surfaceOverlayRadius,
          ),
      ];
      group.add(
        three.Line(
          three.BufferGeometry().setFromPoints(points),
          longitude == 0 ? major : minor,
        ),
      );
    }
    return group;
  }

  Future<three.Group> _buildCountries() async {
    final vertices = await WorldMapGeometry.loadGlobeVertices();
    await _showLoadingStage(0.82, _l10n.globe_stage_upload_borders);
    final geometry = three.BufferGeometry()
      ..setAttributeFromString(
        'position',
        three.Float32BufferAttribute(vertices, 3),
      );
    final group = three.Group();
    group.add(
      three.LineSegments(
        geometry,
        three.LineBasicMaterial.fromMap({
          'color': 0x8cc5c4,
          'transparent': true,
          'opacity': 0.92,
          'linewidth': 2.5,
        }),
      ),
    );
    return group;
  }

  three.Group _buildReferenceAxes() {
    final group = three.Group();
    group.add(
      _tube(
        [three.Vector3(0, -1.38, 0), three.Vector3(0, 1.38, 0)],
        0x77bde2,
        opacity: 0.82,
        radius: 0.0035,
      ),
    );
    group.add(
      _tube(
        [
          for (var degree = 0; degree <= 360; degree += 3)
            _geographicVector(0, degree.toDouble(), _surfaceOverlayRadius),
        ],
        0x58a8d1,
        opacity: 0.82,
        radius: 0.0035,
        closed: true,
      ),
    );
    final tilt = 23.43928 * math.pi / 180;
    group.add(
      _tube(
        [
          for (var degree = 0; degree <= 360; degree += 3)
            _tiltedEquatorPoint(
              degree * math.pi / 180,
              tilt,
              _surfaceOverlayRadius,
            ),
        ],
        0xd7a74c,
        opacity: 0.78,
        radius: 0.0035,
        closed: true,
      ),
    );
    return group;
  }

  void _refreshScientificLayers() {
    final renderer = _threeJs;
    if (renderer == null) return;
    if (_science != null) renderer.scene.remove(_science!);
    final group = three.Group();

    final sunDirection = _geographicVector(
      widget.subsolar.latitude,
      widget.subsolar.longitude,
      1,
    );
    _sunLight?.position.setFrom(sunDirection.clone().scale(5));
    _earthMaterial?.uniforms['sunDirection']['value'].setFrom(sunDirection);
    _atmosphereMaterial?.uniforms['sunDirection']['value'].setFrom(
      sunDirection,
    );
    group.add(_terminator(sunDirection));
    group.add(
      _marker(
        widget.subsolar.latitude,
        widget.subsolar.longitude,
        0xffc65c,
        radius: 0.011,
      ),
    );
    group.add(
      _marker(
        widget.observer.latitude,
        widget.observer.longitude,
        0x50d6c7,
        radius: 0.009,
      ),
    );

    final eclipse = widget.eclipse;
    if (eclipse != null) {
      if (eclipse.event.kind == EclipseKind.solar) {
        group.add(_buildSolarEclipse(eclipse));
      } else {
        group.add(_buildLunarEclipse(eclipse));
      }
    }
    _science = group;
    renderer.scene.add(group);
    _updateEdgeAnnotations();
  }

  three.Group _buildSolarEclipse(EclipseMapState state) {
    final group = three.Group();
    final shadow = _geographicVector(
      state.shadowLatitude,
      state.shadowLongitude,
      _surfaceOverlayRadius,
    );
    final moon = _geographicVector(
      state.subLunarLatitude,
      state.subLunarLongitude,
      1.58,
    );
    group
      ..add(
        _tube(
          [moon, shadow.clone().scale(0.84)],
          0xffcf62,
          opacity: 0.92,
          radius: 0.0035,
        ),
      )
      ..add(
        _marker(
          state.subLunarLatitude,
          state.subLunarLongitude,
          0xd5d9e1,
          radius: 0.024,
          distance: 1.58,
        ),
      )
      ..add(
        _marker(
          state.shadowLatitude,
          state.shadowLongitude,
          0xffc94f,
          radius: 0.01,
        ),
      );
    for (final contact in state.event.contacts) {
      if (contact.latitude == null || contact.longitude == null) continue;
      group.add(
        _marker(
          contact.latitude!,
          contact.longitude!,
          _contactColor(contact.code),
          radius: contact.code == 'MAX' ? 0.009 : 0.006,
        ),
      );
    }

    if (_showEclipseContours) {
      final contourSpecs = [(0.001, 0xe4574f), (0.5, 0x65d7a2)];
      for (final spec in contourSpecs) {
        final points = _magnitudeContour(state, spec.$1);
        if (points.length > 12) {
          group.add(
            _tube(
              points,
              spec.$2,
              opacity: spec.$1 < 0.01 ? 0.95 : 0.88,
              radius: 0.0035,
              closed: true,
            ),
          );
          final spokeStep = spec.$1 < 0.01 ? 9 : 15;
          final spokes = <three.Vector3>[];
          for (var index = 0; index < points.length; index += spokeStep) {
            spokes
              ..add(moon.clone())
              ..add(points[index].clone());
          }
          group.add(
            three.LineSegments(
              three.BufferGeometry().setFromPoints(spokes),
              three.LineBasicMaterial.fromMap({
                'color': spec.$2,
                'transparent': true,
                'opacity': spec.$1 < 0.01 ? 0.14 : 0.24,
              }),
            ),
          );
        }
      }
      final centralContact = _centralContactContour(state);
      if (centralContact.length > 12) {
        group.add(
          _tube(centralContact, 0xffcb58, radius: 0.0035, closed: true),
        );
        // Wireframe shadow cone: lines from moon to the central contact contour
        final coneStep = (centralContact.length / 24).ceil().clamp(1, 12);
        final coneLines = <three.Vector3>[];
        for (var index = 0; index < centralContact.length; index += coneStep) {
          coneLines
            ..add(moon.clone())
            ..add(centralContact[index].clone());
        }
        group.add(
          three.LineSegments(
            three.BufferGeometry().setFromPoints(coneLines),
            three.LineBasicMaterial.fromMap({
              'color': 0xffcf62,
              'transparent': true,
              'opacity': 0.35,
              'linewidth': 1.5,
            }),
          ),
        );
        // Penumbra cone: lines from moon to partial contour points
        final penumbraPoints = _magnitudeContour(state, 0.001);
        if (penumbraPoints.length > 12) {
          final penumbraStep = (penumbraPoints.length / 18).ceil().clamp(1, 15);
          final penumbraLines = <three.Vector3>[];
          for (
            var index = 0;
            index < penumbraPoints.length;
            index += penumbraStep
          ) {
            penumbraLines
              ..add(moon.clone())
              ..add(penumbraPoints[index].clone());
          }
          group.add(
            three.LineSegments(
              three.BufferGeometry().setFromPoints(penumbraLines),
              three.LineBasicMaterial.fromMap({
                'color': 0xe4574f,
                'transparent': true,
                'opacity': 0.18,
                'linewidth': 1.2,
              }),
            ),
          );
        }
      }
      final track = <three.Vector3>[];
      const engine = EclipseEngine();
      final centralStart = state.event.contacts
          .where((contact) => contact.code == 'C1')
          .firstOrNull;
      final centralEnd = state.event.contacts
          .where((contact) => contact.code == 'C2')
          .firstOrNull;
      if (centralStart != null && centralEnd != null) {
        for (var index = 0; index <= 120; index++) {
          final jd =
              centralStart.jdUt +
              (centralEnd.jdUt - centralStart.jdUt) * index / 120;
          final instant = engine.mapStateAtJdUt(state.event, jd);
          if (instant != null) {
            track.add(
              _geographicVector(
                instant.shadowLatitude,
                instant.shadowLongitude,
                _surfaceOverlayRadius,
              ),
            );
          }
        }
      }
      if (track.length > 2) {
        group.add(_tube(track, 0xffffff, opacity: 1, radius: 0.0035));
      }
    }

    if (_showBesselPlane) {
      final plane = three.Mesh(
        three.CircleGeometry(radius: 1.26, segments: 96),
        three.MeshBasicMaterial.fromMap({
          'color': 0x5da8d6,
          'transparent': true,
          'opacity': 0.08,
          'side': three.DoubleSide,
          'depthWrite': false,
        }),
      );
      plane.lookAt(sunDirectionFromState(state));
      group.add(plane);
      final planeAxes = three.Group()
        ..add(
          _tube(
            [three.Vector3(-1.35, 0, 0), three.Vector3(1.35, 0, 0)],
            0x65b9e8,
            opacity: 0.82,
            radius: 0.0035,
          ),
        )
        ..add(
          _tube(
            [three.Vector3(0, -1.35, 0), three.Vector3(0, 1.35, 0)],
            0x65b9e8,
            opacity: 0.82,
            radius: 0.0035,
          ),
        );
      planeAxes.lookAt(sunDirectionFromState(state));
      group.add(planeAxes);
    }
    return group;
  }

  three.Group _buildLunarEclipse(EclipseMapState state) {
    final group = three.Group();
    group
      ..add(
        _marker(
          state.subLunarLatitude,
          state.subLunarLongitude,
          0xc5a5ff,
          radius: 0.014,
        ),
      )
      ..add(
        _tube(
          _sphericalCircle(state.subLunarLatitude, state.subLunarLongitude, 90),
          0xa980df,
          opacity: 0.88,
          radius: 0.004,
          closed: true,
        ),
      );
    return group;
  }

  List<three.Vector3> _sphericalCircle(
    double centerLatitude,
    double centerLongitude,
    double angularRadius,
  ) {
    final centerLat = centerLatitude * math.pi / 180;
    final centerLon = centerLongitude * math.pi / 180;
    final radius = angularRadius * math.pi / 180;
    return [
      for (var step = 0; step < 144; step++)
        (() {
          final bearing = step / 144 * math.pi * 2;
          final latitude = math.asin(
            math.sin(centerLat) * math.cos(radius) +
                math.cos(centerLat) * math.sin(radius) * math.cos(bearing),
          );
          final longitude =
              centerLon +
              math.atan2(
                math.sin(bearing) * math.sin(radius) * math.cos(centerLat),
                math.cos(radius) - math.sin(centerLat) * math.sin(latitude),
              );
          return _geographicVector(
            latitude * 180 / math.pi,
            longitude * 180 / math.pi,
            _surfaceOverlayRadius,
          );
        })(),
    ];
  }

  three.Vector3 sunDirectionFromState(EclipseMapState state) =>
      _geographicVector(state.subsolarLatitude, state.subsolarLongitude, 2);

  List<three.Vector3> _magnitudeContour(EclipseMapState state, double level) {
    final centerMagnitude = state.solarMagnitude(
      state.shadowLatitude,
      state.shadowLongitude,
    );
    if (centerMagnitude < level) return const [];
    final result = <three.Vector3>[];
    for (var bearing = 0; bearing < 360; bearing += 4) {
      final angle = bearing * math.pi / 180;
      var low = 0.0;
      var high = 1.45;
      for (var iteration = 0; iteration < 15; iteration++) {
        if ((high - low) < 0.0001) break;
        final middle = (low + high) / 2;
        final point = _destination(
          state.shadowLatitude,
          state.shadowLongitude,
          angle,
          middle,
        );
        final magnitude = state.solarMagnitude(point.$1, point.$2);
        if (magnitude >= level) {
          low = middle;
        } else {
          high = middle;
        }
      }
      final point = _destination(
        state.shadowLatitude,
        state.shadowLongitude,
        angle,
        low,
      );
      result.add(_geographicVector(point.$1, point.$2, _surfaceOverlayRadius));
    }
    return result;
  }

  List<three.Vector3> _centralContactContour(EclipseMapState state) {
    double margin(double latitude, double longitude) {
      if (!state.mayHaveSolarObscuration(latitude, longitude)) return -1;
      final visibility = state.solarVisibility(latitude, longitude);
      if (visibility.altitude < -0.015) return -1;
      return (visibility.moonAngularRadius - visibility.sunAngularRadius)
              .abs() -
          visibility.separation;
    }

    if (margin(state.shadowLatitude, state.shadowLongitude) <= 0) {
      return const [];
    }
    final result = <three.Vector3>[];
    for (var bearing = 0; bearing < 360; bearing += 3) {
      final angle = bearing * math.pi / 180;
      var low = 0.0;
      var high = 0.004;
      while (high < 0.15) {
        final point = _destination(
          state.shadowLatitude,
          state.shadowLongitude,
          angle,
          high,
        );
        if (margin(point.$1, point.$2) <= 0) break;
        high *= 1.7;
      }
      if (high >= 0.15) continue;
      for (var iteration = 0; iteration < 18; iteration++) {
        if ((high - low) < 0.00005) break;
        final middle = (low + high) / 2;
        final point = _destination(
          state.shadowLatitude,
          state.shadowLongitude,
          angle,
          middle,
        );
        if (margin(point.$1, point.$2) > 0) {
          low = middle;
        } else {
          high = middle;
        }
      }
      final point = _destination(
        state.shadowLatitude,
        state.shadowLongitude,
        angle,
        (low + high) / 2,
      );
      result.add(_geographicVector(point.$1, point.$2, _surfaceOverlayRadius));
    }
    return result;
  }

  three.Mesh _terminator(three.Vector3 sun) {
    final normal = sun.clone().normalize();
    final reference = normal.y.abs() < 0.9
        ? three.Vector3(0, 1, 0)
        : three.Vector3(1, 0, 0);
    final first = three.Vector3().cross2(normal, reference).normalize();
    final second = three.Vector3().cross2(normal, first).normalize();
    final points = <three.Vector3>[];
    for (var degree = 0; degree <= 360; degree += 3) {
      final angle = degree * math.pi / 180;
      points.add(
        first
            .clone()
            .scale(math.cos(angle))
            .add(second.clone().scale(math.sin(angle)))
            .scale(_surfaceOverlayRadius),
      );
    }
    return _tube(points, 0xb7d8e8, opacity: 0.7, radius: 0.0035, closed: true);
  }

  three.Mesh _marker(
    double latitude,
    double longitude,
    int color, {
    required double radius,
    double? distance,
  }) {
    final marker = three.Mesh(
      three.SphereGeometry(radius, 20, 12),
      three.MeshBasicMaterial.fromMap({'color': color}),
    );
    marker.position.setFrom(
      _geographicVector(
        latitude,
        longitude,
        distance ?? _surfaceMarkerDistance(radius),
      ),
    );
    return marker;
  }

  /// Creates a 3D tube mesh along the given path. Uses real geometry
  /// (not WebGL line primitives) so thickness is always correct regardless
  /// of device pixel ratio or browser line-width caps.
  three.Mesh _tube(
    List<three.Vector3> points,
    int color, {
    double radius = 0.007,
    double opacity = 1,
    bool closed = false,
  }) {
    final curvePoints = [...points];
    if (closed && curvePoints.isNotEmpty) {
      curvePoints.add(curvePoints.first.clone());
    }
    final curve = three.CatmullRomCurve3(points: curvePoints, closed: closed);
    final segments = (curvePoints.length * 10).clamp(48, 640);
    final geometry = three.TubeGeometry(curve, segments, radius, 12, closed);
    final material = three.MeshBasicMaterial.fromMap({
      'color': color,
      'transparent': opacity < 1,
      'opacity': opacity,
      'depthWrite': true,
    });
    return three.Mesh(geometry, material);
  }

  List<_SceneAnnotationSpec> _annotationSpecs() {
    final specs = <_SceneAnnotationSpec>[
      _SceneAnnotationSpec(
        code: 'SUN',
        label: context.l10n.subsolar_point_label,
        latitude: widget.subsolar.latitude,
        longitude: widget.subsolar.longitude,
        color: const Color(0xFFFFCB58),
        targetRadius: _surfaceMarkerDistance(0.011),
      ),
      _SceneAnnotationSpec(
        code: 'OBS',
        label: context.l10n.observer_point_label,
        latitude: widget.observer.latitude,
        longitude: widget.observer.longitude,
        color: const Color(0xFF50D6C7),
        targetRadius: _surfaceMarkerDistance(0.009),
      ),
    ];
    final eclipse = widget.eclipse;
    if (eclipse?.event.kind == EclipseKind.solar) {
      for (final contact in eclipse!.event.contacts) {
        if (contact.latitude == null || contact.longitude == null) continue;
        specs.add(
          _SceneAnnotationSpec(
            code: contact.code,
            label: _l10n.translateEclipseContact(contact),
            latitude: contact.latitude!,
            longitude: contact.longitude!,
            color: Color(_contactColor(contact.code) | 0xFF000000),
            targetRadius: _surfaceMarkerDistance(
              contact.code == 'MAX' ? 0.009 : 0.006,
            ),
          ),
        );
      }
    }
    return specs;
  }

  void _updateEdgeAnnotations() {
    final renderer = _threeJs;
    if (renderer == null || !_ready) return;
    renderer.scene.updateMatrixWorld(true);
    renderer.camera.updateMatrixWorld(true);
    final projected = <_ProjectedAnnotation>[];
    for (final spec in _annotationSpecs()) {
      final world = _geographicVector(
        spec.latitude,
        spec.longitude,
        spec.targetRadius,
      );
      // Keep annotations inside the true perspective-visible spherical cap.
      // A point near the limb can still be on the camera-facing hemisphere
      // while its surface faces away from the camera and is occluded.
      final surfaceNormal = world.clone().normalize();
      final towardCamera = renderer.camera.position
          .clone()
          .sub(world)
          .normalize();
      if (surfaceNormal.dot(towardCamera) <= 0.025) continue;
      final screen = world.clone().project(renderer.camera);
      if (screen.z < -1 || screen.z > 1) continue;
      final target = Offset(
        (screen.x + 1) * widget.renderSize.width / 2,
        (1 - screen.y) * widget.renderSize.height / 2,
      );
      const targetMargin = 6.0;
      if (target.dx < targetMargin ||
          target.dx > widget.renderSize.width - targetMargin ||
          target.dy < targetMargin ||
          target.dy > widget.renderSize.height - targetMargin) {
        continue;
      }
      projected.add(
        _ProjectedAnnotation(
          spec: spec,
          target: target,
          labelWidth: _annotationLabelWidth(spec),
        ),
      );
    }

    final labelHeight = _showAnnotationCoordinates ? 44.0 : 30.0;
    const labelGap = 9.0;
    const edgeInset = 14.0;
    final hasScienceHud = _showScienceHud && widget.eclipse != null;
    final maxTop = math.max(
      edgeInset,
      widget.renderSize.height - labelHeight - edgeInset,
    );
    final leftMinTop = math.min(
      hasScienceHud ? 430.0 : (_showLegend ? 236.0 : 82.0),
      maxTop,
    );
    final rightMinTop = math.min(82.0, maxTop);
    int capacity(double minTop) =>
        math.max(1, ((maxTop - minTop) / (labelHeight + labelGap)).floor() + 1);

    final left = <_ProjectedAnnotation>[];
    final right = <_ProjectedAnnotation>[];
    for (final item in projected) {
      final cached = _annotationSideCache[item.spec.code];
      final leftSide = item.target.dx < widget.renderSize.width * 0.32
          ? true
          : item.target.dx > widget.renderSize.width * 0.68
          ? false
          : cached ?? item.target.dx < widget.renderSize.width / 2;
      (leftSide ? left : right).add(item);
      _annotationSideCache[item.spec.code] = leftSide;
    }
    while (left.length > capacity(leftMinTop)) {
      left.sort((a, b) => b.target.dx.compareTo(a.target.dx));
      final moved = left.removeAt(0);
      right.add(moved);
      _annotationSideCache[moved.spec.code] = false;
    }
    while (right.length > capacity(rightMinTop)) {
      right.sort((a, b) => a.target.dx.compareTo(b.target.dx));
      final moved = right.removeAt(0);
      left.add(moved);
      _annotationSideCache[moved.spec.code] = true;
    }

    final laidOut = <_EdgeAnnotation>[];
    for (final (leftSide, side, minTop) in [
      (true, left, leftMinTop),
      (false, right, rightMinTop),
    ]) {
      side.sort((a, b) => a.target.dy.compareTo(b.target.dy));
      if (side.isEmpty) continue;
      final positions = <double>[];
      for (var index = 0; index < side.length; index++) {
        final desired = (side[index].target.dy - labelHeight / 2).clamp(
          minTop,
          maxTop,
        );
        positions.add(
          index == 0
              ? desired
              : math.max(
                  desired,
                  positions[index - 1] + labelHeight + labelGap,
                ),
        );
      }
      if (positions.last > maxTop) {
        positions[positions.length - 1] = maxTop;
        for (var index = positions.length - 2; index >= 0; index--) {
          positions[index] = math.min(
            positions[index],
            positions[index + 1] - labelHeight - labelGap,
          );
        }
      }
      for (var index = 0; index < side.length; index++) {
        laidOut.add(
          _EdgeAnnotation(
            spec: side[index].spec,
            target: side[index].target,
            labelRect: Rect.fromLTWH(
              leftSide
                  ? edgeInset
                  : widget.renderSize.width -
                        side[index].labelWidth -
                        edgeInset,
              positions[index],
              side[index].labelWidth,
              labelHeight,
            ),
            leftSide: leftSide,
          ),
        );
      }
    }
    _annotations.value = laidOut;
  }

  double _annotationLabelWidth(_SceneAnnotationSpec spec) {
    final title = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(
            text: spec.code,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          TextSpan(
            text: spec.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
        style: const TextStyle(fontSize: 11.5, height: 1.1),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var contentWidth = title.width;
    if (_showAnnotationCoordinates) {
      final coordinates = TextPainter(
        text: TextSpan(
          text:
              '${_compactCoordinate(spec.latitude, false)}  '
              '${_compactCoordinate(spec.longitude, true)}',
          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w500),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      contentWidth = math.max(contentWidth, coordinates.width);
    }
    return contentWidth + 20;
  }

  void _focusObserver() {
    final camera = _threeJs?.camera;
    if (camera == null) return;
    camera.position.setFrom(
      _geographicVector(
        widget.observer.latitude,
        widget.observer.longitude,
        3.25,
      ),
    );
    camera.lookAt(three.Vector3.zero());
    _controls?.target.setValues(0, 0, 0);
    _controls?.update();
    _updateEdgeAnnotations();
  }

  void _focusEclipse() {
    final state = widget.eclipse;
    final camera = _threeJs?.camera;
    if (state == null || camera == null) return;
    camera.position.setFrom(
      _geographicVector(state.shadowLatitude, state.shadowLongitude, 2.75),
    );
    camera.lookAt(three.Vector3.zero());
    _controls?.target.setValues(0, 0, 0);
    _controls?.update();
    _updateEdgeAnnotations();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_testMode) {
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) {
            GestureBinding.instance.pointerSignalResolver.register(
              event,
              (_) {},
            );
          }
        },
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: [
              Positioned.fill(
                child: _GlobeTestPreview(
                  subsolar: widget.subsolar,
                  observer: widget.observer,
                  eclipse: widget.eclipse,
                ),
              ),
              Positioned(
                left: 14,
                top: 14,
                child: _GlobeLegend(eclipse: widget.eclipse),
              ),
              if (constraints.maxWidth >= 760 &&
                  widget.eclipse?.event.kind == EclipseKind.solar)
                Positioned(
                  right: 14,
                  top: 12,
                  child: _EclipseScienceHud(state: widget.eclipse!),
                ),
            ],
          ),
        ),
      );
    }
    if (_threeJs == null) {
      return _GlobeLoadingOverlay(
        progress: _loadingProgress,
        label: _loadingLabel,
        error: _loadingError,
        onRetry: _loadingError == null ? null : _retryRenderer,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xFF030912)),
        child: Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    // The globe owns wheel gestures while the pointer is over
                    // its viewport. OrbitControls still receives the event,
                    // while an ancestor Scrollable is kept from consuming it.
                    GestureBinding.instance.pointerSignalResolver.register(
                      event,
                      (_) {},
                    );
                  }
                },
                child: RawGestureDetector(
                  // Eagerly claim all touch-down events so that the parent
                  // ListView scroll gesture recognizer loses the arena.
                  // This lets OrbitControls receive undisturbed touch drags
                  // for globe rotation and pinch-to-zoom on touch screens.
                  behavior: HitTestBehavior.opaque,
                  gestures: <Type, GestureRecognizerFactory>{
                    _EagerPanGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          _EagerPanGestureRecognizer
                        >(_EagerPanGestureRecognizer.new, (_) {}),
                  },
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: SizedBox(
                      width: widget.renderSize.width,
                      height: widget.renderSize.height,
                      child: _threeJs!.build(),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<List<_EdgeAnnotation>>(
                  valueListenable: _annotations,
                  builder: (context, annotations, _) => CustomPaint(
                    painter: _EdgeAnnotationPainter(
                      annotations,
                      showCoordinates: _showAnnotationCoordinates,
                    ),
                  ),
                ),
              ),
            ),
            if (_showLegend || (_showScienceHud && widget.eclipse != null))
              Positioned(
                left: 14,
                top: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_showLegend) _GlobeLegend(eclipse: widget.eclipse),
                    if (_showScienceHud && widget.eclipse != null) ...[
                      if (_showLegend) const SizedBox(height: 10),
                      _EclipseScienceHud(state: widget.eclipse!),
                    ],
                  ],
                ),
              ),
            Positioned(
              right: 12,
              top: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SceneButton(
                        tooltip: context.l10n.observer_point_label,
                        icon: Icons.my_location_rounded,
                        onPressed: _focusObserver,
                      ),
                      const SizedBox(width: 7),
                      if (widget.eclipse != null) ...[
                        _SceneButton(
                          tooltip: context.l10n.sublunar_point_label,
                          icon: widget.eclipse!.event.kind == EclipseKind.solar
                              ? Icons.brightness_3_rounded
                              : Icons.nightlight_round,
                          onPressed: _focusEclipse,
                        ),
                        const SizedBox(width: 7),
                      ],
                      _SceneButton(
                        tooltip: context.l10n.layers_3d,
                        icon: _showSettings
                            ? Icons.close_rounded
                            : Icons.tune_rounded,
                        onPressed: () =>
                            setState(() => _showSettings = !_showSettings),
                      ),
                    ],
                  ),
                  if (_showSettings) ...[
                    const SizedBox(height: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHigh
                            .withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.l10n.panel_windows,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _LayerChip(
                              label: context.l10n.legend_3d_window,
                              selected: _showLegend,
                              onSelected: (value) {
                                setState(() => _showLegend = value);
                                _updateEdgeAnnotations();
                              },
                            ),
                            if (widget.eclipse?.event.kind ==
                                EclipseKind.solar) ...[
                              const SizedBox(height: 4),
                              _LayerChip(
                                label: context.l10n.eclipse_hud_window,
                                selected: _showScienceHud,
                                onSelected: (value) {
                                  setState(() => _showScienceHud = value);
                                  _updateEdgeAnnotations();
                                },
                              ),
                            ],
                            const SizedBox(height: 4),
                            _LayerChip(
                              label: context.l10n.annotate_coords,
                              selected: _showAnnotationCoordinates,
                              onSelected: (value) {
                                setState(
                                  () => _showAnnotationCoordinates = value,
                                );
                                _updateEdgeAnnotations();
                              },
                            ),
                            const SizedBox(height: 10),
                            Text(
                              context.l10n.layers_3d,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _LayerChip(
                              label: context.l10n.country_borders,
                              selected: _showCountries,
                              onSelected: (value) {
                                setState(() {
                                  _showCountries = value;
                                  _countries?.visible = value;
                                });
                              },
                            ),
                            const SizedBox(height: 4),
                            _LayerChip(
                              label: context.l10n.graticule_grid,
                              selected: _showGraticule,
                              onSelected: (value) {
                                setState(() {
                                  _showGraticule = value;
                                  _graticule?.visible = value;
                                });
                              },
                            ),
                            if (widget.eclipse != null) ...[
                              const SizedBox(height: 4),
                              _LayerChip(
                                label: context.l10n.eclipse_contours_shadow,
                                selected: _showEclipseContours,
                                onSelected: (value) {
                                  setState(() => _showEclipseContours = value);
                                  _refreshScientificLayers();
                                },
                              ),
                            ],
                            if (widget.eclipse?.event.kind ==
                                EclipseKind.solar) ...[
                              const SizedBox(height: 4),
                              _LayerChip(
                                label: context.l10n.besselian_plane,
                                selected: _showBesselPlane,
                                onSelected: (value) {
                                  setState(() => _showBesselPlane = value);
                                  _refreshScientificLayers();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!_ready)
              Positioned.fill(
                child: _GlobeLoadingOverlay(
                  progress: _loadingProgress,
                  label: _loadingLabel,
                  error: _loadingError,
                  onRetry: _loadingError == null ? null : _retryRenderer,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GlobeLoadingOverlay extends StatelessWidget {
  const _GlobeLoadingOverlay({
    required this.progress,
    required this.label,
    this.error,
    this.onRetry,
  });

  final double progress;
  final String label;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final value = progress.clamp(0.0, 1.0);
    final percent = (value * 100).round();
    final accent = Theme.of(context).colorScheme.primary;
    return ColoredBox(
      color: const Color(0xF2030912),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (error == null)
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 68,
                        height: 68,
                        child: CircularProgressIndicator(
                          value: value,
                          strokeWidth: 3,
                          backgroundColor: const Color(0xFF173142),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                      Icon(Icons.public_rounded, color: accent, size: 32),
                    ],
                  )
                else
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFFFA36C),
                    size: 52,
                  ),
                const SizedBox(height: 20),
                Text(
                  error ?? label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (error == null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 5,
                      backgroundColor: const Color(0xFF173142),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$percent%',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.62),
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 10),
                  Text(
                    context.l10n.load_failed,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.62),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(context.l10n.retry),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A gesture recognizer that immediately claims every pointer-down event
/// in the gesture arena, preventing ancestor [Scrollable]/[ListView] widgets
/// from intercepting vertical or horizontal drags intended for the 3D globe.
class _EagerPanGestureRecognizer extends OneSequenceGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {}

  @override
  String get debugDescription => 'eagerPan';

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {}

  @override
  void didStopTrackingLastPointer(int pointer) {}
}

class _GlobeLegend extends StatefulWidget {
  const _GlobeLegend({required this.eclipse});

  final EclipseMapState? eclipse;

  @override
  State<_GlobeLegend> createState() => _GlobeLegendState();
}

class _GlobeLegendState extends State<_GlobeLegend> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    final eclipse = widget.eclipse;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xD907131F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x445D9CC0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'EARTH-CENTRED 3D',
                      style: TextStyle(
                        color: Color(0xFF82B8D6),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      eclipse == null
                          ? '${context.l10n.terminator_line} · ${context.l10n.earth_label}'
                          : eclipse.event.kind == EclipseKind.solar
                          ? '${eclipse.event.typeCode} ${context.l10n.translateEclipseEvent(eclipse.event)}  '
                                'm=${eclipse.instantMagnitude.toStringAsFixed(3)}'
                          : '${eclipse.event.typeCode} ${context.l10n.translateEclipseEvent(eclipse.event)}  '
                                'U=${eclipse.instantUmbralMagnitude.toStringAsFixed(3)}  '
                                'P=${eclipse.instantPenumbralMagnitude.toStringAsFixed(3)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => setState(() => _isExpanded = !_isExpanded),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFF82B8D6),
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            if (_isExpanded) ...[
              const SizedBox(height: 4),
              Text(
                context.l10n.drag_clock_hint,
                style: const TextStyle(color: Color(0xFF96A7B2), fontSize: 10),
              ),
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LegendKey(
                    color: const Color(0xFF77BDE2),
                    label: context.l10n.earth_label,
                  ),
                  _LegendKey(
                    color: const Color(0xFFD7A74C),
                    label: context.l10n.sun_label,
                  ),
                  _LegendKey(
                    color: const Color(0xFFB7D8E8),
                    label: context.l10n.terminator_line,
                  ),
                  if (eclipse?.event.kind == EclipseKind.solar) ...[
                    _LegendKey(
                      color: const Color(0xFFE4574F),
                      label: context.l10n.eclipse_partial_solar,
                    ),
                    _LegendKey(
                      color: const Color(0xFF65D7A2),
                      label: context.l10n.eclipse_magnitude,
                    ),
                    _LegendKey(
                      color: const Color(0xFFFFCB58),
                      label: context.l10n.eclipse_total_solar,
                    ),
                    _LegendKey(
                      color: Colors.white,
                      label: context.l10n.center_magnitude,
                    ),
                  ] else if (eclipse?.event.kind == EclipseKind.lunar) ...[
                    _LegendKey(
                      color: const Color(0xFFA980DF),
                      label: context.l10n.workspaceGlobalLunarVisibility,
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendKey extends StatelessWidget {
  const _LegendKey({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 2.5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1.5),
            ),
            margin: const EdgeInsets.only(right: 6),
          ),
          Text(
            label,
            style: const TextStyle(color: Color(0xFFB1C0C9), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _EclipseScienceHud extends StatefulWidget {
  const _EclipseScienceHud({required this.state});

  final EclipseMapState state;

  @override
  State<_EclipseScienceHud> createState() => _EclipseScienceHudState();
}

class _EclipseScienceHudState extends State<_EclipseScienceHud> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final event = state.event;
    return Container(
      width: 256,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xD907131F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x445D9CC0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x33FFCB58),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0x77FFCB58)),
                ),
                child: Text(
                  event.typeCode,
                  style: const TextStyle(
                    color: Color(0xFFFFD77A),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  context.l10n.translateEclipseEvent(event),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                'm ${state.instantMagnitude.toStringAsFixed(3)}',
                style: const TextStyle(
                  color: Color(0xFFFFD77A),
                  fontFeatures: [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => setState(() => _isExpanded = !_isExpanded),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF82B8D6),
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
          if (_isExpanded) ...[
            const SizedBox(height: 9),
            if (event.kind == EclipseKind.solar) ...[
              _HudSection(
                title: 'TIME / BESSEL',
                rows: [
                  ('UT JD', (state.jdUt + 2451545).toStringAsFixed(6)),
                  ('TD JDE', event.jde(state.jdUt).toStringAsFixed(6)),
                  ('γ', event.gamma.toStringAsFixed(5)),
                  (
                    'x / y',
                    '${event.besselX.toStringAsFixed(5)}  '
                        '${event.besselY.toStringAsFixed(5)} R⊕',
                  ),
                  (
                    'dx / dy',
                    '${event.besselDx.toStringAsFixed(4)}  '
                        '${event.besselDy.toStringAsFixed(4)} R⊕/d',
                  ),
                ],
              ),
              const SizedBox(height: 7),
              _HudSection(
                title: 'SHADOW / SURFACE',
                rows: [
                  (
                    context.l10n.axis_landmark,
                    '${_hudAngle(state.shadowLatitude, false)} '
                        '${_hudAngle(state.shadowLongitude, true)}',
                  ),
                  (
                    context.l10n.sublunar_point_label,
                    '${_hudAngle(state.subLunarLatitude, false)} '
                        '${_hudAngle(state.subLunarLongitude, true)}',
                  ),
                  (
                    context.l10n.l1_penumbra,
                    '${event.penumbraRadiusEarths.toStringAsFixed(5)} R⊕',
                  ),
                  (
                    event.umbraRadiusEarths >= 0
                        ? context.l10n.l2_umbra
                        : context.l10n.l2_antumbra,
                    '${event.umbraRadiusEarths.toStringAsFixed(5)} R⊕',
                  ),
                  (
                    context.l10n.path_width_duration,
                    '${event.pathWidthKm > 0 ? '${event.pathWidthKm.toStringAsFixed(0)} km' : '—'}'
                        '  ${_hudDuration(event.centralDurationSeconds)}',
                  ),
                ],
              ),
            ] else ...[
              _HudSection(
                title: 'TIME / SHADOW',
                rows: [
                  ('UT JD', (state.jdUt + 2451545).toStringAsFixed(6)),
                  ('TD JDE', event.jde(state.jdUt).toStringAsFixed(6)),
                  (
                    context.l10n.workspaceUmbralMagnitude,
                    state.instantUmbralMagnitude.toStringAsFixed(4),
                  ),
                  (
                    context.l10n.workspacePenumbralMagnitude,
                    state.instantPenumbralMagnitude.toStringAsFixed(4),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              _HudSection(
                title: 'LUNAR SHADOW',
                rows: [
                  (
                    context.l10n.workspaceMoonShadowDistance,
                    '${state.lunarShadowSeparationKm.toStringAsFixed(1)} km',
                  ),
                  (
                    context.l10n.workspacePenumbralRadius,
                    '${state.lunarPenumbraRadiusKm.toStringAsFixed(1)} km',
                  ),
                  (
                    context.l10n.workspaceUmbralRadius,
                    '${state.lunarUmbraRadiusKm.toStringAsFixed(1)} km',
                  ),
                  (
                    context.l10n.sublunar_point_label,
                    '${_hudAngle(state.subLunarLatitude, false)} '
                        '${_hudAngle(state.subLunarLongitude, true)}',
                  ),
                ],
              ),
            ],
            const SizedBox(height: 7),
            _HudSection(
              title: 'DISTANCE',
              rows: [
                (
                  context.l10n.sun_distance,
                  '${(event.sunDistanceKm / 1000000).toStringAsFixed(3)} Mkm',
                ),
                (
                  context.l10n.earth_moon_distance,
                  '${event.moonDistanceKm.toStringAsFixed(0)} km',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SceneAnnotationSpec {
  const _SceneAnnotationSpec({
    required this.code,
    required this.label,
    required this.latitude,
    required this.longitude,
    required this.color,
    required this.targetRadius,
  });

  final String code;
  final String label;
  final double latitude;
  final double longitude;
  final Color color;
  final double targetRadius;
}

class _ProjectedAnnotation {
  const _ProjectedAnnotation({
    required this.spec,
    required this.target,
    required this.labelWidth,
  });

  final _SceneAnnotationSpec spec;
  final Offset target;
  final double labelWidth;
}

class _EdgeAnnotation {
  const _EdgeAnnotation({
    required this.spec,
    required this.target,
    required this.labelRect,
    required this.leftSide,
  });

  final _SceneAnnotationSpec spec;
  final Offset target;
  final Rect labelRect;
  final bool leftSide;
}

class _EdgeAnnotationPainter extends CustomPainter {
  const _EdgeAnnotationPainter(
    this.annotations, {
    required this.showCoordinates,
  });

  final List<_EdgeAnnotation> annotations;
  final bool showCoordinates;

  @override
  void paint(Canvas canvas, Size size) {
    for (final annotation in annotations) {
      final rect = annotation.labelRect;
      final color = annotation.spec.color;
      final labelAnchor = Offset(
        annotation.leftSide ? rect.right : rect.left,
        rect.center.dy,
      );
      final elbow = Offset(
        annotation.leftSide ? rect.right + 14 : rect.left - 14,
        annotation.target.dy,
      );
      final towardElbow = elbow - annotation.target;
      final distance = towardElbow.distance;
      final lineStart = distance > 8
          ? annotation.target + towardElbow / distance * 8
          : annotation.target;
      final path = Path()
        ..moveTo(lineStart.dx, lineStart.dy)
        ..lineTo(elbow.dx, elbow.dy)
        ..lineTo(labelAnchor.dx, labelAnchor.dy);

      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawCircle(
        annotation.target,
        4.5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );

      final panel = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      canvas.drawRRect(panel, Paint()..color = const Color(0xE807131F));
      canvas.drawRRect(
        panel,
        Paint()
          ..color = color.withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      final contentLeft = rect.left + 9;
      final title = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: annotation.spec.code,
              style: TextStyle(color: color, fontWeight: FontWeight.w900),
            ),
            TextSpan(
              text: annotation.spec.label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          style: const TextStyle(fontSize: 11.5, height: 1.1),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: rect.width - 18);
      title.paint(
        canvas,
        Offset(
          contentLeft,
          showCoordinates
              ? rect.top + 6
              : rect.top + (rect.height - title.height) / 2,
        ),
      );

      if (showCoordinates) {
        final coordinates = TextPainter(
          text: TextSpan(
            text:
                '${_compactCoordinate(annotation.spec.latitude, false)}  '
                '${_compactCoordinate(annotation.spec.longitude, true)}',
            style: const TextStyle(
              color: Color(0xFF9CB3C2),
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: rect.width - 18);
        coordinates.paint(canvas, Offset(contentLeft, rect.top + 25));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EdgeAnnotationPainter oldDelegate) =>
      !identical(oldDelegate.annotations, annotations) ||
      oldDelegate.showCoordinates != showCoordinates;
}

int _contactColor(String code) => switch (code) {
  'P1' || 'P4' => 0xE4574F,
  'C1' || 'C2' => 0xFFCB58,
  'NOON' => 0x55C2D6,
  'MAX' => 0xFFFFFF,
  _ => 0xA99BEF,
};

String _compactCoordinate(double value, bool longitude) =>
    '${value.abs().toStringAsFixed(1)}°'
    '${longitude ? (value >= 0 ? 'E' : 'W') : (value >= 0 ? 'N' : 'S')}';

class _HudSection extends StatelessWidget {
  const _HudSection({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF65ABC9),
            fontSize: 9,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 3),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: const TextStyle(
                      color: Color(0xFF8EA3AF),
                      fontSize: 9,
                    ),
                  ),
                ),
                Text(
                  row.$2,
                  style: const TextStyle(
                    color: Color(0xFFE5EFF4),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String _hudAngle(double value, bool longitude) =>
    '${value.abs().toStringAsFixed(2)}°'
    '${longitude ? (value >= 0 ? 'E' : 'W') : (value >= 0 ? 'N' : 'S')}';

String _hudDuration(double seconds) {
  if (seconds <= 0 || !seconds.isFinite) return '—';
  final rounded = seconds.round();
  return '${(rounded ~/ 60).toString().padLeft(2, '0')}:'
      '${(rounded % 60).toString().padLeft(2, '0')}';
}

class _SceneButton extends StatelessWidget {
  const _SceneButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 19),
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      visualDensity: VisualDensity.compact,
      backgroundColor: scheme.surfaceContainer.withValues(alpha: 0.9),
      selectedColor: scheme.primaryContainer.withValues(alpha: 0.96),
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: TextStyle(
        color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
        fontSize: 11,
      ),
      checkmarkColor: scheme.primary,
    );
  }
}

/// Deterministic preview used only by Flutter's headless widget renderer.
/// Production builds always use the GPU scene above.
class _GlobeTestPreview extends StatelessWidget {
  const _GlobeTestPreview({
    required this.subsolar,
    required this.observer,
    required this.eclipse,
  });

  final SubsolarPoint subsolar;
  final ObserverPlace observer;
  final EclipseMapState? eclipse;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GlobePreviewPainter(
        subsolar: subsolar,
        observer: observer,
        eclipse: eclipse,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _GlobePreviewPainter extends CustomPainter {
  const _GlobePreviewPainter({
    required this.subsolar,
    required this.observer,
    required this.eclipse,
  });

  final SubsolarPoint subsolar;
  final ObserverPlace observer;
  final EclipseMapState? eclipse;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF030912),
    );
    final radius = math.min(size.width, size.height) * 0.37;
    final center = size.center(Offset.zero);
    final sphere = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius * 1.06,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x0039B9E6), Color(0x5539B9E6), Color(0x0039B9E6)],
          stops: [0.82, 0.95, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.08)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.3),
          colors: [Color(0xFF21627A), Color(0xFF0A2A40), Color(0xFF02060A)],
          stops: [0, 0.55, 1],
        ).createShader(sphere),
    );
    final grid = Paint()
      ..color = const Color(0x665D99AF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var index = -3; index <= 3; index++) {
      final scale = math.sqrt(math.max(0, 1 - index * index / 16));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + index * radius / 4),
          width: radius * 2 * scale,
          height: radius * 0.18,
        ),
        grid,
      );
    }
    for (var index = -3; index <= 3; index++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: radius * 0.23 + index.abs() * radius * 0.03,
          height: radius * 2,
        ).shift(Offset(index * radius * 0.22, 0)),
        grid,
      );
    }
    canvas.drawLine(
      Offset(center.dx, center.dy - radius * 1.22),
      Offset(center.dx, center.dy + radius * 1.22),
      Paint()
        ..color = const Color(0xFF77BDE2)
        ..strokeWidth = 1.2,
    );
    if (eclipse?.event.kind == EclipseKind.solar) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx - radius * 0.22, center.dy - radius * 0.08),
          width: radius * 0.7,
          height: radius * 0.22,
        ),
        Paint()
          ..color = const Color(0xFFE4574F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_GlobePreviewPainter oldDelegate) =>
      oldDelegate.subsolar.latitude != subsolar.latitude ||
      oldDelegate.subsolar.longitude != subsolar.longitude ||
      oldDelegate.eclipse?.jdUt != eclipse?.jdUt;
}

three.Vector3 _geographicVector(
  double latitude,
  double longitude,
  double radius,
) {
  const polarRatio = 0.99664719;
  const eccentricitySquared = 1 - polarRatio * polarRatio;
  final lat = latitude * math.pi / 180;
  final lon = longitude * math.pi / 180;
  final cosLat = math.cos(lat);
  final sinLat = math.sin(lat);
  final primeVertical =
      1 / math.sqrt(1 - eccentricitySquared * sinLat * sinLat);
  return three.Vector3(
    radius * primeVertical * cosLat * math.cos(lon),
    radius * primeVertical * (1 - eccentricitySquared) * sinLat,
    -radius * primeVertical * cosLat * math.sin(lon),
  );
}

three.Vector3 _tiltedEquatorPoint(
  double longitude,
  double tilt,
  double radius,
) {
  final x = radius * math.cos(longitude);
  final y = radius * math.sin(longitude) * math.sin(tilt);
  final z = -radius * math.sin(longitude) * math.cos(tilt);
  return three.Vector3(x, y, z);
}

(double, double) _destination(
  double latitude,
  double longitude,
  double bearing,
  double angularDistance,
) {
  final lat1 = latitude * math.pi / 180;
  final lon1 = longitude * math.pi / 180;
  final sinLat2 =
      math.sin(lat1) * math.cos(angularDistance) +
      math.cos(lat1) * math.sin(angularDistance) * math.cos(bearing);
  final lat2 = math.asin(sinLat2.clamp(-1.0, 1.0));
  final lon2 =
      lon1 +
      math.atan2(
        math.sin(bearing) * math.sin(angularDistance) * math.cos(lat1),
        math.cos(angularDistance) - math.sin(lat1) * math.sin(lat2),
      );
  var lonDegrees = lon2 * 180 / math.pi;
  lonDegrees = (lonDegrees + 540) % 360 - 180;
  return (lat2 * 180 / math.pi, lonDegrees);
}
