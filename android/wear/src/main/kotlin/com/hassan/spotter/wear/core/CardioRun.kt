package com.hassan.spotter.wear.core

import kotlinx.serialization.Serializable
import java.util.UUID
import kotlin.math.max

// A cardio session, the same as lib/features/cardio/domain/cardio_run.dart and the Apple Watch app's Core/CardioRun.swift: where it stands follows
// from the clock, the pauses and the skips, so the phone and the watch show the same second without talking to each other.

@Serializable
data class RunStep(
    /** warmup, steady, work, recovery, cooldown */
    val k: String,
    val s: Int,
    val z: Int,
    val n: String,
    /** The heart-rate range; null when the step goes by effort. */
    val lo: Int? = null,
    val hi: Int? = null,
) {
    /** Only the work is judged for being too low: nobody has to be in the zone while warming up. */
    val isWork get() = k == "work" || k == "steady"

    fun pace(bpm: Double?): RunPace = when {
        bpm == null || bpm <= 0 || lo == null || hi == null -> RunPace.None
        bpm > hi -> RunPace.High
        bpm < lo && isWork -> RunPace.Low
        else -> RunPace.Right
    }
}

/** How the heart rate stands to the step's range. */
enum class RunPace { None, Low, Right, High }

data class RunPosition(
    val index: Int,
    val step: RunStep,
    val secondsIn: Int,
    val secondsLeft: Int,
    val next: RunStep? = null,
    /** Every step is done, this many seconds ago. */
    val over: Int? = null,
) {
    val isOver get() = over != null
}

@Serializable
data class CardioRun(
    val id: String,
    val key: String? = null,
    val title: String,
    /** running, cycling, elliptical, stairs: the exercise type in Health Connect. */
    val activity: String,
    val indoor: Boolean,
    val steps: List<RunStep>,
    val startedAt: Long,
    val pausedAt: Long? = null,
    val pausedMs: Long = 0,
    /** Seconds of the plan that were skipped. */
    val skipped: Int = 0,
    val option: String? = null,
    val machine: String? = null,
    /** Where zones 1–5 begin on this machine. */
    val zones: List<Int> = emptyList(),
) {
    val isPaused get() = pausedAt != null
    val total get() = steps.sumOf { it.s }

    /** Below zone 1 counts as zone 1, as on the phone. */
    val bounds get() = if (zones.size == 5) listOf(0) + zones.drop(1) else zones

    /** Seconds moved so far, pauses left out. */
    fun active(now: Long): Int = max(0, ((pausedAt ?: now) - startedAt - pausedMs) / 1000).toInt()

    fun at(now: Long): RunPosition = position(active(now) + skipped)

    /** Which round of the intervals step [index] belongs to, its recovery included, and of how many; null outside them. As on the phone. */
    fun round(index: Int): Pair<Int, Int>? {
        val work = steps.indices.filter { steps[it].k == "work" }
        if (work.size < 2 || index < work[0] || steps[index].k !in listOf("work", "recovery")) return null
        return work.count { it <= index } to work.size
    }

    fun position(t: Int): RunPosition {
        var start = 0
        steps.forEachIndexed { i, s ->
            if (t < start + s.s) return RunPosition(i, s, t - start, start + s.s - t, steps.getOrNull(i + 1))
            start += s.s
        }
        val last = steps.lastOrNull() ?: RunStep("steady", 0, 2, "Easy")
        return RunPosition(max(0, steps.lastIndex), last, last.s, 0, over = t - start)
    }

    /** When it ended if it is ended now: a session left paused ended when the pause began. */
    fun end(now: Long): Long = pausedAt ?: now

    fun pause(at: Long) = if (isPaused) this else copy(pausedAt = max(at, startedAt))
    fun resume(at: Long) = pausedAt?.let { copy(pausedAt = null, pausedMs = pausedMs + max(0, at - it)) } ?: this
    fun skip(seconds: Int) = copy(skipped = skipped + max(0, seconds))

    companion object {
        /** Under this it was a false start: nothing is kept. */
        const val LEAST = 60
    }
}

// ---- what can be started here ----

@Serializable
data class Machine(
    val id: String,
    val label: String,
    val activity: String,
    val indoor: Boolean,
    /** Beats lower than running for the same effort. */
    val offset: Int = 0,
    /** Named in the person's plan. */
    val plan: Boolean = false,
    val run: Boolean = false,
)

/** One way to do a session. Its heart rates are those of running. */
@Serializable
data class RunOption(val id: String, val label: String, val title: String, val machineTitle: String, val steps: List<RunStep>) {
    val minutes get() = steps.sumOf { it.s } / 60

    fun title(on: Machine) = if (on.run) title else machineTitle

    fun steps(on: Machine): List<RunStep> = steps.map { s ->
        s.copy(
            lo = s.lo?.minus(on.offset),
            hi = s.hi?.minus(on.offset),
            n = if (on.run) s.n else when (s.n) { "Run" -> "Faster"; "Walk" -> "Slower"; else -> s.n },
        )
    }
}

@Serializable
data class PlannedCardio(
    val key: String,
    val day: String,
    /** yyyy-MM-dd */
    val date: String,
    val machine: String,
    val pick: String? = null,
    val options: List<RunOption>? = null,
    /** The next one, which may be done on a day without a session. */
    val early: Boolean = false,
) {
    val picked get() = options?.firstOrNull { it.id == pick } ?: options?.firstOrNull()
}

/** A session of this week, to look at. */
@Serializable
data class CardioDay(
    val key: String,
    val day: String,
    val date: String,
    val title: String,
    val minutes: Int,
    val done: Boolean = false,
    val skipped: Boolean = false,
    val race: Boolean = false,
)

@Serializable
data class CardioPlan(
    val title: String? = null,
    val week: Week? = null,
    val days: List<CardioDay> = emptyList(),
    val doneToday: Boolean = false,
    /** The day the phone wrote this. */
    val date: String,
    val sessions: List<PlannedCardio> = emptyList(),
    val easy: List<RunOption> = emptyList(),
    val machines: List<Machine> = emptyList(),
    val zones: List<Int> = emptyList(),
) {
    @Serializable
    data class Week(val n: Int, val of: Int, val done: Int, val planned: Int)

    /** What can be done on [day]: today's first, then what is still open from before. */
    fun open(day: String): List<PlannedCardio> = sessions.filter { it.date <= day && !it.options.isNullOrEmpty() }.partition { it.date == day }.let { it.first + it.second }

    /** The session Start is for on [day]: what is open, else the next one when it may be done early. Null: an easy one. */
    fun offer(day: String): PlannedCardio? = open(day).firstOrNull()
        ?: if (doneToday && date == day) null else sessions.firstOrNull { it.early && it.date > day && !it.options.isNullOrEmpty() }

    /** What the week's list starts when [d] is tapped: any session still open; a race only from its day on. */
    fun startable(d: CardioDay, day: String): PlannedCardio? =
        if (d.done || d.skipped || (d.race && d.date > day)) null else sessions.firstOrNull { it.key == d.key && !it.options.isNullOrEmpty() }

    /** The easy session offered first. */
    val usual get() = easy.firstOrNull { it.id == "30" } ?: easy.firstOrNull()

    fun machine(id: String?) = machines.firstOrNull { it.id == id } ?: ordered.firstOrNull() ?: Machine("treadmill", "Treadmill", "running", indoor = true, run = true)

    /** The machines of the plan first. */
    val ordered get() = machines.filter { it.plan } + machines.filter { !it.plan }

    fun run(o: RunOption, on: Machine, key: String?, now: Long, id: String = "c-" + UUID.randomUUID()) = CardioRun(
        id = id, key = key, title = o.title(on), activity = on.activity, indoor = on.indoor, steps = o.steps(on), startedAt = now,
        option = if (key == null) null else o.id, machine = on.id, zones = zones.map { it - on.offset },
    )
}

/** A session in short: repeats of the same pair of steps are said once, with how many there are. */
fun List<RunStep>.short(): List<Pair<RunStep, Int>> = buildList {
    val all = this@short
    var i = 0
    while (i < all.size) {
        var n = 1
        while (i + 2 * n + 1 < all.size && all[i + 2 * n] == all[i] && all[i + 2 * n + 1] == all[i + 1]) n++
        add(all[i] to n)
        if (n > 1) add(all[i + 1] to n)
        i += if (n > 1) 2 * n else 1
    }
}

// ---- while it runs ----

/** How the heart rate kept to the plan: seconds with a range, in it, and over it. */
@Serializable
data class RunLog(
    val target: Double = 0.0,
    val inRange: Double = 0.0,
    val above: Double = 0.0,
    private val lastAt: Long? = null,
    private val lastBpm: Double = 0.0,
    private val step: Int? = null,
) {
    /** The time since the last reading belongs to that one and to the step it fell in. */
    fun plus(readings: List<Pair<Long, Double>>, run: CardioRun): RunLog = readings.fold(this) { log, (at, bpm) -> log.plus(at, bpm, run) }

    private fun plus(at: Long, bpm: Double, run: CardioRun): RunLog {
        if (bpm <= 20 || bpm >= 260 || (lastAt != null && at <= lastAt)) return this
        var t = target
        var i = inRange
        var a = above
        val s = step?.let(run.steps::getOrNull)
        if (lastAt != null && s != null && at - lastAt <= HeartLog.GAP) {
            val dt = (at - lastAt) / 1000.0
            val p = s.pace(lastBpm)
            // Warming up, walking and cooling down have nothing to hit: only the working steps count.
            if (p != RunPace.None && s.z >= 2) {
                t += dt
                // A hard step is met by going over it; only an easy one can be done too hard.
                if (p == RunPace.Right || (p == RunPace.High && s.z >= 3)) i += dt
                if (p == RunPace.High && s.z < 3) a += dt
            }
        }
        val p = run.at(at)
        return RunLog(t, i, a, at, bpm, if (p.isOver) null else p.index)
    }

    /** Nothing is counted across a pause. */
    fun pause() = copy(lastAt = null, step = null)
}

sealed interface RunCue {
    data class Step(val step: RunStep) : RunCue
    data object Tick : RunCue
    data object Slower : RunCue
    data object Faster : RunCue
    data object Done : RunCue
}

/**
 * What the watch says without being looked at: each new step, three taps before it, and when the heart rate has been out of the range for a while.
 * Quiet about the range in the first minute of a step and in short steps, because the heart answers late.
 */
@Serializable
data class RunCoach(
    private val index: Int? = null,
    private val over: Boolean = false,
    private val left: Int = 0,
    private val outSince: Int? = null,
    private val saidAt: Int? = null,
) {
    fun hear(run: CardioRun, bpm: Double?, now: Long): Pair<RunCoach, RunCue?> {
        if (run.isPaused) return this to null
        val p = run.at(now)
        val t = run.active(now)
        val first = index == null
        if (p.isOver) return copy(over = true, index = p.index) to if (over || first) null else RunCue.Done
        if (p.index != index) return RunCoach(index = p.index, over = over, left = p.secondsLeft) to if (first) null else RunCue.Step(p.step)
        val next = copy(left = p.secondsLeft)
        if (p.secondsLeft <= 3 && p.secondsLeft < left && p.step.s >= 10) return next to RunCue.Tick
        if (p.step.s < 120 || p.secondsIn < 60 || p.secondsLeft <= 10) return next.copy(outSince = null) to null
        val pace = p.step.pace(bpm)
        // Over a hard range is allowed; it is what hard is for.
        if (pace != RunPace.Low && !(pace == RunPace.High && p.step.z < 5)) return next.copy(outSince = null) to null
        val since = outSince ?: t
        if (t - since < 15 || (saidAt != null && t - saidAt < 45)) return next.copy(outSince = since) to null
        return next.copy(outSince = since, saidAt = t) to if (pace == RunPace.High) RunCue.Slower else RunCue.Faster
    }
}
