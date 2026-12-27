package com.nuun.app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val METHOD_CHANNEL = "nuun/qibla"
        private const val EVENT_CHANNEL = "nuun/qibla_stream"
        private const val PCM_METHOD_CHANNEL = "nuun/pcm"
        private const val PCM_EVENT_CHANNEL = "nuun/pcm_stream"
        private const val UPDATER_METHOD_CHANNEL = "nuun/updater"
        private const val REQ_LOCATION = 4091
        private const val REQ_AUDIO = 4092
        private const val SAMPLE_RATE = 16000
    }

    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingAudioStart: (() -> Unit)? = null
    private var sensorManager: SensorManager? = null
    private var sensorListener: SensorEventListener? = null
    private var registeredEngine: FlutterEngine? = null

    private val isRecordingPcm = AtomicBoolean(false)
    @Volatile
    private var pcmSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        val engine = super.provideFlutterEngine(context)
        if (engine != null) {
            registerNuunChannels(engine)
        }
        return engine
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        registerNuunChannels(flutterEngine)
    }

    private fun registerNuunChannels(flutterEngine: FlutterEngine) {
        if (registeredEngine === flutterEngine) return
        registeredEngine = flutterEngine

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLocation" -> handleGetLocation(result)
                    "getDeclination" -> {
                        val lat = (call.argument<Double>("lat") ?: 0.0).toFloat()
                        val lon = (call.argument<Double>("lon") ?: 0.0).toFloat()
                        val field = GeomagneticField(lat, lon, 0f, System.currentTimeMillis())
                        result.success(field.declination.toDouble())
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    startCompassStream(events)
                }

                override fun onCancel(arguments: Any?) {
                    stopCompassStream()
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PCM_METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startPcm" -> {
                        ensureAudioPermission { granted ->
                            if (granted) {
                                startPcmRecording()
                                result.success(true)
                            } else {
                                result.error("PERMISSION_DENIED", "Microphone permission denied", null)
                            }
                        }
                    }
                    "stopPcm" -> {
                        stopPcmRecording()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PCM_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    pcmSink = events
                }

                override fun onCancel(arguments: Any?) {
                    pcmSink = null
                    stopPcmRecording()
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val path = call.argument<String>("path")
                    if (path.isNullOrEmpty()) {
                        result.error("INVALID_PATH", "Missing APK path", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val file = File(path)
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${applicationContext.packageName}.nuun_fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_FAILED", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun ensureAudioPermission(onResult: (Boolean) -> Unit) {
        val granted = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        if (granted) {
            onResult(true)
            return
        }
        pendingAudioStart = {
            val nowGranted = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
                PackageManager.PERMISSION_GRANTED
            onResult(nowGranted)
        }
        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), REQ_AUDIO)
    }

    @Suppress("MissingPermission")
    private fun startPcmRecording() {
        if (isRecordingPcm.getAndSet(true)) return

        // 320ms chunks at 16kHz mono PCM16 = 5120 samples = 10240 bytes (matches c16 export)
        val chunkBytes = 10240
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(chunkBytes * 2)

        Thread {
            var recorder: AudioRecord? = null
            try {
                recorder = AudioRecord(
                    MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    minBuf * 2
                )
                if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                    isRecordingPcm.set(false)
                    return@Thread
                }
                recorder.startRecording()

                val buf = ByteArray(chunkBytes)
                var hangoverChunks = 0
                while (isRecordingPcm.get()) {
                    var offset = 0
                    while (offset < chunkBytes && isRecordingPcm.get()) {
                        val read = recorder.read(buf, offset, chunkBytes - offset)
                        if (read > 0) {
                            offset += read
                        } else {
                            break
                        }
                    }
                    if (offset > 0 && isRecordingPcm.get()) {
                        // Cheap RMS energy gate (VAD): skip pure silence to avoid thermal throttling
                        var sumSq = 0.0
                        val nSamples = offset / 2
                        var idx = 0
                        while (idx + 1 < offset) {
                            val lo = buf[idx].toInt() and 0xFF
                            val hi = buf[idx + 1].toInt()
                            val sample = (hi shl 8) or lo
                            sumSq += (sample * sample).toDouble()
                            idx += 2
                        }
                        val rms = if (nSamples > 0) sqrt(sumSq / nSamples) else 0.0
                        if (rms >= 180.0) {
                            hangoverChunks = 3 // ~960ms hangover for trailing madd/consonants
                        } else if (hangoverChunks > 0) {
                            hangoverChunks--
                        } else {
                            continue
                        }

                        val copy = if (offset == chunkBytes) buf.copyOf() else buf.copyOf(offset)
                        mainHandler.post {
                            pcmSink?.success(copy)
                        }
                    }
                }
            } catch (_: Exception) {
            } finally {
                isRecordingPcm.set(false)
                try {
                    recorder?.stop()
                } catch (_: Exception) {
                }
                try {
                    recorder?.release()
                } catch (_: Exception) {
                }
            }
        }.start()
    }

    private fun stopPcmRecording() {
        isRecordingPcm.set(false)
    }

    private fun startCompassStream(events: EventChannel.EventSink) {
        stopCompassStream()
        val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        sensorManager = sm

        val rotSensor = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        val accelSensor = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val magSensor = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)

        val rotMatrix = FloatArray(9)
        val orientation = FloatArray(3)
        val lastAccel = FloatArray(3)
        val lastMag = FloatArray(3)
        var hasAccel = false
        var hasMag = false
        var fieldUt = 45.0
        var magAccuracy = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
        var lastEmitMs = 0L

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                var azimuthDeg: Double? = null
                var pitchDeg = 0.0
                var rollDeg = 0.0

                when (event.sensor.type) {
                    Sensor.TYPE_MAGNETIC_FIELD -> {
                        System.arraycopy(event.values, 0, lastMag, 0, 3)
                        hasMag = true
                        fieldUt = sqrt(
                            (event.values[0] * event.values[0] +
                                event.values[1] * event.values[1] +
                                event.values[2] * event.values[2]).toDouble()
                        )
                        if (rotSensor == null && hasAccel) {
                            if (SensorManager.getRotationMatrix(rotMatrix, null, lastAccel, lastMag)) {
                                SensorManager.getOrientation(rotMatrix, orientation)
                                azimuthDeg = (Math.toDegrees(orientation[0].toDouble()) + 360.0) % 360.0
                                pitchDeg = Math.toDegrees(orientation[1].toDouble())
                                rollDeg = Math.toDegrees(orientation[2].toDouble())
                            }
                        }
                    }
                    Sensor.TYPE_ACCELEROMETER -> {
                        System.arraycopy(event.values, 0, lastAccel, 0, 3)
                        hasAccel = true
                    }
                    Sensor.TYPE_ROTATION_VECTOR -> {
                        SensorManager.getRotationMatrixFromVector(rotMatrix, event.values)
                        SensorManager.getOrientation(rotMatrix, orientation)
                        azimuthDeg = (Math.toDegrees(orientation[0].toDouble()) + 360.0) % 360.0
                        pitchDeg = Math.toDegrees(orientation[1].toDouble())
                        rollDeg = Math.toDegrees(orientation[2].toDouble())
                    }
                }

                val now = System.currentTimeMillis()
                if (azimuthDeg != null && now - lastEmitMs >= 30) {
                    lastEmitMs = now
                    events.success(
                        mapOf(
                            "azimuth" to azimuthDeg,
                            "pitch" to pitchDeg,
                            "roll" to rollDeg,
                            "fieldUt" to fieldUt,
                            "accuracy" to magAccuracy
                        )
                    )
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
                if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD ||
                    sensor?.type == Sensor.TYPE_ROTATION_VECTOR
                ) {
                    magAccuracy = accuracy
                }
            }
        }

        sensorListener = listener
        if (rotSensor != null) {
            sm.registerListener(listener, rotSensor, SensorManager.SENSOR_DELAY_UI)
        } else if (accelSensor != null) {
            sm.registerListener(listener, accelSensor, SensorManager.SENSOR_DELAY_UI)
        }
        if (magSensor != null) {
            sm.registerListener(listener, magSensor, SensorManager.SENSOR_DELAY_UI)
        }
    }

    private fun stopCompassStream() {
        sensorListener?.let { sensorManager?.unregisterListener(it) }
        sensorListener = null
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun handleGetLocation(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocationResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ),
                REQ_LOCATION
            )
            return
        }
        fetchLocation(result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_LOCATION) {
            val res = pendingLocationResult
            pendingLocationResult = null
            if (res != null) {
                if (hasLocationPermission()) {
                    fetchLocation(res)
                } else {
                    res.error("PERMISSION_DENIED", "Location permission denied", null)
                }
            }
        } else if (requestCode == REQ_AUDIO) {
            val cb = pendingAudioStart
            pendingAudioStart = null
            cb?.invoke()
        }
    }

    @Suppress("MissingPermission")
    private fun fetchLocation(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER
        )

        var bestLast: Location? = null
        for (p in providers) {
            try {
                val loc = lm.getLastKnownLocation(p)
                if (loc != null && (bestLast == null || loc.time > bestLast.time)) {
                    bestLast = loc
                }
            } catch (_: Exception) {
            }
        }

        val now = System.currentTimeMillis()
        if (bestLast != null && (now - bestLast.time) < 30 * 60 * 1000L) {
            returnLocation(result, bestLast)
            return
        }

        var replied = false
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (!replied) {
                    replied = true
                    lm.removeUpdates(this)
                    returnLocation(result, location)
                }
            }
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }

        var requestedAny = false
        for (p in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                if (lm.isProviderEnabled(p)) {
                    lm.requestLocationUpdates(p, 0L, 0f, listener, Looper.getMainLooper())
                    requestedAny = true
                }
            } catch (_: Exception) {
            }
        }

        if (!requestedAny) {
            if (bestLast != null) {
                returnLocation(result, bestLast)
            } else {
                result.error("LOCATION_DISABLED", "Turn on GPS to get your exact location", null)
            }
            return
        }

        mainHandler.postDelayed({
            if (!replied) {
                replied = true
                lm.removeUpdates(listener)
                if (bestLast != null) {
                    returnLocation(result, bestLast)
                } else {
                    result.error("TIMEOUT", "Could not get GPS fix yet", null)
                }
            }
        }, 6000L)
    }

    private fun returnLocation(result: MethodChannel.Result, loc: Location) {
        val field = GeomagneticField(
            loc.latitude.toFloat(),
            loc.longitude.toFloat(),
            loc.altitude.toFloat(),
            System.currentTimeMillis()
        )
        result.success(
            mapOf(
                "lat" to loc.latitude,
                "lon" to loc.longitude,
                "declination" to field.declination.toDouble()
            )
        )
    }

    override fun onDestroy() {
        stopCompassStream()
        stopPcmRecording()
        super.onDestroy()
    }
}
