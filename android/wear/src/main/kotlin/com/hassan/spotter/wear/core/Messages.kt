package com.hassan.spotter.wear.core

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.UUID
import java.util.zip.DeflaterOutputStream
import java.util.zip.InflaterInputStream
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

// What the phone and the watch say to each other: the same names as lib/features/watch/domain/watch_protocol.dart and the Apple Watch app's
// Core/Messages.swift (docs/WATCH.md).

const val WATCH_PROTOCOL = 1

val json = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
    encodeDefaults = true
}

fun pack(text: String): ByteArray = ByteArrayOutputStream().also { out -> DeflaterOutputStream(out).use { it.write(text.toByteArray()) } }.toByteArray()
fun unpack(data: ByteArray): String = InflaterInputStream(ByteArrayInputStream(data)).use { it.readBytes().decodeToString() }

@Serializable
enum class SetKind {
    @SerialName("working") Working,
    @SerialName("warmup") Warmup,
    @SerialName("drop") Drop,
    @SerialName("myo") Myo,
    @SerialName("hold") Hold,
}

/** A set as the day's other plan has it ([WatchExercise.day]). [rest] only where it changes. */
@Serializable
data class OtherSet(val w: Double, val r: Int, val e: Int? = null, val rest: Int? = null)

@Serializable
data class WatchSet(
    /** The phone's id, or the shared name while it has none. */
    val k: String,
    /** The name both sides can work out: routine row, kind and number ("r12:s2"). */
    val a: String,
    val kind: SetKind = SetKind.Working,
    val w: Double,
    val r: Int,
    val min: Int? = null,
    val max: Int? = null,
    /** Reps left at the end: 0 (failure), 1, 2, 3 or more. Null where effort is not asked. */
    val e: Int? = null,
    /** The rest after it, in seconds. */
    val rest: Int = 0,
    val done: Boolean? = null,
    val at: Long? = null,
    /** Heavier than this and at fewer reps than [short] asks why. */
    val over: Double? = null,
    val short: Int? = null,
    /** Yellow and Red days: this set in the other plan. Null when it stays as it is. */
    val alt: OtherSet? = null,
    /** 1 = the drop that finishes a lighter set, 2 = its second half after a short pause. Both belong to the lighter plan only. */
    val half: Int? = null,
) {
    val isDone get() = done == true
    fun matches(key: String) = k == key || a == key
    fun needsReason(weight: Double, reps: Int): Boolean =
        kind == SetKind.Working && over != null && short != null && weight > over + 1e-6 && reps < short
}

@Serializable
data class Load(val w: Double, val r: Int)

@Serializable
data class WatchExercise(
    val k: String,
    val a: String,
    /** The library id. */
    val x: String,
    val n: String,
    val ss: String? = null,
    val tip: String? = null,
    val grid: List<Double> = emptyList(),
    val last: List<Load> = emptyList(),
    val sets: List<WatchSet>,
    /** A Yellow or Red day: "lighter", or "full" for last time's weights. Null when there is nothing to choose. */
    val day: String? = null,
) {
    val isDone get() = sets.none { !it.isDone }

    /** Open sets can still go to the other plan. */
    val canSwitch get() = day != null && sets.any { !it.isDone && it.alt != null }
}

data class Position(val ex: Int, val set: Int)

@Serializable
data class WatchSession(
    val name: String,
    val sid: String? = null,
    /** The id the watch gave a workout it started. */
    val client: String? = null,
    val startedAt: Long? = null,
    val exercises: List<WatchExercise>,
    /** The order sets are done in, supersets alternating. */
    val order: List<String>,
    val restEnd: Long? = null,
    val restTotal: Int? = null,
    /** A cardio session: no exercises, but steps on a clock. */
    val run: CardioRun? = null,
) {
    constructor(run: CardioRun) : this(name = run.title, client = run.id, startedAt = run.startedAt, exercises = emptyList(), order = emptyList(), run = run)

    /** Something was done that is worth keeping. */
    fun isWorthKeeping(now: Long) = run?.let { it.active(now) >= CardioRun.LEAST } ?: (doneCount > 0)

    /** How the session is called in commands. */
    val id get() = client ?: sid ?: ""
    fun isCalled(key: String?) = key != null && (key == client || key == sid)
    val start get() = startedAt ?: 0L

    val sets get() = exercises.flatMap { it.sets }
    val workingSets get() = sets.filter { it.kind != SetKind.Warmup }
    val doneCount get() = workingSets.count { it.isDone }

    /** The open sets of a Yellow or Red day follow last time's weights; null when there is nothing left to choose. */
    val feelsGood: Boolean? get() = exercises.filter { it.canSwitch }.takeIf { it.isNotEmpty() }?.all { it.day == "full" }
    val volume get() = workingSets.filter { it.isDone && it.kind != SetKind.Hold }.sumOf { max(0.0, it.w) * it.r }
    val lastDone get() = sets.filter { it.isDone }.maxByOrNull { it.at ?: 0 }

    fun at(p: Position) = exercises[p.ex].sets[p.set]

    fun position(key: String): Position? {
        exercises.forEachIndexed { i, e ->
            val j = e.sets.indexOfFirst { it.matches(key) }
            if (j >= 0) return Position(i, j)
        }
        return null
    }

    /** The set to do next: the first open one after the last set done, else the first open one. */
    val nextKey: String?
        get() {
            val ordered = order.mapNotNull { key -> position(key)?.let(::at) }
            val latest = ordered.withIndex().filter { it.value.isDone }.maxByOrNull { it.value.at ?: 0 }?.index
            if (latest != null) ordered.drop(latest + 1).firstOrNull { !it.isDone }?.let { return it.k }
            return (ordered.firstOrNull { !it.isDone } ?: sets.firstOrNull { !it.isDone })?.k
        }

    /** "Set 2 of 4", "Warm-up 1 of 2", "Drop set". */
    fun label(p: Position): String {
        val all = exercises[p.ex].sets
        val s = all[p.set]
        return when (s.kind) {
            SetKind.Working, SetKind.Warmup -> {
                val n = all.take(p.set + 1).count { it.kind == s.kind }
                "${if (s.kind == SetKind.Warmup) "Warm-up" else "Set"} $n of ${all.count { it.kind == s.kind }}"
            }
            SetKind.Drop -> if (s.half == 2) "Go on, same weight" else "Drop set"
            SetKind.Myo -> "Myo-reps"
            SetKind.Hold -> "Hold"
        }
    }

    fun withSet(p: Position, change: (WatchSet) -> WatchSet): WatchSession = copy(
        exercises = exercises.mapIndexed { i, e -> if (i != p.ex) e else e.copy(sets = e.sets.mapIndexed { j, s -> if (j == p.set) change(s) else s }) },
    )

    /** From the first to the last set of each exercise in turn, as a health app shows the parts of a workout. */
    fun parts(end: Long): List<Part> {
        val done = exercises.flatMap { e -> e.sets.filter { it.isDone && it.at != null }.map { Triple(e.k, e.n, it) } }.sortedBy { it.third.at }
        val out = mutableListOf<Part>()
        var from = start
        var reps = 0
        done.forEachIndexed { i, (key, _, set) ->
            if (set.kind != SetKind.Hold) reps += set.r
            if (i == done.lastIndex || done[i + 1].first != key) {
                val at = set.at!!
                if (at > from && at <= end) out += Part(from, at, reps)
                from = max(from, at)
                reps = 0
            }
        }
        return out
    }
}

@Serializable
data class Part(val from: Long, val to: Long, val reps: Int)

@Serializable
data class Routine(val id: Int, val name: String, val minutes: Int = 0, val exercises: List<WatchExercise>, val order: List<String>) {
    val setCount get() = exercises.sumOf { e -> e.sets.count { it.kind != SetKind.Warmup } }
}

/** The app theme's colors, 0xAARRGGBB. */
@Serializable
data class ThemeColors(
    val accent: Long = 0xFF7EF29A,
    val onAccent: Long = 0xFF0B1A10,
    val warm: Long = 0xFFFFC145,
    val streak: Long = 0xFFFF8A3D,
    val dark: Boolean = true,
)

@Serializable
data class Plan(val v: Int = WATCH_PROTOCOL, val streak: StreakInfo? = null, val next: Int? = null, val routines: List<Routine> = emptyList(), val cardio: CardioPlan? = null) {
    /** The next workout first, then the others in their order. */
    val ordered get() = routines.filter { it.id == next } + routines.filter { it.id != next }
}

@Serializable
data class Reason(val id: String, val label: String)

/** How the last workout ended on the phone, and what it earned. */
@Serializable
data class Ending(
    val sid: String,
    val client: String? = null,
    val outcome: String,
    /** The phone waits for this watch's recording. */
    val rec: Boolean? = null,
    val end: Long? = null,
    val xp: Int? = null,
    val prs: Int? = null,
    val streak: Int? = null,
    val level: Int? = null,
    val rank: String? = null,
) {
    val finished get() = outcome == "finished"
}

@Serializable
data class LiveState(
    val v: Int = WATCH_PROTOCOL,
    val rev: Long = 0,
    val palette: ThemeColors? = null,
    val saver: Boolean = false,
    val haptics: Boolean = true,
    val follow: Boolean = true,
    val reasons: List<Reason> = emptyList(),
    /** The lower bound of heart-rate zones 1–5; empty when unknown. */
    val zones: List<Int> = emptyList(),
    val active: WatchSession? = null,
    val cardio: CardioRun? = null,
    val last: Ending? = null,
    val acked: List<String> = emptyList(),
)

@Serializable
enum class Op {
    @SerialName("start") Start,
    @SerialName("log") Log,
    @SerialName("unlog") Unlog,
    @SerialName("edit") Edit,
    @SerialName("addSet") AddSet,
    @SerialName("day") Day,
    @SerialName("rest") Rest,
    @SerialName("skipRest") SkipRest,
    @SerialName("finish") Finish,
    @SerialName("discard") Discard,
    @SerialName("recording") Recording,
    @SerialName("record") Record,
    @SerialName("setting") Setting,
    @SerialName("cardioStart") CardioStart,
    @SerialName("cardioPause") CardioPause,
    @SerialName("cardioResume") CardioResume,
    @SerialName("cardioSkip") CardioSkip,
    @SerialName("cardioFinish") CardioFinish,
    @SerialName("cardioDiscard") CardioDiscard,
}

/** Something done on the watch, on its way to the phone. */
@Serializable
data class Command(
    val op: Op,
    val sid: String? = null,
    val id: String = UUID.randomUUID().toString(),
    val seq: Int = 0,
    val at: Long = 0,
    val client: String? = null,
    val routine: Int? = null,
    val name: String? = null,
    val set: String? = null,
    val ex: String? = null,
    val x: String? = null,
    val kind: SetKind? = null,
    val w: Double? = null,
    val r: Int? = null,
    val e: Int? = null,
    val why: String? = null,
    val by: Int? = null,
    val rec: Boolean? = null,
    val saver: Boolean? = null,
    /** [Op.Day]: last time's weights (true) or the lighter plan; of exercise [ex], or of all. */
    val full: Boolean? = null,
    val run: CardioRun? = null,
    // What was recorded. Wear OS has no Health Connect of its own, so the whole of it goes to the phone, which saves it.
    val saved: Boolean? = null,
    val avg: Int? = null,
    val max: Int? = null,
    val kcal: Int? = null,
    val secs: Int? = null,
    val hr: List<Int>? = null,
    val zones: List<Int>? = null,
    /** Heart rate for Health Connect: when the first reading was, then seconds since the one before and beats per minute, in turn. */
    val beatsFrom: Long? = null,
    val beats: List<Int>? = null,
    val parts: List<Part>? = null,
    val metres: Int? = null,
    /** Seconds with a heart-rate range, in it, and over it. */
    val tgt: Int? = null,
    @SerialName("in") val within: Int? = null,
    val abv: Int? = null,
)

@Serializable
data class Commands(val commands: List<Command>)

@Serializable
data class Beat(val sid: String, val kcal: Int, val zone: Int, val hr: Int? = null, val m: Int? = null)

/** How hard it was, 1–10, from the effort of its working sets. */
val WatchSession.effortScore: Int?
    get() {
        val e = sets.filter { it.isDone && it.kind == SetKind.Working }.mapNotNull { it.e }
        return if (e.isEmpty()) null else e.map { 10.0 - min(it, 3) }.average().roundToInt().coerceIn(1, 10)
    }
