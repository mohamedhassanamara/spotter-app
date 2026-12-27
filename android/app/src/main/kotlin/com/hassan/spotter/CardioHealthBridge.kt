package com.hassan.spotter

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.HealthConnectFeatures
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.RestingHeartRateRecord
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.Vo2MaxRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.time.Instant
import kotlin.reflect.KClass

/**
 * Android side of the `spotter/cardio_health` channel (the iOS side is CardioHealthBridge.swift): VO2 max, resting heart rate,
 * heart-rate samples and exercise sessions from Health Connect, read-only. Health Connect has no walking heart-rate average,
 * heart-rate recovery or date of birth / sex, so those answer empty and the app uses the values entered in Settings.
 */
class CardioHealthBridge(
    private val context: Context,
    messenger: BinaryMessenger,
    private val permissionLauncher: () -> ActivityResultLauncher<Set<String>>?,
) {
    private val channel = MethodChannel(messenger, "spotter/cardio_health")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var pendingPermission: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result -> handle(call, result) }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        scope.cancel()
    }

    private val client: HealthConnectClient?
        get() = if (HealthConnectClient.getSdkStatus(context) == HealthConnectClient.SDK_AVAILABLE) HealthConnectClient.getOrCreate(context) else null

    private fun readPermissions(client: HealthConnectClient): Set<String> {
        val types: List<KClass<out Record>> = listOf(
            Vo2MaxRecord::class, RestingHeartRateRecord::class, HeartRateRecord::class,
            ExerciseSessionRecord::class, DistanceRecord::class, ActiveCaloriesBurnedRecord::class,
        )
        val out = types.map { HealthPermission.getReadPermission(it) }.toMutableSet()
        if (client.features.getFeatureStatus(HealthConnectFeatures.FEATURE_READ_HEALTH_DATA_HISTORY) ==
            HealthConnectFeatures.FEATURE_STATUS_AVAILABLE
        ) out.add(HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY)
        return out
    }

    /** The Health Connect permission screen answered (see MainActivity). */
    fun onPermissionResult(granted: Set<String>) {
        val r = pendingPermission ?: return
        pendingPermission = null
        r.success(granted.isNotEmpty())
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        // Opening settings works even without Health Connect (it then opens the Play Store page / the app's own page).
        when (call.method) {
            "openHealthSettings" -> return result.success(openHealthSettings())
            "openAppSettings" -> return result.success(
                start(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
            )
        }
        val hc = client
        if (hc == null) {
            result.error("unavailable", "Health Connect unavailable", null)
            return
        }
        val from = (call.argument<Number>("from"))?.toLong()?.let { Instant.ofEpochMilli(it) }
        val to = (call.argument<Number>("to"))?.toLong()?.let { Instant.ofEpochMilli(it) }
        when (call.method) {
            "requestAuthorization" -> scope.launch {
                val wanted = readPermissions(hc)
                val granted = runCatching { hc.permissionController.getGrantedPermissions() }.getOrDefault(emptySet())
                val launcher = permissionLauncher()
                if (granted.containsAll(wanted) || launcher == null || pendingPermission != null) {
                    result.success(granted.isNotEmpty())
                } else {
                    pendingPermission = result
                    launcher.launch(wanted)
                }
            }
            // Heart rate and calories from a Wear OS watch (Settings → Watch asks for it).
            "canSaveWatch" -> scope.launch {
                result.success(runCatching { hc.permissionController.getGrantedPermissions() }.getOrDefault(emptySet()).containsAll(watchWrites))
            }
            "requestSaveWatch" -> {
                val launcher = permissionLauncher()
                if (launcher == null || pendingPermission != null) return result.success(false)
                pendingPermission = result
                launcher.launch(watchWrites)
            }
            "authStatus" -> scope.launch {
                val granted = runCatching { hc.permissionController.getGrantedPermissions() }.getOrDefault(emptySet())
                result.success(if (granted.containsAll(readPermissions(hc))) "unnecessary" else "shouldRequest")
            }
            "profile" -> result.success(emptyMap<String, Any>())
            "quantity" -> {
                if (from == null || to == null) return result.success(emptyList<Any>())
                when (call.argument<String>("type")) {
                    "vo2Max" -> safe(result) {
                        readAll(hc, Vo2MaxRecord::class, TimeRangeFilter.between(from, to)).map {
                            sample(it.time, it.time, it.vo2MillilitersPerMinuteKilogram)
                        }
                    }
                    "restingHr" -> safe(result) {
                        readAll(hc, RestingHeartRateRecord::class, TimeRangeFilter.between(from, to)).map {
                            sample(it.time, it.time, it.beatsPerMinute.toDouble())
                        }
                    }
                    else -> result.success(emptyList<Any>())
                }
            }
            "latest" -> {
                if (call.argument<String>("type") != "vo2Max") return result.success(null)
                safe(result) {
                    val page = hc.readRecords(
                        ReadRecordsRequest(Vo2MaxRecord::class, TimeRangeFilter.before(Instant.now()), ascendingOrder = false, pageSize = 1)
                    )
                    page.records.firstOrNull()?.let { sample(it.time, it.time, it.vo2MillilitersPerMinuteKilogram) }
                }
            }
            "hrSamples" -> {
                if (from == null || to == null) return result.success(emptyList<Any>())
                safe(result) { heartRate(hc, from, to) }
            }
            "workouts" -> {
                if (from == null || to == null) return result.success(emptyList<Any>())
                val withHr = call.argument<Boolean>("withHr") ?: false
                safe(result) {
                    readAll(hc, ExerciseSessionRecord::class, TimeRangeFilter.between(from, to))
                        .filter { kind(it.exerciseType) == "cardio" }
                        .map { s ->
                            val distance = runCatching {
                                hc.aggregate(AggregateRequest(setOf(DistanceRecord.DISTANCE_TOTAL), TimeRangeFilter.between(s.startTime, s.endTime)))[
                                    DistanceRecord.DISTANCE_TOTAL
                                ]?.inMeters
                            }.getOrNull()
                            mapOf(
                                "id" to s.metadata.id,
                                "type" to typeName(s.exerciseType),
                                "start" to s.startTime.toEpochMilli().toDouble(),
                                "end" to s.endTime.toEpochMilli().toDouble(),
                                "distanceM" to distance,
                                "indoor" to (s.exerciseType in indoorTypes),
                                "hr" to if (withHr) heartRate(hc, s.startTime, s.endTime) else emptyList<Any>(),
                            )
                        }
                }
            }
            "allWorkouts" -> {
                if (from == null || to == null) return result.success(emptyList<Any>())
                safe(result) {
                    readAll(hc, ExerciseSessionRecord::class, TimeRangeFilter.between(from, to)).map { s ->
                        val agg = runCatching {
                            hc.aggregate(
                                AggregateRequest(
                                    setOf(HeartRateRecord.BPM_AVG, ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL),
                                    TimeRangeFilter.between(s.startTime, s.endTime),
                                )
                            )
                        }.getOrNull()
                        mapOf(
                            "id" to s.metadata.id,
                            "type" to typeName(s.exerciseType),
                            "label" to (s.title?.takeIf { it.isNotBlank() } ?: typeLabel(s.exerciseType)),
                            "kind" to kind(s.exerciseType),
                            "start" to s.startTime.toEpochMilli().toDouble(),
                            "end" to s.endTime.toEpochMilli().toDouble(),
                            "avgHr" to agg?.get(HeartRateRecord.BPM_AVG)?.toDouble(),
                            "kcal" to agg?.get(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL)?.inKilocalories,
                            "source" to s.metadata.dataOrigin.packageName,
                        )
                    }.sortedBy { it["start"] as Double }
                }
            }
            else -> result.notImplemented()
        }
    }

    /** Health Connect's settings, where Spotter's permissions are (or its Play Store page when it is missing on Android 13 and older). */
    private fun openHealthSettings(): Boolean {
        if (HealthConnectClient.getSdkStatus(context) == HealthConnectClient.SDK_AVAILABLE) {
            if (start(Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS))) return true
        }
        return start(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=com.google.android.apps.healthdata")))
    }

    private fun start(intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: Exception) {
        false
    }

    /** Runs a read off the main thread's work and answers on it; a missing permission or any failure answers empty. */
    private fun safe(result: MethodChannel.Result, block: suspend () -> Any?) {
        scope.launch {
            val value = try {
                block()
            } catch (e: Exception) {
                android.util.Log.w("CardioHealth", "read failed: ${e.message}")
                null
            }
            result.success(value)
        }
    }

    private fun sample(from: Instant, to: Instant, value: Double) =
        mapOf("from" to from.toEpochMilli().toDouble(), "to" to to.toEpochMilli().toDouble(), "value" to value)

    private suspend fun heartRate(hc: HealthConnectClient, from: Instant, to: Instant): List<List<Double>> =
        readAll(hc, HeartRateRecord::class, TimeRangeFilter.between(from, to))
            .flatMap { it.samples }
            .filter { !it.time.isBefore(from) && !it.time.isAfter(to) }
            .sortedBy { it.time }
            .map { listOf(it.time.toEpochMilli().toDouble(), it.beatsPerMinute.toDouble()) }

    private suspend fun <T : Record> readAll(hc: HealthConnectClient, type: KClass<T>, range: TimeRangeFilter): List<T> {
        val out = mutableListOf<T>()
        var token: String? = null
        do {
            val page = hc.readRecords(ReadRecordsRequest(type, range, ascendingOrder = true, pageSize = 1000, pageToken = token))
            out.addAll(page.records)
            token = page.pageToken
        } while (token != null)
        return out
    }

    companion object {
        private val watchWrites = setOf(ExerciseSessionRecord::class, HeartRateRecord::class, TotalCaloriesBurnedRecord::class).map { HealthPermission.getWritePermission(it) }.toSet()

        private val strengthTypes = setOf(
            ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING,
            ExerciseSessionRecord.EXERCISE_TYPE_CALISTHENICS,
        )

        private val cardioTypes = setOf(
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL,
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY,
            ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL,
            ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING,
            ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE,
            ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            ExerciseSessionRecord.EXERCISE_TYPE_HIKING,
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER,
            ExerciseSessionRecord.EXERCISE_TYPE_ROWING,
            ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE,
            ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING,
            ExerciseSessionRecord.EXERCISE_TYPE_BOOT_CAMP,
        )

        private val indoorTypes = setOf(
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL,
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY,
            ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE,
            ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE,
            ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL,
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
        )

        fun kind(t: Int) = when (t) {
            in strengthTypes -> "strength"
            in cardioTypes -> "cardio"
            else -> "other"
        }

        fun typeName(t: Int) = when (t) {
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING, ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL -> "running"
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING, ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY -> "cycling"
            ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL -> "elliptical"
            ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING, ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE -> "stairs"
            ExerciseSessionRecord.EXERCISE_TYPE_WALKING -> "walking"
            ExerciseSessionRecord.EXERCISE_TYPE_HIKING -> "hiking"
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL, ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "swimming"
            ExerciseSessionRecord.EXERCISE_TYPE_ROWING, ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE -> "rowing"
            ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING, ExerciseSessionRecord.EXERCISE_TYPE_BOOT_CAMP -> "hiit"
            in strengthTypes -> "strength"
            else -> "other"
        }

        fun typeLabel(t: Int) = when (t) {
            ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING -> "Strength Training"
            ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING -> "Weightlifting"
            ExerciseSessionRecord.EXERCISE_TYPE_CALISTHENICS -> "Calisthenics"
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING -> "Running"
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL -> "Treadmill Running"
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING -> "Cycling"
            ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY -> "Stationary Bike"
            ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL -> "Elliptical"
            ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING, ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE -> "Stair Climbing"
            ExerciseSessionRecord.EXERCISE_TYPE_WALKING -> "Walking"
            ExerciseSessionRecord.EXERCISE_TYPE_HIKING -> "Hiking"
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL, ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "Swimming"
            ExerciseSessionRecord.EXERCISE_TYPE_ROWING, ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE -> "Rowing"
            ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING -> "HIIT"
            ExerciseSessionRecord.EXERCISE_TYPE_BOOT_CAMP -> "Boot Camp"
            ExerciseSessionRecord.EXERCISE_TYPE_YOGA -> "Yoga"
            ExerciseSessionRecord.EXERCISE_TYPE_PILATES -> "Pilates"
            ExerciseSessionRecord.EXERCISE_TYPE_DANCING -> "Dance"
            else -> "Workout"
        }
    }
}
