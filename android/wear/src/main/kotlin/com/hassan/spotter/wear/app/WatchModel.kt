package com.hassan.spotter.wear.app

import android.app.Application
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.hassan.spotter.wear.core.BatterySaver
import com.hassan.spotter.wear.core.Beat
import com.hassan.spotter.wear.core.CardioPlan
import com.hassan.spotter.wear.core.Command
import com.hassan.spotter.wear.core.Deck
import com.hassan.spotter.wear.core.HeartLog
import com.hassan.spotter.wear.core.LiveState
import com.hassan.spotter.wear.core.Machine
import com.hassan.spotter.wear.core.MediaKey
import com.hassan.spotter.wear.core.MediaTarget
import com.hassan.spotter.wear.core.Op
import com.hassan.spotter.wear.core.Player
import com.hassan.spotter.wear.core.Position
import com.hassan.spotter.wear.core.Routine
import com.hassan.spotter.wear.core.RunCoach
import com.hassan.spotter.wear.core.RunCue
import com.hassan.spotter.wear.core.RunLog
import com.hassan.spotter.wear.core.RunOption
import com.hassan.spotter.wear.core.Show
import com.hassan.spotter.wear.core.WatchExercise
import com.hassan.spotter.wear.core.WatchSession
import com.hassan.spotter.wear.core.WatchSet
import com.hassan.spotter.wear.core.json
import com.hassan.spotter.wear.face.refreshFaces
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import java.io.File
import kotlin.math.max
import kotlin.math.roundToInt

/** The workout being recorded here, kept on disk so nothing is lost when the app is closed. */
@Serializable
data class Tracked(
    val session: WatchSession,
    val heart: HeartLog = HeartLog(),
    val kcal: Double = 0.0,
    /** Since when the phone has said nothing about it. */
    val missingSince: Long? = null,
    /** This watch measured something for it, also when the recording has stopped since. */
    val recorded: Boolean = false,
    // Of a cardio session.
    val metres: Double? = null,
    val log: RunLog? = null,
    val coach: RunCoach? = null,
)

/** A finished workout, for the closing screen. [record]: the command that takes the recording to the phone. */
data class Finished(val session: WatchSession, val end: Long, val heart: HeartLog, val kcal: Double, val recorded: Boolean, val record: String? = null, val metres: Double? = null)

/** The numbers being set for the next set. */
data class Draft(val key: String, val weight: Double, val reps: Int, val effort: Int?)

/**
 * Everything the watch app shows and does, on the main thread. What the workout looks like is decided in core/Deck.kt; the Apple Watch app's
 * WatchModel.swift is its twin.
 */
class WatchModel(private val app: Application) {
    var deck by mutableStateOf(Deck())
        private set
    var session by mutableStateOf<WatchSession?>(null)
        private set
    var tracked by mutableStateOf<Tracked?>(null)
        private set
    var recording by mutableStateOf(Recorder.State.Idle)
        private set
    var isResting by mutableStateOf(false)
        private set
    var lowPower by mutableStateOf(false)
        private set
    var finished by mutableStateOf<Finished?>(null)
        private set
    /** What the watch just tapped for, in words. */
    var said by mutableStateOf<String?>(null)
        private set
    private var saidUntil = 0L
    private var pauseAsked = 0L
    private var draft by mutableStateOf<Draft?>(null)

    /** The set chosen by hand, instead of the next one. */
    private var picked by mutableStateOf<String?>(null)

    private val scope = MainScope()
    val link = PhoneLink(app, scope)
    private val recorder = Recorder(app)
    private val power = app.getSystemService(PowerManager::class.java)
    private val vibrator = app.getSystemService(Vibrator::class.java)
    private val awake = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "spotter:rest").apply { setReferenceCounted(false) }
    private val stepping = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "spotter:cardio").apply { setReferenceCounted(false) }
    var reachable by mutableStateOf(false)
        private set

    private val sound = WatchMedia(app)
    var media by mutableStateOf(MediaTarget())
        private set
    private var launched = false
    private var mayRecord = false
    private var refused: String? = null
    private var closing = false

    /** The app was closed in a workout: its recording may still be running and is taken up again. */
    private var restored = false
    private var serving = false
    private var frequent = true
    private var loop: Job? = null
    private var editing: Job? = null
    private var beatAt = 0L
    private var beatOf: Long? = null
    private var savedAt = 0L
    private var rung: Long? = null
    private var awakeFor: Long? = null

    val saver get() = BatterySaver(wanted = deck.saver, lowPower = lowPower, inWorkout = session != null)
    /** A cardio session has the zones of its machine. */
    private val bounds get() = tracked?.session?.run?.bounds ?: deck.live.zones
    val zone get() = tracked?.heart?.latest?.let { HeartLog.zone(it, bounds) }
    private val now get() = System.currentTimeMillis()

    // ---- music ----

    /** Called while the music page is open. */
    fun listen() {
        media = media.heard(sound.isPlaying)
    }

    fun press(key: MediaKey) {
        listen()
        buzz(Buzz.Click)
        if (media.player == Player.Watch) sound.press(key) else link.media(key)
    }

    fun switchPlayer() {
        media = media.other()
    }

    // ---- life ----

    fun launch() {
        if (launched) return
        launched = true
        deck = Disk.read(app, DECK, Deck.serializer()) ?: Deck()
        tracked = Disk.read(app, TRACKED, Tracked.serializer())
        restored = tracked != null
        lowPower = power.isPowerSaveMode
        link.onLive = ::take
        link.onPlan = {
            deck = deck.receive(it)
            changed()
        }
        link.onReachable = { on ->
            val before = reachable
            reachable = on
            if (on && !before) link.hello()
        }
        recorder.onState = ::recorderIs
        recorder.onHeart = { r ->
            val run = session?.run
            // In a pause nothing is measured for the session.
            if (run?.isPaused != true) tracked?.let { tracked = it.copy(heart = it.heart.plus(r, bounds), log = if (run == null) it.log else it.log?.plus(r, run), recorded = true) }
            beat()
        }
        recorder.onDistance = { m -> tracked?.let { if (it.session.run != null) tracked = it.copy(metres = max(it.metres ?: 0.0, m)) } }
        recorder.onEnergy = { kcal -> tracked?.let { tracked = it.copy(kcal = max(it.kcal, kcal), recorded = true) } }
        app.registerReceiver(object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) {
                lowPower = power.isPowerSaveMode
                changed()
            }
        }, IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED))
        link.start()
        link.send(deck.outbox)
        changed()
    }

    /** The app is on screen: from now on it may record. */
    fun opened() {
        mayRecord = true
        link.hello()
        changed()
    }

    /** The permissions were answered, or the phone started a workout and opened this app for it. */
    fun mayTryAgain() {
        refused = null
        changed()
    }

    fun recover() {
        mayRecord = true
        changed()
    }

    private fun take(state: LiveState) {
        val resting = session?.restEnd
        deck = deck.receive(state) ?: return
        link.send(deck.outbox)
        changed()
        // The set was logged on the phone.
        if (session?.restEnd != null && resting == null) rung = null
    }

    /** After every change: what is on screen, on disk, on the watch face, and whether a recording has to start or end. */
    private fun changed() {
        val s = deck.session
        session = s
        if (picked?.let { s?.position(it) }?.let { !s!!.at(it).isDone } != true) picked = null
        if (draft != null && draft?.key != currentKey) draft = null
        checkRest()
        if (s?.run == null) said = null
        followPause()
        Disk.write(app, DECK, Deck.serializer(), deck)
        reconcile()
        serve()
        refreshFaces(app, this)
        if (session != null || tracked != null) run()
    }

    // ---- a pause is the session's; the recording follows ----

    private fun followPause() {
        val run = session?.run ?: return
        if (!recorder.isRecording || run.isPaused == (recorder.state == Recorder.State.Paused)) return
        pauseAsked = now
        if (run.isPaused) tracked?.let { tracked = it.copy(log = it.log?.pause()) }
        scope.launch { if (run.isPaused) recorder.pause() else recorder.resume() }
    }

    /** The system can pause a recording too. */
    private fun recorderIs(state: Recorder.State) {
        val before = recording
        recording = state
        val run = session?.run ?: return
        val turned = before == Recorder.State.Running && state == Recorder.State.Paused || before == Recorder.State.Paused && state == Recorder.State.Running
        val paused = state == Recorder.State.Paused
        if (!turned || run.isPaused == paused) return
        // The answer to an older wish, overtaken by a newer one.
        if (now - pauseAsked < 5000) return followPause()
        if (paused) tracked?.let { tracked = it.copy(log = it.log?.pause()) }
        act(if (paused) deck.pauseRun(now) else deck.resumeRun(now))
    }

    // ---- recording follows the workout ----

    private fun reconcile() {
        if (closing) return
        val t = tracked
        val s = session
        if (t != null) {
            val id = t.session.id
            if (s != null && same(s, t.session)) {
                tracked = t.copy(session = s, missingSince = null)
                if (recorder.state == Recorder.State.Idle && mayRecord && refused != id) record(s)
                return
            }
            val e = deck.ending(t.session.sid ?: id) ?: t.session.client?.let(deck::ending)
            when {
                e != null -> close(save = e.finished, wanted = e.rec == true, end = e.end ?: now)
                // The phone has moved on and never said how this one ended: what was recorded is kept.
                s != null || (t.missingSince ?: now) < now - 60_000 -> {
                    val end = t.session.run?.end(now) ?: t.session.lastDone?.at ?: now
                    close(save = t.session.isWorthKeeping(end), wanted = true, end = end)
                }
                t.missingSince == null -> tracked = t.copy(missingSince = now)
            }
            return
        }
        if (s == null) return
        tracked = if (s.run == null) Tracked(s) else Tracked(s, log = RunLog(), coach = RunCoach())
        finished = null
        if (mayRecord) record(s)
    }

    private fun same(a: WatchSession, b: WatchSession) = a.isCalled(b.client) || a.isCalled(b.sid)

    private fun record(s: WatchSession) {
        scope.launch {
            if (restored) {
                restored = false
                if (recorder.recover()) return@launch changed()
            }
            frequent = saver.frequent(cardio = s.run != null)
            if (recorder.start(frequent, s.run)) {
                val live = session
                if (live == null || !same(live, s)) return@launch changed()
                add(Command(Op.Recording, live.id))
            } else if (recorder.state == Recorder.State.Idle) {
                refused = s.id
            }
        }
    }

    /** Ends the recording. [wanted]: the phone waits for it; otherwise it has saved the workout already and only gets the graph. */
    private fun close(save: Boolean, wanted: Boolean, end: Long) {
        val t = tracked ?: return
        closing = true
        if (save) {
            finished = Finished(t.session, end, t.heart, t.kcal, t.recorded, metres = t.metres)
            buzz(Buzz.Success)
        }
        scope.launch {
            recorder.finish()
            // With the last readings in it.
            val last = tracked ?: t
            if (save && (last.recorded || wanted)) {
                // The graph covers what was measured, which is the whole workout unless recording began late.
                val from = t.session.run?.startedAt ?: last.heart.first ?: t.session.start
                val log = last.log.takeIf { t.session.run != null }
                val c = Command(
                    Op.Record, t.session.id,
                    saved = !wanted,
                    avg = last.heart.average?.roundToInt(), max = last.heart.highest?.roundToInt(), kcal = last.kcal.roundToInt(),
                    secs = ((end - from) / 1000).toInt(), hr = last.heart.steps(from, end), zones = last.heart.zoneSeconds.map { it.toInt() },
                    beatsFrom = last.heart.first, beats = last.heart.compact(end), parts = t.session.parts(end),
                    metres = if (log == null) null else last.metres?.roundToInt(), tgt = log?.target?.toInt(), within = log?.inRange?.toInt(), abv = log?.above?.toInt(),
                )
                if (finished?.session?.id == t.session.id) finished = Finished(t.session, end, last.heart, last.kcal, last.recorded, c.id, last.metres)
                deck = deck.add(c, now)
                link.send(deck.outbox)
            }
            tracked = null
            Disk.remove(app, TRACKED)
            closing = false
            changed()
        }
    }

    /** A service keeps the app alive while there is a workout. The system lets it start only while the app is on screen. */
    private fun serve() {
        val s = session
        if (s != null && !serving && mayRecord) {
            serving = true
            WorkoutService.start(app)
        } else if (s != null && serving) {
            WorkoutService.update(app, s)
        } else if (s == null && tracked == null && serving) {
            serving = false
            WorkoutService.stop(app)
        }
    }

    // ---- once a second while there is a workout ----

    private fun run() {
        if (loop?.isActive == true) return
        loop = scope.launch {
            while (session != null || tracked != null) {
                tick()
                delay(1000)
            }
        }
    }

    private fun tick() {
        checkRest()
        coach()
        val t = tracked ?: return
        val up = SystemClock.elapsedRealtime()
        beat()
        val often = saver.frequent(cardio = t.session.run != null)
        if (often != frequent && recorder.isRecording) {
            frequent = often
            scope.launch { recorder.setFrequent(frequent) }
        }
        if (up - savedAt >= 30_000) {
            savedAt = up
            Disk.write(app, TRACKED, Tracked.serializer(), t)
            if (t.missingSince != null) reconcile()
        }
    }

    /** The heart rate of the moment, for the phone: with every reading in cardio, now and then while lifting. */
    private fun beat() {
        val t = tracked ?: return
        if (!recorder.isRecording || !reachable) return
        val up = SystemClock.elapsedRealtime()
        val last = t.heart.times.lastOrNull()
        if (!saver.beatDue(cardio = t.session.run != null, since = up - beatAt, fresh = last != beatOf)) return
        beatAt = up
        beatOf = last
        link.beat(Beat(t.session.id, t.kcal.roundToInt(), zone ?: 0, t.heart.latest?.roundToInt(), t.metres?.roundToInt()))
    }

    /** What a cardio session taps for and says. */
    private fun coach() {
        val at = now
        if (said != null && at >= saidUntil) said = null
        val run = session?.run ?: return
        val t = tracked ?: return
        // A new part has to be felt on its second, so the watch stays awake under way. The lock ends by itself when nobody renews it.
        if (!run.isPaused && !run.at(at).isOver) stepping.acquire(5000) else if (stepping.isHeld) stepping.release()
        val fresh = t.heart.times.lastOrNull()?.let { at - it < 15_000 } == true
        val (next, cue) = t.coach?.hear(run, if (fresh) t.heart.latest else null, at) ?: return
        tracked = t.copy(coach = next)
        fun say(text: String, b: Buzz) {
            said = text
            saidUntil = at + 6000
            buzz(b)
        }
        when (cue) {
            null -> return
            RunCue.Tick -> buzz(Buzz.Tick)
            is RunCue.Step -> say("${cue.step.n} for ${Show.clock(cue.step.s.toLong())}", Buzz.Step)
            RunCue.Slower -> say("Ease off a little", Buzz.Slower)
            RunCue.Faster -> say("Pick it up a little", Buzz.Faster)
            RunCue.Done -> say("All done", Buzz.RestOver)
        }
        if (serving) WorkoutService.update(app, session ?: return)
    }

    private fun checkRest() {
        val end = session?.restEnd
        val on = end != null && end > now
        if (on != isResting) isResting = on
        // The watch sleeps between two looks; a rest must end on the second all the same.
        if (on && awakeFor != end) {
            awakeFor = end
            awake.acquire(end!! - now + 3000)
        } else if (!on && awakeFor != null) {
            awakeFor = null
            if (awake.isHeld) scope.launch {
                delay(1500)
                if (awakeFor == null && awake.isHeld) awake.release()
            }
        }
        if (end != null && !on && rung != end) {
            rung = end
            if (now - end < 4000) buzz(Buzz.RestOver)
        }
    }

    private fun add(c: Command) = act(deck.add(c, now))

    /** Something was done here: shown, kept and sent. */
    private fun act(next: Deck) {
        deck = next
        link.send(deck.outbox)
        changed()
    }

    private enum class Buzz { Click, Success, RestOver, Tick, Step, Slower, Faster }

    private fun buzz(b: Buzz) {
        if (!deck.live.haptics) return
        val effect = when (b) {
            Buzz.Click -> VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
            Buzz.Success -> VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
            Buzz.RestOver -> VibrationEffect.createWaveform(longArrayOf(0, 260, 120, 260, 120, 420), -1)
            Buzz.Tick -> VibrationEffect.createOneShot(40, VibrationEffect.DEFAULT_AMPLITUDE)
            Buzz.Step -> VibrationEffect.createWaveform(longArrayOf(0, 220, 120, 420), -1)
            // One long for less, three quick for more: told apart without looking.
            Buzz.Slower -> VibrationEffect.createOneShot(700, VibrationEffect.DEFAULT_AMPLITUDE)
            Buzz.Faster -> VibrationEffect.createWaveform(longArrayOf(0, 110, 90, 110, 90, 110), -1)
        }
        @Suppress("DEPRECATION")
        // As an alarm, the end of a rest or a part is felt with the screen off too.
        vibrator.vibrate(effect, AudioAttributes.Builder().setUsage(if (b == Buzz.Click || b == Buzz.Success) AudioAttributes.USAGE_ASSISTANCE_SONIFICATION else AudioAttributes.USAGE_ALARM).build())
    }

    // ---- what the buttons do ----

    private val currentKey get() = picked ?: session?.nextKey

    /** The set on screen. */
    val current: Position? get() = currentKey?.let { session?.position(it) }

    /** The set after it. */
    val following: Position?
        get() {
            val s = session ?: return null
            val key = current?.let(s::at) ?: return null
            val i = s.order.indexOfFirst(key::matches)
            return if (i < 0) null else s.order.drop(i + 1).firstNotNullOfOrNull { k -> s.position(k)?.takeIf { !s.at(it).isDone } }
        }

    val values: Draft?
        get() {
            val set = session?.let { s -> current?.let(s::at) } ?: return null
            return draft ?: Draft(currentKey ?: set.k, set.w, set.r, set.e)
        }

    fun change(f: (Draft) -> Draft) {
        val before = values ?: return
        val d = f(before)
        if (d == before) return
        draft = d
        // The phone shows the new numbers too, once they have settled.
        editing?.cancel()
        editing = scope.launch {
            delay(1500)
            val x = draft ?: return@launch
            draft = null
            act(deck.edit(x.key, x.weight, x.reps, x.effort, now))
        }
    }

    fun pick(exercise: Int) {
        val next = session?.exercises?.get(exercise)?.sets?.firstOrNull { !it.isDone } ?: return
        picked = next.k
        draft = null
        if (isResting) skipRest()
    }

    fun start(r: Routine) {
        val next = deck.start(r, now) ?: return
        finished = null
        mayRecord = true
        refused = null
        buzz(Buzz.Click)
        act(next)
    }

    /** The machine used last. */
    val lastMachine: String? get() = prefs.getString(MACHINE, null)
    private val prefs get() = app.getSharedPreferences("cardio", Context.MODE_PRIVATE)

    fun start(plan: CardioPlan, o: RunOption, on: Machine, key: String?) {
        val next = deck.start(plan.run(o, on, key, now), now) ?: return
        prefs.edit().putString(MACHINE, on.id).apply()
        finished = null
        mayRecord = true
        refused = null
        buzz(Buzz.Click)
        act(next)
    }

    fun skipStep() {
        act(deck.skipStep(now) ?: return)
    }

    /** Logs the current set. False when it first has to be asked why (too heavy and short of the range, as on the phone). */
    fun log(why: String? = null): Boolean {
        val s = session ?: return true
        val set = current?.let(s::at) ?: return true
        val v = values ?: return true
        if (why == null && deck.live.reasons.isNotEmpty() && set.needsReason(v.weight, v.reps)) return false
        editing?.cancel()
        val next = deck.log(set.k, v.weight, v.reps, v.effort, why, now) ?: return true
        picked = null
        draft = null
        buzz(Buzz.Success)
        act(next)
        return true
    }

    fun correct(set: WatchSet, weight: Double, reps: Int, effort: Int?) = act(deck.edit(set.k, weight, reps, effort, now))

    fun undo() = deck.undo(now)?.let { (next, key) ->
        show(next, key)
    }

    fun addSet() {
        val s = session ?: return
        deck.addSet(current?.ex ?: s.exercises.lastIndex, now)?.let { (next, key) -> show(next, key) }
    }

    /** Last time's weights, or the lighter plan: the whole workout, or one exercise. */
    fun feelGood(full: Boolean, exercise: Int? = null) {
        val s = session ?: return
        val key = current?.let { s.at(it).k } ?: return
        show(deck.feelGood(full, exercise, now), key)
    }

    private fun show(next: Deck, key: String) {
        editing?.cancel()
        draft = null
        deck = next
        session = next.session
        picked = key
        buzz(Buzz.Click)
        act(next)
    }

    fun adjustRest(by: Int) {
        buzz(Buzz.Click)
        act(deck.adjustRest(by, now))
    }

    fun skipRest() {
        rung = session?.restEnd
        act(deck.skipRest(now))
    }

    fun finish() {
        val s = session ?: return
        if (!s.isWorthKeeping(now)) return discard()
        val t = tracked
        val recorded = recorder.isRecording || t?.recorded == true
        val end = s.run?.end(now) ?: now
        if (t != null) tracked = t.copy(session = s)
        closing = true
        act(deck.finish(recorded, now))
        close(save = true, wanted = recorded, end = end)
    }

    fun discard() {
        if (session == null) return
        closing = true
        act(deck.discard(now))
        close(save = false, wanted = false, end = now)
        buzz(Buzz.Click)
    }

    fun togglePause() {
        session?.run?.let { run ->
            buzz(Buzz.Click)
            return act(if (run.isPaused) deck.resumeRun(now) else deck.pauseRun(now))
        }
        scope.launch { if (recording == Recorder.State.Paused) recorder.resume() else recorder.pause() }
    }

    fun setSaver(on: Boolean) = act(deck.setSaver(on, now))

    fun closeSummary() {
        finished = null
    }

    fun exercise(set: WatchSet): WatchExercise? = session?.let { s -> s.position(set.a)?.let { s.exercises[it.ex] } }

    private companion object {
        const val DECK = "deck.json"
        const val TRACKED = "tracked.json"
        const val MACHINE = "machine"
    }
}

/** Small files, written one after another and never half. */
private object Disk {
    private val writer = Dispatchers.IO.limitedParallelism(1)
    private val scope = MainScope()

    fun <T> read(context: Context, name: String, s: KSerializer<T>): T? =
        runCatching { json.decodeFromString(s, File(context.filesDir, name).readText()) }.onFailure { if (it !is java.io.FileNotFoundException) Log.w(PhoneLink.TAG, "could not read $name", it) }.getOrNull()

    fun <T> write(context: Context, name: String, s: KSerializer<T>, value: T) {
        scope.launch(writer) {
            runCatching {
                val part = File(context.filesDir, "$name.part")
                part.writeText(json.encodeToString(s, value))
                part.renameTo(File(context.filesDir, name))
            }.onFailure { Log.w(PhoneLink.TAG, "could not write $name", it) }
        }
    }

    fun remove(context: Context, name: String) {
        scope.launch(writer) { File(context.filesDir, name).delete() }
    }
}
