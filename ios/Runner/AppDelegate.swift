import AVFoundation
import CoreLocation
import CoreMotion
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, FlutterStreamHandler, CLLocationManagerDelegate {
  private let compassLocationManager = CLLocationManager()
  private let motionManager = CMMotionManager()
  private var poseSink: FlutterEventSink?
  private var headingAccuracy = -1.0

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    compassLocationManager.delegate = self
    compassLocationManager.requestWhenInUseAuthorization()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ArObservationPlugin") else {
      return
    }
    FlutterEventChannel(
      name: "app.yaoji.mobile/ar_pose",
      binaryMessenger: registrar.messenger()
    ).setStreamHandler(self)
    let methods = FlutterMethodChannel(
      name: "app.yaoji.mobile/ar_camera",
      binaryMessenger: registrar.messenger()
    )
    methods.setMethodCallHandler { [weak self] call, result in
      if call.method == "capabilities" {
        result([
          "orientationSensorAvailable": CMMotionManager().isDeviceMotionAvailable,
        ])
      } else if call.method == "cameraProjection" {
        let arguments = call.arguments as? [String: Any]
        result(self?.cameraProjection(
          cameraName: arguments?["cameraName"] as? String,
          isFrontFacing: arguments?["isFrontFacing"] as? Bool ?? false
        ) ?? [
          "horizontalFov": 65.0,
          "verticalFov": 50.0,
          "estimated": true,
        ])
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    poseSink = events
    if CLLocationManager.headingAvailable() {
      compassLocationManager.startUpdatingHeading()
    }
    guard motionManager.isDeviceMotionAvailable else {
      return FlutterError(
        code: "sensor_unavailable",
        message: "设备缺少可用的融合姿态传感器",
        details: nil
      )
    }
    motionManager.deviceMotionUpdateInterval = 1.0 / 120.0
    let available = CMMotionManager.availableAttitudeReferenceFrames()
    let frame: CMAttitudeReferenceFrame =
      available.contains(.xTrueNorthZVertical)
      ? .xTrueNorthZVertical
      : .xMagneticNorthZVertical
    motionManager.startDeviceMotionUpdates(
      using: frame,
      to: OperationQueue.main
    ) { [weak self] motion, error in
      guard let self, let motion else {
        if let error {
          self?.poseSink?(FlutterError(
            code: "motion_error",
            message: error.localizedDescription,
            details: nil
          ))
        }
        return
      }
      let q = motion.attitude.quaternion
      // Core Motion's attitude rotates its North-West-Up reference into
      // device coordinates. Conjugate it to get device -> reference, then
      // rotate NWU into the Dart layer's East-North-Up world frame.
      let invX = -q.x
      let invY = -q.y
      let invZ = -q.z
      let invW = q.w
      let fixedZ = sin(Double.pi / 4.0)
      let fixedW = cos(Double.pi / 4.0)
      let enuX = fixedW * invX - fixedZ * invY
      let enuY = fixedW * invY + fixedZ * invX
      let enuZ = fixedW * invZ + fixedZ * invW
      let enuW = fixedW * invW - fixedZ * invZ
      self.poseSink?([
        "x": enuX,
        "y": enuY,
        "z": enuZ,
        "w": enuW,
        "timestampMicros": Int64(motion.timestamp * 1_000_000),
        "headingAccuracy": self.headingAccuracy,
        "sensorAccuracy": motion.magneticField.accuracy.rawValue + 1,
      ])
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    motionManager.stopDeviceMotionUpdates()
    compassLocationManager.stopUpdatingHeading()
    poseSink = nil
    return nil
  }

  func locationManager(
    _ manager: CLLocationManager,
    didUpdateHeading newHeading: CLHeading
  ) {
    headingAccuracy = newHeading.headingAccuracy
  }

  private func cameraProjection(
    cameraName: String?,
    isFrontFacing: Bool
  ) -> [String: Any] {
    let requested = cameraName.flatMap { uniqueID in
      AVCaptureDevice.devices(for: .video).first { $0.uniqueID == uniqueID }
    }
    guard let device = requested ?? AVCaptureDevice.default(
        .builtInWideAngleCamera,
        for: .video,
        position: isFrontFacing ? .front : .back
      )
    else {
      return [
        "horizontalFov": 65.0,
        "verticalFov": 50.0,
        "estimated": true,
      ]
    }
    let horizontal = Double(device.activeFormat.videoFieldOfView)
    let dimensions = CMVideoFormatDescriptionGetDimensions(
      device.activeFormat.formatDescription
    )
    let aspect = Double(dimensions.width) / max(1.0, Double(dimensions.height))
    let vertical = 2.0 * atan(tan(horizontal * .pi / 360.0) / aspect) * 180.0 / .pi
    return [
      "horizontalFov": horizontal,
      "verticalFov": vertical,
      "estimated": false,
    ]
  }
}
