package com.hassan.spotter

import android.os.Bundle
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.PermissionController
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * A FlutterFragmentActivity, not a FlutterActivity: Health Connect's permission screen is an activity-result contract, which needs a
 * ComponentActivity (both for the `health` plugin and for Spotter's own cardio bridge).
 */
class MainActivity : FlutterFragmentActivity() {
    private var cardio: CardioHealthBridge? = null
    private var healthPermissions: ActivityResultLauncher<Set<String>>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Registered before the activity starts, as the activity-result API requires.
        healthPermissions = registerForActivityResult(PermissionController.createRequestPermissionResultContract()) { granted ->
            cardio?.onPermissionResult(granted)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        cardio?.dispose()
        cardio = CardioHealthBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger) { healthPermissions }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        cardio?.dispose()
        cardio = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
