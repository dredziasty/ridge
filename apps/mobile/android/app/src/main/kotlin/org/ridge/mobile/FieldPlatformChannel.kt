package org.ridge.mobile

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Native Android MethodChannel backing field-instrument haptics, background location
 * permission checks/requests, battery optimization settings, and "Open with Ridge" GPX intents.
 */
class FieldPlatformChannel(
    private val activity: Activity,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "org.ridge.mobile/field_platform"
        const val BG_LOCATION_REQUEST_CODE = 4201
        private const val MAX_GPX_BYTES = 15 * 1024 * 1024
        private val OFF_ROUTE_PATTERN = longArrayOf(0L, 180L, 90L, 180L, 90L, 260L)

        fun register(activity: Activity, messenger: BinaryMessenger): FieldPlatformChannel {
            val methodChannel = MethodChannel(messenger, CHANNEL_NAME)
            val handler = FieldPlatformChannel(activity, methodChannel)
            methodChannel.setMethodCallHandler(handler)
            return handler
        }
    }

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private var pendingBgPermissionResult: MethodChannel.Result? = null
    private var initialGpxPayload: Map<String, String>? = null

    fun handleIncomingIntent(intent: Intent?, deliverLive: Boolean) {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        val scheme = uri.scheme?.lowercase()
        if (scheme != "content" && scheme != "file") return
        val mime = intent.type?.lowercase() ?: ""
        val path = uri.path?.lowercase() ?: ""
        val looksLikeGpx = mime.contains("gpx") || path.endsWith(".gpx") || mime.contains("xml")
        if (!looksLikeGpx) return

        ioExecutor.execute {
            val payload = readGpxUri(uri) ?: return@execute
            activity.runOnUiThread {
                if (deliverLive) {
                    channel.invokeMethod("onGpxIntentReceived", payload)
                } else {
                    initialGpxPayload = payload
                }
            }
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != BG_LOCATION_REQUEST_CODE) return false
        val pending = pendingBgPermissionResult ?: return true
        pendingBgPermissionResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pending.success(granted)
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "vibrateOffRoute" -> handleVibrateOffRoute(result)
            "hasBackgroundLocationPermission" -> result.success(hasBackgroundLocationPermission())
            "requestBackgroundLocationPermission" -> handleRequestBackgroundLocation(result)
            "openBatteryOptimizationSettings" -> handleOpenBatterySettings(result)
            "consumeInitialGpxIntent" -> {
                val payload = initialGpxPayload
                initialGpxPayload = null
                result.success(payload)
            }
            else -> result.notImplemented()
        }
    }

    private fun hasBackgroundLocationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.ACCESS_BACKGROUND_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun handleRequestBackgroundLocation(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(true)
            return
        }
        if (hasBackgroundLocationPermission()) {
            result.success(true)
            return
        }
        pendingBgPermissionResult?.success(false)
        pendingBgPermissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
            BG_LOCATION_REQUEST_CODE,
        )
    }

    private fun handleOpenBatterySettings(result: MethodChannel.Result) {
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            } else {
                Intent(Settings.ACTION_SETTINGS)
            }.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleVibrateOffRoute(result: MethodChannel.Result) {
        try {
            val vibrator = resolveVibrator()
            if (vibrator == null || !vibrator.hasVibrator()) {
                result.success(false)
                return
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(OFF_ROUTE_PATTERN, -1))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(OFF_ROUTE_PATTERN, -1)
            }
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun resolveVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = activity.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            activity.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun readGpxUri(uri: Uri): Map<String, String>? {
        return try {
            val fileName = resolveDisplayName(uri) ?: "import.gpx"
            val stream = activity.contentResolver.openInputStream(uri) ?: return null
            stream.use { input ->
                val out = ByteArrayOutputStream()
                val buf = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = input.read(buf)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_GPX_BYTES) return null
                    out.write(buf, 0, read)
                }
                mapOf(
                    "fileName" to fileName,
                    "content" to out.toString(Charsets.UTF_8.name()),
                )
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        try {
            activity.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) {
                        val name = cursor.getString(idx)
                        if (!name.isNullOrBlank()) return name
                    }
                }
            }
        } catch (_: Exception) {}
        return uri.lastPathSegment
    }
}
