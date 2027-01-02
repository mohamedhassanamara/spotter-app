package com.hassan.spotter.wear.core

import kotlinx.serialization.Serializable
import java.util.Locale
import java.util.UUID
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/**
 * The watch's view of the workout: the phone's last word, with everything done here since then on top. Pure logic, written to disk after every
 * change (the Apple Watch app's Core/Deck.swift has the same rules and the same tests).
 *
 * There is one rule: what is on screen = the phone's state + the commands it has not confirmed. A set logged here shows at once, survives the
 * phone being away for the whole workout, and is never counted twice, because a confirmed command leaves the queue in the same message that
 * brings its result.
 */
@Serializable
data class Deck(
    val live: LiveState = LiveState(),
    val plan: Plan? = null,
    /** A workout started here that the phone has not taken over yet. */
    val local: WatchSession? = null,
    val outbox: List<Command> = emptyList(),
    val seq: Int = 0,
) {
    // ---- reading ----

    val session: WatchSession?
        get() {
            var s = local ?: live.active ?: live.cardio?.let(::WatchSession) ?: return null
            for (c in outbox) {
                if (!s.isCalled(c.sid)) continue
                if (c.op in ENDS) return null
                s = s.after(c)
            }
            return s
        }

    /** How the workout called [id] ended, if the phone ended it. */
    fun ending(id: String): Ending? = live.last?.takeIf { it.sid == id || it.client == id }

    val saver get() = outbox.lastOrNull { it.op == Op.Setting }?.saver ?: live.saver

    // ---- the phone's word ----

    /** Takes a newer state; null for one that is older (arrived late) or from a newer version of the app. */
    fun receive(state: LiveState): Deck? {
        if (state.v > WATCH_PROTOCOL || state.rev <= live.rev) return null
        val acked = state.acked.toSet()
        // The phone knows the workout started here: from now on it is the phone's.
        val taken = local != null && (
            outbox.any { (it.op == Op.Start || it.op == Op.CardioStart) && it.client == local.client && it.id in acked } ||
                state.active?.client == local.client || state.cardio?.id == local.client || state.last?.client == local.client
            )
        return copy(live = state, outbox = outbox.filter { it.id !in acked }, local = if (taken) null else local)
    }

    fun receive(plan: Plan): Deck = if (plan.v <= WATCH_PROTOCOL) copy(plan = plan) else this

    // ---- what is done here ----

    fun add(command: Command, now: Long): Deck {
        val c = command.copy(seq = seq + 1, at = now)
        // Only the last word on a set's numbers matters.
        val kept = when (c.op) {
            Op.Edit -> outbox.filterNot { it.op == Op.Edit && it.set == c.set && it.sid == c.sid }
            Op.Setting -> outbox.filterNot { it.op == Op.Setting }
            else -> outbox
        }
        return copy(outbox = kept + c, seq = seq + 1)
    }

    fun start(routine: Routine, now: Long): Deck? {
        if (session != null) return null
        val client = UUID.randomUUID().toString()
        return add(Command(Op.Start, client = client, routine = routine.id, name = routine.name), now)
            .copy(local = WatchSession(name = routine.name, client = client, startedAt = now, exercises = routine.exercises, order = routine.order))
    }

    /** Starts a cardio session here. */
    fun start(run: CardioRun, now: Long): Deck? =
        if (session != null) null else add(Command(Op.CardioStart, run.id, client = run.id, run = run), now).copy(local = WatchSession(run))

    fun pauseRun(now: Long): Deck = session?.takeIf { it.run?.isPaused == false }?.let { add(Command(Op.CardioPause, it.id), now) } ?: this
    fun resumeRun(now: Long): Deck = session?.takeIf { it.run?.isPaused == true }?.let { add(Command(Op.CardioResume, it.id), now) } ?: this

    /** On to the next step; null when there is none left. */
    fun skipStep(now: Long): Deck? {
        val s = session ?: return null
        val p = s.run?.at(now)?.takeIf { !it.isOver } ?: return null
        return add(Command(Op.CardioSkip, s.id, by = p.secondsLeft), now)
    }

    /** Null when the set is not there or already logged. */
    fun log(key: String, weight: Double, reps: Int, effort: Int?, why: String? = null, now: Long): Deck? {
        val s = session ?: return null
        val p = s.position(key) ?: return null
        val ex = s.exercises[p.ex]
        val set = ex.sets[p.set]
        if (set.isDone) return null
        return copy(outbox = outbox.filterNot { it.op == Op.Edit && it.set == set.k }).add(
            Command(Op.Log, s.id, set = set.k, ex = ex.k, x = ex.x, kind = set.kind, w = weight, r = reps, e = if (set.e == null) null else effort, why = why),
            now,
        )
    }

    fun edit(key: String, weight: Double, reps: Int, effort: Int?, now: Long): Deck {
        val s = session ?: return this
        val set = s.position(key)?.let(s::at) ?: return this
        if (set.w == weight && set.r == reps && set.e == effort) return this
        return add(Command(Op.Edit, s.id, set = set.k, w = weight, r = reps, e = if (set.e == null) null else effort), now)
    }

    /** Takes back the last set logged; also returns its key. */
    fun undo(now: Long): Pair<Deck, String>? {
        val s = session ?: return null
        val last = s.lastDone ?: return null
        return add(Command(Op.Unlog, s.id, set = last.k), now) to last.k
    }

    fun addSet(exercise: Int, now: Long): Pair<Deck, String>? {
        val s = session ?: return null
        val ex = s.exercises.getOrNull(exercise) ?: return null
        val next = add(Command(Op.AddSet, s.id, ex = ex.k), now)
        return next.session?.exercises?.get(exercise)?.sets?.lastOrNull()?.let { next to it.k }
    }

    /** A Yellow or Red day to last time's weights, or back to the lighter plan: every exercise, or only [exercise]. */
    fun feelGood(full: Boolean, exercise: Int? = null, now: Long): Deck {
        val s = session?.takeIf { it.run == null } ?: return this
        return add(Command(Op.Day, s.id, ex = exercise?.let { (s.exercises.getOrNull(it) ?: return this).k }, full = full), now)
    }

    fun adjustRest(seconds: Int, now: Long): Deck {
        val s = session?.takeIf { it.restEnd != null } ?: return this
        return add(Command(Op.Rest, s.id, by = seconds), now)
    }

    fun skipRest(now: Long): Deck {
        val s = session?.takeIf { it.restEnd != null } ?: return this
        return add(Command(Op.SkipRest, s.id), now)
    }

    /** Ends the workout here. [recording]: this watch has its heart rate and calories. */
    fun finish(recording: Boolean, now: Long): Deck = session?.let { add(Command(if (it.run == null) Op.Finish else Op.CardioFinish, it.id, rec = recording), now) } ?: this
    fun discard(now: Long): Deck = session?.let { add(Command(if (it.run == null) Op.Discard else Op.CardioDiscard, it.id), now) } ?: this
    fun setSaver(on: Boolean, now: Long): Deck = copy(live = live.copy(saver = on)).add(Command(Op.Setting, saver = on), now)
}

private val ENDS = setOf(Op.Finish, Op.Discard, Op.CardioFinish, Op.CardioDiscard)

/** The workout with [c] carried out. */
private fun WatchSession.after(c: Command): WatchSession = when (c.op) {
    Op.Log -> {
        val p = c.set?.let(::position)
        if (p == null) this else {
            val rest = at(p).rest
            withSet(p) { it.written(c).copy(done = true, at = c.at) }.copy(restEnd = if (rest > 0) c.at + rest * 1000L else null, restTotal = rest.takeIf { it > 0 })
        }
    }
    Op.Edit -> c.set?.let(::position)?.let { p -> withSet(p) { it.written(c) } } ?: this
    Op.Unlog -> c.set?.let(::position)?.let { p -> withSet(p) { it.copy(done = false, at = null) }.copy(restEnd = null, restTotal = null) } ?: this
    Op.AddSet -> {
        val i = exercises.indexOfFirst { it.k == c.ex || it.a == c.ex }
        if (i < 0) this else {
            val e = exercises[i]
            val last = e.sets.lastOrNull { it.kind == SetKind.Working }
            val name = "${e.a}:s${e.sets.count { it.kind == SetKind.Working } + 1}"
            val added = WatchSet(
                k = name, a = name, w = last?.w ?: 0.0, r = last?.r ?: 8, min = last?.min, max = last?.max, e = last?.e ?: 2, rest = last?.rest ?: 90,
                over = last?.over, short = last?.short,
            )
            val at = e.sets.lastOrNull()?.let { before -> order.indexOfFirst(before::matches) } ?: -1
            copy(
                exercises = exercises.mapIndexed { j, x -> if (j == i) x.copy(sets = x.sets + added) else x },
                order = if (at < 0) order + name else order.take(at + 1) + name + order.drop(at + 1),
            )
        }
    }
    Op.Day -> {
        val full = c.full == true
        val to = if (full) "full" else "lighter"
        val gone = mutableListOf<WatchSet>()
        val changed = exercises.map { e ->
            if (e.day == null || e.day == to || (c.ex != null && e.k != c.ex && e.a != c.ex)) return@map e
            var open = false
            val sets = e.sets.mapNotNull { x ->
                if (x.kind == SetKind.Working) open = !x.isDone
                // The drop of a lighter set goes with it; the phone brings it back with the lighter plan.
                if (full && open && !x.isDone && x.half != null) { gone += x; return@mapNotNull null }
                val o = x.alt
                if (x.isDone || o == null) x
                else x.copy(w = o.w, r = o.r, e = if (x.e == null) null else o.e ?: x.e, rest = o.rest ?: x.rest, alt = OtherSet(x.w, x.r, x.e))
            }
            e.copy(sets = sets, day = to)
        }
        copy(exercises = changed, order = order.filterNot { key -> gone.any { it.matches(key) } })
    }
    Op.Rest -> restEnd?.let { end ->
        val next = (end + (c.by ?: 0) * 1000L).takeIf { it > c.at }
        copy(restEnd = next, restTotal = if (next == null) null else max(1, (restTotal ?: 0) + (c.by ?: 0)))
    } ?: this
    Op.SkipRest -> copy(restEnd = null, restTotal = null)
    Op.CardioPause -> copy(run = run?.pause(c.at))
    Op.CardioResume -> copy(run = run?.resume(c.at))
    Op.CardioSkip -> copy(run = run?.skip(c.by ?: 0))
    Op.CardioStart, Op.CardioFinish, Op.CardioDiscard, Op.Start, Op.Finish, Op.Discard, Op.Record, Op.Recording, Op.Setting -> this
}

private fun WatchSet.written(c: Command) = copy(w = c.w ?: w, r = c.r ?: r, e = if (e == null) null else c.e ?: e)

/** The weights that exist for an exercise; the crown moves along them. */
object WeightGrid {
    fun moved(w: Double, steps: Int, grid: List<Double>): Double {
        if (steps == 0) return w
        if (grid.size < 2) return max(0.0, w + steps * 2.5)
        val v = grid.sorted()
        // A weight between two that exist moves to the neighbour on that side first.
        val exact = v.indexOfFirst { abs(it - w) < 0.01 }
        val at = when {
            exact >= 0 -> exact + steps
            steps > 0 -> v.indexOfFirst { it > w }.let { if (it < 0) v.lastIndex else it } + steps - 1
            else -> max(0, v.indexOfLast { it < w }) + steps + 1
        }
        // Past the end of the list, keep going by its last step.
        return if (at > v.lastIndex) v.last() + (at - v.lastIndex) * (v.last() - v[v.lastIndex - 1]) else v[max(0, at)]
    }
}

object Show {
    fun weight(w: Double): String {
        val v = (abs(w) * 100).roundToLong() / 100.0
        return if (v == v.toLong().toDouble()) "${v.toLong()}" else "$v"
    }

    /** "80 kg × 8", "8 reps", "30 s". */
    fun target(s: WatchSet): String {
        val load = if (s.w == 0.0) "" else "${weight(s.w)} kg${if (s.w < 0) " assist" else ""} × "
        return if (s.kind == SetKind.Hold) "$load${s.r} s" else if (load.isEmpty()) "${s.r} reps" else "$load${s.r}"
    }

    fun clock(seconds: Long): String {
        val s = max(0, seconds)
        return if (s >= 3600) String.format(Locale.ROOT, "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) else String.format(Locale.ROOT, "%d:%02d", s / 60, s % 60)
    }

    fun km(metres: Double) = String.format(Locale.ROOT, "%.2f", metres / 1000)

    fun bpm(v: Double?) = v?.roundToInt()?.toString() ?: "--"
}
