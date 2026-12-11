package com.example.drivevault

import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    // When a start-trip request arrived, or 0. Dart reads it once its UI is
    // up; a request nobody picks up (the welcome wizard is showing) goes stale
    // instead of starting a trip minutes later.
    private var startTripAt = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not on recreation (rotation etc.): that would repeat an old request.
        if (savedInstanceState == null) noteStartTrip(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                if (call.method == "consumeStartTrip") {
                    val fresh = startTripAt != 0L &&
                        SystemClock.elapsedRealtime() - startTripAt < STALE_MS
                    startTripAt = 0L
                    result.success(fresh)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    // launchMode is singleTop, so a request to a running app arrives here.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (noteStartTrip(intent)) channel?.invokeMethod("startTripRequested", null)
    }

    private fun noteStartTrip(intent: Intent?): Boolean {
        if (intent?.action != StartTrip.ACTION) return false
        startTripAt = SystemClock.elapsedRealtime()
        return true
    }

    private companion object {
        const val CHANNEL = "com.example.drivevault/launch"
        const val STALE_MS = 15_000L
    }
}
