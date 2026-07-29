package app.yaoji.mobile

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.Build
import android.os.SystemClock
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.atan
import kotlin.math.abs
import kotlin.math.sqrt

class MainActivity : FlutterActivity(), EventChannel.StreamHandler, SensorEventListener {
    companion object {
        private const val AR_SENSOR_PERIOD_MICROS = 8_333
    }

    private var eventSink: EventChannel.EventSink? = null
    private var sensorManager: SensorManager? = null
    private var rotationSensor: Sensor? = null
    private var declinationRadians = 0.0
    private var accuracy = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.yaoji.mobile/ar_pose",
        ).setStreamHandler(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.yaoji.mobile/ar_camera",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "capabilities" -> result.success(
                    mapOf(
                        "orientationSensorAvailable" to (
                            (getSystemService(Context.SENSOR_SERVICE) as SensorManager)
                                .getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) != null
                        ),
                    ),
                )
                "cameraProjection" -> result.success(
                    cameraProjection(
                        call.argument<String>("cameraName"),
                        call.argument<Boolean>("isFrontFacing") ?: false,
                    ),
                )
                else -> result.notImplemented()
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        val values = arguments as? Map<*, *>
        val latitude = (values?.get("latitude") as? Number)?.toDouble() ?: 0.0
        val longitude = (values?.get("longitude") as? Number)?.toDouble() ?: 0.0
        val altitude = (values?.get("altitude") as? Number)?.toDouble() ?: 0.0
        declinationRadians = Math.toRadians(
            GeomagneticField(
                latitude.toFloat(),
                longitude.toFloat(),
                altitude.toFloat(),
                System.currentTimeMillis(),
            ).declination.toDouble(),
        )
        eventSink = events
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        rotationSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        val sensor = rotationSensor
        if (sensor == null) {
            events?.error("sensor_unavailable", "设备缺少可用的融合姿态传感器", null)
            return
        }
        sensorManager?.registerListener(this, sensor, AR_SENSOR_PERIOD_MICROS)
    }

    override fun onCancel(arguments: Any?) {
        sensorManager?.unregisterListener(this)
        eventSink = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ROTATION_VECTOR) return
        val source = FloatArray(4)
        SensorManager.getQuaternionFromVector(source, event.values)
        // Android returns [w, x, y, z]. Rotate the magnetic reference around
        // world-up by the local declination so the Dart side receives true ENU.
        val half = -declinationRadians / 2.0
        val zw = kotlin.math.cos(half)
        val zz = kotlin.math.sin(half)
        val w = zw * source[0] - zz * source[3]
        val x = zw * source[1] - zz * source[2]
        val y = zw * source[2] + zz * source[1]
        val z = zw * source[3] + zz * source[0]
        eventSink?.success(
            mapOf(
                "x" to x,
                "y" to y,
                "z" to z,
                "w" to w,
                "timestampMicros" to event.timestamp / 1000L,
                "headingAccuracy" to -1.0,
                "sensorAccuracy" to accuracy,
            ),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor?, value: Int) {
        accuracy = value
    }

    private fun cameraProjection(cameraName: String?, isFrontFacing: Boolean): Map<String, Any> {
        return try {
            val manager = getSystemService(Context.CAMERA_SERVICE) as CameraManager
            val cameraId = manager.cameraIdList.firstOrNull { it == cameraName }
                ?: manager.cameraIdList.firstOrNull { id ->
                manager.getCameraCharacteristics(id)
                    .get(CameraCharacteristics.LENS_FACING) ==
                    if (isFrontFacing) {
                        CameraCharacteristics.LENS_FACING_FRONT
                    } else {
                        CameraCharacteristics.LENS_FACING_BACK
                    }
            } ?: return defaultProjection()
            val characteristics = manager.getCameraCharacteristics(cameraId)
            val lenses = mutableListOf<LensProfile>()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                characteristics.physicalCameraIds.forEach { physicalId ->
                    val physical = manager.getCameraCharacteristics(physicalId)
                    lensProfiles(physical).forEach(lenses::add)
                }
            }
            if (lenses.isEmpty()) lenses.addAll(lensProfiles(characteristics))
            if (lenses.isEmpty()) return defaultProjection()

            // A logical multi-camera commonly reports ultra-wide first. 1× is
            // conventionally the ~24 mm-equivalent main lens, so use the
            // profile closest to it as the projection reference.
            val reference = lenses.minByOrNull { abs(it.equivalentFocalLength - 24.0) }
                ?: lenses.first()
            val physicalSize = reference.sensorSize
            val focalLength = reference.focalLength
            val horizontal =
                Math.toDegrees(2.0 * atan(physicalSize.width / (2.0 * focalLength)))
            val vertical =
                Math.toDegrees(2.0 * atan(physicalSize.height / (2.0 * focalLength)))
            val opticalStops = lenses
                .map { it.equivalentFocalLength / reference.equivalentFocalLength }
                .filter { it in 0.2..20.0 }
                .sorted()
                .fold(mutableListOf<Double>()) { result, value ->
                    if (result.none { abs(it - value) < 0.08 }) result.add(value)
                    result
                }
            mapOf(
                "horizontalFov" to horizontal,
                "verticalFov" to vertical,
                "focalLengthMm" to focalLength,
                "opticalZoomStops" to opticalStops,
                "estimated" to false,
            )
        } catch (_: Exception) {
            defaultProjection()
        }
    }

    private data class LensProfile(
        val sensorSize: android.util.SizeF,
        val focalLength: Double,
        val equivalentFocalLength: Double,
    )

    private fun lensProfiles(characteristics: CameraCharacteristics): List<LensProfile> {
        val size = characteristics.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
            ?: return emptyList()
        val diagonal = sqrt(
            size.width.toDouble() * size.width.toDouble() +
                size.height.toDouble() * size.height.toDouble(),
        )
        if (diagonal <= 0.0) return emptyList()
        return characteristics.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
            ?.map { focal ->
                LensProfile(
                    sensorSize = size,
                    focalLength = focal.toDouble(),
                    equivalentFocalLength = focal.toDouble() * 43.266 / diagonal,
                )
            } ?: emptyList()
    }

    private fun defaultProjection() = mapOf(
        "horizontalFov" to 65.0,
        "verticalFov" to 50.0,
        "estimated" to true,
    )
}
