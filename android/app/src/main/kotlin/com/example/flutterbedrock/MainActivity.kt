package com.example.flutterbedrock

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity keeps the protection Dart asked for earlier.
        if (hideFromRecents) applyRecentsProtection()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Privacy screen (docs/security.md#privacy-screen). Dart calls
        // `enable` once, only when ENABLE_PRIVACY_SCREEN is on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRIVACY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enable" -> {
                        hideFromRecents = true
                        result.success(applyRecentsProtection())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Android 13+ shows a blank Recents card; screenshots still work. Older
     * versions return false and Dart falls back to its overlay.
     */
    private fun applyRecentsProtection(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        setRecentsScreenshotEnabled(false)
        return true
    }

    private companion object {
        const val PRIVACY_CHANNEL = "flutter_bedrock/privacy_screen"

        /** Process-wide, so a recreated activity re-applies it. */
        var hideFromRecents = false
    }
}
