package org.ridge.mobile

import android.app.Activity
import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Native Android MethodChannel backing field-instrument haptics and platform permissions.
 */
class FieldPlatformChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "org.ridge.mobile/field_platform"
        private val OFF_ROUTE_PATTERN = longArrayOf(0L, 180L, 90L, 180L, 90L, 260L)

        fun register(activity: Activity, messenger: BinaryMessenger): FieldPlatformChannel {
            val channel = FieldPlatformChannel(activity)
            MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler(channel)
            return channel
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "vibrateOffRoute" -> handleVibrateOffRoute(result)
            else -> result.notImplemented()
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
}
