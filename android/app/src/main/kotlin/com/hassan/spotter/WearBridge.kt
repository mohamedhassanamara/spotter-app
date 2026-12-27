package com.hassan.spotter

import android.content.Context
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ExerciseSegment
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.Energy
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.ZoneId

/**
 *   channel `spotter/watch`         status · push{live, plan?} · inbox · ack{ids} · launch · save{…}
 *   events  `spotter/watch/events`  {type: status, …} · {type: inbox} · {type: beat, …} · {type: hello}
 *
 * The same as the iPhone's (WatchBridge.swift), and `save`: the watch cannot write to Health Connect, so the phone does it.
 */
class WearBridge(private val context: Context, messenger: BinaryMessenger) {
    private val hub = WearHub.of(context)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val channel = MethodChannel(messenger, "spotter/watch")
    private val events = EventChannel(messenger, "spotter/watch/events")
    private var mine: ((Map<String, Any?>) -> Unit)? = null

    init {
        channel.setMethodCallHandler(::handle)
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                val l: (Map<String, Any?>) -> Unit = { sink.success(it) }
                mine = l
                hub.listener = l
                l(hub.statusEvent())
                l(mapOf("type" to "inbox"))
            }

            override fun onCancel(arguments: Any?) = quiet()
        })
    }

    private fun quiet() {
        if (hub.listener === mine) hub.listener = null
        mine = null
    }

    fun dispose() {
        quiet()
        channel.setMethodCallHandler(null)
        events.setStreamHandler(null)
        scope.cancel()
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(hub.statusMap())
            "push" -> {
                hub.push(call.argument("live"), call.argument("plan"))
                result.success(null)
            }
            "inbox" -> result.success(hub.inbox())
            "ack" -> {
                hub.ack(call.argument<List<String>>("ids").orEmpty().toSet())
                result.success(null)
            }
            "launch" -> hub.launchWatch { result.success(it) }
            "save" -> scope.launch {
                result.success(
                    try {
                        save(call)
                    } catch (e: Exception) {
                        Log.w(WearHub.TAG, "could not save the workout to Health Connect", e)
                        false
                    }
                )
            }
            else -> result.notImplemented()
        }
    }

    /**
     * One workout as a watch's own exercise app would leave it: the session with its parts, the heart rate and the calories. What Spotter may not
     * write is left out. The ids are fixed, so a workout that arrives twice is still one.
     */
    private suspend fun save(call: MethodCall): Boolean {
        if (HealthConnectClient.getSdkStatus(context) != HealthConnectClient.SDK_AVAILABLE) return false
        val hc = HealthConnectClient.getOrCreate(context)
        val granted = hc.permissionController.getGrantedPermissions()
        if (HealthPermission.getWritePermission(ExerciseSessionRecord::class) !in granted) return false
        val start = Instant.ofEpochMilli(call.argument<Number>("start")!!.toLong())
        val end = Instant.ofEpochMilli(call.argument<Number>("end")!!.toLong())
        if (!end.isAfter(start)) return false
        val zone = ZoneId.systemDefault().rules
        val id = "spotter-${start.toEpochMilli()}"
        fun meta(kind: String) = Metadata.activelyRecorded(Device(type = Device.TYPE_WATCH), "$id-$kind", 1)
        val parts = call.argument<List<Map<String, Number>>>("parts").orEmpty()
            .map { Triple(Instant.ofEpochMilli(it["from"]!!.toLong()), Instant.ofEpochMilli(it["to"]!!.toLong()), it["reps"]?.toInt() ?: 0) }
            .filter { (a, b) -> !a.isBefore(start) && !b.isAfter(end) && b.isAfter(a) }
        val records = mutableListOf<Record>(
            ExerciseSessionRecord(
                startTime = start, startZoneOffset = zone.getOffset(start), endTime = end, endZoneOffset = zone.getOffset(end), metadata = meta("workout"),
                exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING, title = call.argument("title"),
                segments = parts.map { (a, b, reps) -> ExerciseSegment(a, b, ExerciseSegment.EXERCISE_SEGMENT_TYPE_WEIGHTLIFTING, reps) },
            )
        )
        val samples = call.argument<List<List<Number>>>("beats").orEmpty()
            .map { HeartRateRecord.Sample(Instant.ofEpochMilli(it[0].toLong()), it[1].toLong()) }
            .filter { !it.time.isBefore(start) && it.time.isBefore(end) && it.beatsPerMinute in 1..300 }
        if (samples.isNotEmpty() && HealthPermission.getWritePermission(HeartRateRecord::class) in granted) {
            records += HeartRateRecord(start, zone.getOffset(start), end, zone.getOffset(end), samples, meta("heart"))
        }
        val kcal = call.argument<Number>("kcal")?.toDouble() ?: 0.0
        if (kcal > 0 && HealthPermission.getWritePermission(TotalCaloriesBurnedRecord::class) in granted) {
            records += TotalCaloriesBurnedRecord(start, zone.getOffset(start), end, zone.getOffset(end), Energy.kilocalories(kcal), meta("energy"))
        }
        hc.insertRecords(records)
        return true
    }
}
