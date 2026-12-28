package com.hassan.spotter

import android.os.Bundle
import android.view.WindowManager
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.PermissionController
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * A FlutterFragmentActivity, not a FlutterActivity: Health Connect's permission screen is an activity-result contract, which needs a
 * ComponentActivity (both for the `health` plugin and for Spotter's own cardio bridge).
 */
class MainActivity : FlutterFragmentActivity() {
    private var cardio: CardioHealthBridge? = null
    private var wear: WearBridge? = null
    private var healthPermissions: ActivityResultLauncher<Set<String>>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Registered before the activity starts, as the activity-result API requires.
        healthPermissions = registerForActivityResult(PermissionController.createRequestPermissionResultContract()) { granted ->
            cardio?.onPermissionResult(granted)
        }
        // Dart may be running without a screen for the watch; it must let go of the database before the app opens it.
        WearHub.of(this).apply { appOpen = true }.stopBackground()
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        cardio?.dispose()
        cardio = CardioHealthBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger) { healthPermissions }
        wear?.dispose()
        wear = WearBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        AppIconBridge.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // A cardio session followed on the phone: the screen stays on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/screen").setMethodCallHandler { call, result ->
            if (call.method != "keepOn") return@setMethodCallHandler result.notImplemented()
            if (call.arguments == true) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            result.success(null)
        }
    }

    /** The icon changes once the app is out of sight: Android may close the app's screen when its launcher entry is switched. */
    override fun onStop() {
        super.onStop()
        AppIconBridge.apply(applicationContext)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        cardio?.dispose()
        cardio = null
        wear?.dispose()
        wear = null
        WearHub.of(this).appOpen = false
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
