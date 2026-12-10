package org.ridge.mobile

import android.content.Intent
import android.os.Bundle
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var fieldPlatformChannel: FieldPlatformChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AppUpdaterChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
        fieldPlatformChannel = FieldPlatformChannel.register(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        fieldPlatformChannel?.handleIncomingIntent(intent, deliverLive = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        fieldPlatformChannel?.handleIncomingIntent(intent, deliverLive = true)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        val handled = fieldPlatformChannel?.onRequestPermissionsResult(
            requestCode,
            grantResults,
        ) ?: false
        if (!handled) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }
}
