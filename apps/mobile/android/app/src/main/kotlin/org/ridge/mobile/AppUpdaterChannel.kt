package org.ridge.mobile

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Native Android MethodChannel backing Ridge's self-hosted APK self-updater.
 *
 * Exposes installed package version/ABI metadata, Android 8+ install-unknown-apps
 * permission queries/settings intent, and least-privilege FileProvider APK launch.
 */
class AppUpdaterChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "org.ridge.mobile/app_updater"
        private const val APK_MIME = "application/vnd.android.package-archive"

        fun register(activity: Activity, messenger: BinaryMessenger) {
            MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler(
                AppUpdaterChannel(activity)
            )
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getAppBuildInfo" -> handleGetAppBuildInfo(result)
            "canRequestPackageInstalls" -> handleCanRequestPackageInstalls(result)
            "openUnknownAppSourcesSettings" -> handleOpenUnknownAppSourcesSettings(result)
            "installApk" -> handleInstallApk(call, result)
            else -> result.notImplemented()
        }
    }

    private fun handleGetAppBuildInfo(result: MethodChannel.Result) {
        try {
            val pm = activity.packageManager
            val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(
                    activity.packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(activity.packageName, 0)
            }

            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                pkgInfo.longVersionCode.toInt()
            } else {
                @Suppress("DEPRECATION")
                pkgInfo.versionCode
            }

            val payload = mapOf(
                "versionName" to (pkgInfo.versionName ?: "0.0.0"),
                "versionCode" to versionCode,
                "supportedAbis" to Build.SUPPORTED_ABIS.toList()
            )
            result.success(payload)
        } catch (err: Exception) {
            result.error("BUILD_INFO_ERROR", err.message, null)
        }
    }

    private fun handleCanRequestPackageInstalls(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            result.success(activity.packageManager.canRequestPackageInstalls())
        } else {
            result.success(true)
        }
    }

    private fun handleOpenUnknownAppSourcesSettings(result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val intent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                activity.startActivity(intent)
            }
            result.success(true)
        } catch (err: Exception) {
            result.error("SETTINGS_ERROR", err.message, null)
        }
    }

    private fun handleInstallApk(call: MethodCall, result: MethodChannel.Result) {
        val rawPath = call.argument<String>("filePath")?.trim()
        if (rawPath.isNullOrEmpty()) {
            result.error("INVALID_ARGS", "Missing filePath argument", null)
            return
        }

        try {
            val updatesDir = File(activity.cacheDir, "updates").canonicalFile
            val apkFile = File(rawPath).canonicalFile
            val updatesPrefix = updatesDir.path + File.separator
            if (!apkFile.path.startsWith(updatesPrefix) || !apkFile.isFile) {
                result.error(
                    "INVALID_APK_PATH",
                    "APK file must reside inside the updates cache directory",
                    null
                )
                return
            }

            val authority = "${activity.packageName}.fileprovider"
            val contentUri = FileProvider.getUriForFile(activity, authority, apkFile)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, APK_MIME)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            result.success(true)
        } catch (err: Exception) {
            result.error("INSTALL_ERROR", err.message, null)
        }
    }
}
