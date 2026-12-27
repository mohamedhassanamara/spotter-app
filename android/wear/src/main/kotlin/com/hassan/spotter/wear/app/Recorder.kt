package com.hassan.spotter.wear.app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.concurrent.futures.await
import androidx.health.services.client.ExerciseUpdateCallback
import androidx.health.services.client.HealthServices
import androidx.health.services.client.data.Availability
import androidx.health.services.client.data.BatchingMode
import androidx.health.services.client.data.DataType
import androidx.health.services.client.data.ExerciseConfig
import androidx.health.services.client.data.ExerciseLapSummary
import androidx.health.services.client.data.ExerciseTrackedStatus
import androidx.health.services.client.data.ExerciseType
import androidx.health.services.client.data.ExerciseUpdate
import com.hassan.spotter.wear.core.CardioRun
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull
import java.time.Instant

/**
 * Records the workout the way the watch's own exercise app does: one Health Services exercise that keeps the sensors on, with heart rate and
 * calories. Health Connect lives on the phone, so what was recorded is sent there to be saved.
 */
class Recorder(private val context: Context) {
    enum class State { Idle, Starting, Running, Paused, Ending }

    var onHeart: (List<Pair<Long, Double>>) -> Unit = {}
    var onEnergy: (Double) -> Unit = {}
    var onDistance: (Double) -> Unit = {}
    var onState: (State) -> Unit = {}

    private val client by lazy { HealthServices.getClient(context).exerciseClient }
    private var ended: CompletableDeferred<Unit>? = null
    var state = State.Idle
        private set(value) {
            if (field != value) {
                field = value
                onState(value)
            }
        }

    val isRecording get() = state == State.Running || state == State.Paused

    private val callback = object : ExerciseUpdateCallback {
        override fun onExerciseUpdateReceived(update: ExerciseUpdate) = take(update)
        override fun onLapSummaryReceived(lapSummary: ExerciseLapSummary) {}
        override fun onRegistered() {}
        override fun onRegistrationFailed(throwable: Throwable) {
            Log.w(PhoneLink.TAG, "no exercise updates", throwable)
        }
        override fun onAvailabilityChanged(dataType: DataType<*, *>, availability: Availability) {}
    }

    /** False when the sensors are not there or not allowed. [frequent]: heart rate every few seconds with the screen off too, which costs battery.
     * [run]: a cardio session, recorded as its own type and with distance where the watch can tell it. */
    suspend fun start(frequent: Boolean, run: CardioRun? = null): Boolean {
        if (state != State.Idle || missing(context, SENSORS).size == SENSORS.size) return false
        state = State.Starting
        return try {
            val can = client.getCapabilitiesAsync().await()
            val type = typeOf(run).takeIf { it in can.supportedExerciseTypes } ?: ExerciseType.WORKOUT
            val offered = can.getExerciseTypeCapabilities(type).supportedDataTypes
            val wanted = buildSet<DataType<*, *>> {
                if (missing(context, listOf(HEART)).isEmpty()) add(DataType.HEART_RATE_BPM)
                if (missing(context, listOf(Manifest.permission.ACTIVITY_RECOGNITION)).isEmpty()) {
                    add(DataType.CALORIES_TOTAL)
                    if (run != null) add(DataType.DISTANCE_TOTAL)
                }
            }.intersect(offered)
            if (wanted.isEmpty()) throw IllegalStateException("this watch measures neither heart rate nor calories")
            val config = ExerciseConfig.builder(type).setDataTypes(wanted).setIsAutoPauseAndResumeEnabled(false).setIsGpsEnabled(false)
            if (frequent && BatchingMode.HEART_RATE_5_SECONDS in can.supportedBatchingModeOverrides) config.setBatchingModeOverrides(setOf(BatchingMode.HEART_RATE_5_SECONDS))
            client.setUpdateCallback(callback)
            client.startExerciseAsync(config.build()).await()
            state = State.Running
            true
        } catch (e: Exception) {
            Log.w(PhoneLink.TAG, "could not record", e)
            state = State.Idle
            false
        }
    }

    /** Battery saver was switched in the middle. */
    suspend fun setFrequent(on: Boolean) {
        if (!isRecording) return
        runCatching {
            if (BatchingMode.HEART_RATE_5_SECONDS !in client.getCapabilitiesAsync().await().supportedBatchingModeOverrides) return
            client.overrideBatchingModesForActiveExerciseAsync(if (on) setOf(BatchingMode.HEART_RATE_5_SECONDS) else emptySet()).await()
        }
    }

    /** Takes up the exercise that was running when the app was closed. */
    suspend fun recover(): Boolean {
        if (state != State.Idle) return false
        return try {
            if (client.getCurrentExerciseInfoAsync().await().exerciseTrackedStatus != ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS) return false
            client.setUpdateCallback(callback)
            state = State.Running
            true
        } catch (e: Exception) {
            false
        }
    }

    suspend fun pause() {
        runCatching { client.pauseExerciseAsync().await() }
    }

    suspend fun resume() {
        runCatching { client.resumeExerciseAsync().await() }
    }

    /** Ends the recording; the last readings have arrived through [onHeart] and [onEnergy] when this returns. */
    suspend fun finish() {
        if (!isRecording) return
        state = State.Ending
        val end = CompletableDeferred<Unit>().also { ended = it }
        try {
            runCatching { client.flushAsync().await() }
            client.endExerciseAsync().await()
            withTimeoutOrNull(4000) { end.await() }
        } catch (e: Exception) {
            Log.w(PhoneLink.TAG, "could not end the exercise", e)
        }
        ended = null
        runCatching { client.clearUpdateCallbackAsync(callback).await() }
        state = State.Idle
    }

    private fun take(u: ExerciseUpdate) {
        val boot = Instant.ofEpochMilli(System.currentTimeMillis() - SystemClock.elapsedRealtime())
        val heart = u.latestMetrics.getData(DataType.HEART_RATE_BPM).map { it.getTimeInstant(boot).toEpochMilli() to it.value }
        if (heart.isNotEmpty()) onHeart(heart)
        u.latestMetrics.getData(DataType.CALORIES_TOTAL)?.let { onEnergy(it.total) }
        u.latestMetrics.getData(DataType.DISTANCE_TOTAL)?.let { onDistance(it.total) }
        val s = u.exerciseStateInfo.state
        when {
            s.isEnded -> {
                ended?.complete(Unit)
                // Another app began a workout, or the system ended this one: what was measured stays with the workout.
                if (isRecording) state = State.Idle
            }
            s.isPaused -> if (state == State.Running) state = State.Paused
            else -> if (state == State.Paused) state = State.Running
        }
    }

    companion object {
        val HEART = if (Build.VERSION.SDK_INT >= 36) "android.permission.health.READ_HEART_RATE" else Manifest.permission.BODY_SENSORS
        val SENSORS = listOf(HEART, Manifest.permission.ACTIVITY_RECOGNITION)

        /** Asked together at the first workout. */
        val ALL = SENSORS + if (Build.VERSION.SDK_INT >= 33) listOf(Manifest.permission.POST_NOTIFICATIONS) else emptyList()

        private fun typeOf(run: CardioRun?) = when (run?.activity) {
            null -> ExerciseType.STRENGTH_TRAINING
            "running" -> if (run.indoor) ExerciseType.RUNNING_TREADMILL else ExerciseType.RUNNING
            "cycling" -> if (run.indoor) ExerciseType.BIKING_STATIONARY else ExerciseType.BIKING
            "elliptical" -> ExerciseType.ELLIPTICAL
            "stairs" -> ExerciseType.STAIR_CLIMBING_MACHINE
            else -> ExerciseType.WORKOUT
        }

        fun missing(context: Context, list: List<String>) = list.filter { context.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }
    }
}
