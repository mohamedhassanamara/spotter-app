package com.hassan.spotter.wear.core

import kotlinx.serialization.Serializable
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** The workout's heart rate as it comes in: the live graph, the average and highest, the time in each zone, and what the phone gets. */
@Serializable
data class HeartLog(
    /** Milliseconds and beats per minute. */
    val times: List<Long> = emptyList(),
    val beats: List<Double> = emptyList(),
    val zoneSeconds: List<Double> = listOf(0.0, 0.0, 0.0, 0.0, 0.0),
) {
    val latest get() = beats.lastOrNull()
    val highest get() = beats.maxOrNull()
    val average get() = if (beats.isEmpty()) null else beats.average()
    val first get() = times.firstOrNull()

    /** The same log with the readings that make sense added: newer than the last, and a heart rate a person can have. */
    fun plus(readings: List<Pair<Long, Double>>, zones: List<Int>): HeartLog {
        val t = times.toMutableList()
        val b = beats.toMutableList()
        val z = zoneSeconds.toMutableList()
        for ((at, bpm) in readings) {
            val before = t.lastOrNull()
            if (bpm <= 20 || bpm >= 260 || (before != null && at <= before)) continue
            if (before != null && at - before <= GAP) zone(b.last(), zones)?.let { z[it - 1] += (at - before) / 1000.0 }
            t += at
            b += bpm
        }
        return if (t.size == times.size) this else HeartLog(t, b, z)
    }

    /** Where a graph starts: the first reading, or [window] back when that is later. */
    fun graphStart(now: Long, window: Long = 1_200_000) = max(first ?: 0, now - window)

    /** The heart rate in [count] even steps between two moments; 0 where nothing was measured. */
    fun steps(from: Long, to: Long, count: Int = 90): List<Int> {
        val span = to - from
        if (span <= 0 || count <= 0 || times.isEmpty()) return emptyList()
        val n = min(count, max(2, (span / 5000).toInt()))
        val sum = DoubleArray(n)
        val hits = IntArray(n)
        times.forEachIndexed { j, t ->
            val i = if (t < from) -1 else min(n - 1, ((t - from).toDouble() / span * n).toInt())
            if (i >= 0) {
                sum[i] += beats[j]
                hits[i]++
            }
        }
        return List(n) { if (hits[it] == 0) 0 else (sum[it] / hits[it]).roundToInt() }
    }

    /** One reading every [every] seconds for Health Connect: seconds since the one before and beats per minute, in turn. */
    fun compact(until: Long, every: Int = 5): List<Int> {
        val start = first ?: return emptyList()
        val out = mutableListOf<Int>()
        var second = 0L
        times.forEachIndexed { i, t ->
            val at = (t - start) / 1000
            if (t <= until && (i == 0 || at - second >= every)) {
                out += (at - second).toInt()
                out += beats[i].roundToInt()
                second = at
            }
        }
        return out
    }

    companion object {
        /** A longer silence than this is a gap: it counts for no zone. */
        const val GAP = 20_000L

        /** 1–5, or null below zone 1 and without zones. */
        fun zone(bpm: Double, zones: List<Int>): Int? =
            if (zones.size != 5) null else zones.indexOfLast { bpm >= it }.takeIf { it >= 0 }?.plus(1)
    }
}

/** Battery saving in a workout. It is on exactly while a workout runs and either the setting or the watch's own Battery Saver asks for it; there is
 * nothing to switch back afterwards because it is worked out, never stored. */
data class BatterySaver(val wanted: Boolean, val lowPower: Boolean, val inWorkout: Boolean) {
    val isOn get() = inWorkout && (wanted || lowPower)

    /** Milliseconds between two heart-rate messages to the phone. */
    val beatEvery get() = if (isOn) 60_000L else 10_000L

    /** Is it time to tell the phone? [since]: milliseconds after the last message; [fresh]: a reading it has not heard of. In cardio the phone shows the
     * heart rate to run by, so every reading goes out as it comes, battery saver or not, and a sign of life in between. */
    fun beatDue(cardio: Boolean, since: Long, fresh: Boolean) = if (cardio) (fresh && since >= 800) || since >= 5000 else since >= beatEvery

    /** Readings every few seconds with the screen off too. Cardio always needs them. */
    fun frequent(cardio: Boolean) = cardio || !isOn
    val showsGraph get() = !isOn
    val animates get() = !isOn
}
