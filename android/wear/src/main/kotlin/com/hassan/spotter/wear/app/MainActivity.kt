package com.hassan.spotter.wear.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.wear.ambient.AmbientLifecycleObserver
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.timeTextCurvedText
import com.hassan.spotter.wear.core.CardioPlan
import com.hassan.spotter.wear.core.Machine
import com.hassan.spotter.wear.core.RunOption
import com.hassan.spotter.wear.core.ThemeColors

val LocalModel = staticCompositionLocalOf<WatchModel> { error("no model") }

class MainActivity : ComponentActivity() {
    private var ambient by mutableStateOf(false)
    private var why by mutableStateOf(false)

    /** Counts the minutes the system lets an always-on screen redraw. */
    private var minute by mutableStateOf(0)

    private val permissions = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { model.mayTryAgain() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        lifecycle.addObserver(AmbientLifecycleObserver(this, object : AmbientLifecycleObserver.AmbientLifecycleCallback {
            override fun onEnterAmbient(ambientDetails: AmbientLifecycleObserver.AmbientDetails) {
                ambient = true
            }

            override fun onExitAmbient() {
                ambient = false
            }

            override fun onUpdateAmbient() {
                minute++
            }
        }))
        setContent {
            CompositionLocalProvider(LocalModel provides model) { Root(ambient, minute, why, { why = false }, ::start) { plan, o, m, key ->
                model.start(plan, o, m, key)
                ask()
            } }
        }
        if (savedInstanceState == null) take(intent)
    }

    override fun onStart() {
        super.onStart()
        model.opened()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        take(intent)
    }

    private fun take(i: Intent?) {
        if (i == null) return
        why = i.action == Intent.ACTION_VIEW_PERMISSION_USAGE
        // The tile's Start.
        val routine = i.getIntExtra(START, -1)
        if (routine >= 0) model.deck.plan?.routines?.firstOrNull { it.id == routine }?.let(::start)
        // The phone opened the app for the workout it started.
        else if (i.data?.scheme == "spotter") ask()
    }

    private fun start(r: com.hassan.spotter.wear.core.Routine) {
        model.start(r)
        ask()
    }

    /** The sensors are asked for once a workout has begun, when it is clear what for. The workout runs whatever the answer is. */
    private fun ask() {
        val missing = Recorder.missing(this, Recorder.ALL)
        if (missing.isEmpty()) model.mayTryAgain() else permissions.launch(missing.toTypedArray())
    }

    companion object {
        const val START = "routine"
    }
}

@Composable
private fun Root(ambient: Boolean, minute: Int, why: Boolean, onClose: () -> Unit, start: (com.hassan.spotter.wear.core.Routine) -> Unit, startRun: (CardioPlan, RunOption, Machine, String?) -> Unit) {
    val model = LocalModel.current
    val colors = model.deck.live.palette ?: ThemeColors()
    val look = remember(colors) { Look.of(colors) }
    CompositionLocalProvider(LocalLook provides look) {
        MaterialTheme(colorScheme = look.scheme) {
            val finished = model.finished
            when {
                ambient && model.session != null -> GlanceScreen(minute)
                else -> AppScaffold(timeText = { Clock { timeTextCurvedText(it) } }) {
                    when {
                        why -> PrivacyScreen(onClose)
                        model.session?.run != null -> RunScreen()
                        model.session != null -> WorkoutScreen()
                        finished != null -> SummaryScreen(finished)
                        else -> HomeScreen(start, startRun)
                    }
                }
            }
        }
    }
}
