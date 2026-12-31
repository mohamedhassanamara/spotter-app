package com.hassan.spotter.wear

import com.hassan.spotter.wear.core.*
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.*
import org.junit.Test

/** The same cases as the Apple Watch app's CardioTests.swift: both watches must behave the same. */
class CardioTest {
    private val t0 = 1_800_000_000_000L
    private fun t(s: Int) = t0 + s * 1000L

    private val steps = listOf(
        RunStep("warmup", 60, 1, "Warm up", 125, 138), RunStep("work", 180, 2, "Run", 138, 151),
        RunStep("recovery", 60, 1, "Walk", 125, 138), RunStep("cooldown", 60, 1, "Cool down", 125, 138),
    )
    private fun machine(id: String, run: Boolean, offset: Int = 0) = Machine(id, id, if (run) "running" else "cycling", true, offset, plan = !run, run = run)
    private val plan = RunOption("planned", "As planned", "Easy walk-run", "Easy intervals", steps).let { o ->
        CardioPlan(
            title = "10K", date = "2027-01-15",
            sessions = listOf(
                PlannedCardio("w1-d1", "Friday", "2027-01-15", "bike", "planned", listOf(o)), PlannedCardio("w1-d0", "Wednesday", "2027-01-13", "bike", null, listOf(o)),
                PlannedCardio("w1-d2", "Sunday", "2027-01-17", "bike", null, listOf(o)),
            ),
            easy = listOf(o), machines = listOf(machine("treadmill", true), machine("bike", false, 7)), zones = listOf(125, 138, 151, 164, 177),
        )
    }
    private fun ride(m: Int = 0) = plan.run(plan.easy[0], plan.machines[m], "w1-d1", t0, "c-1")

    @Test fun theClockIsThePhones() {
        val r = ride()
        assertEquals(360, r.total)
        assertEquals(1, r.at(t(59)).secondsLeft)
        assertEquals(1, r.at(t(60)).index)
        assertEquals("Cool down", r.at(t(299)).next?.n)
        assertEquals(30, r.at(t(390)).over)
    }

    @Test fun aRoundIsTheWorkAndItsRecovery() {
        assertNull("one part of work is no interval session", ride().round(1))
        val r = ride().copy(steps = listOf(steps[0], steps[1], steps[2], steps[1], steps[2], steps[3]))
        assertEquals(listOf(null, 1, 1, 2, 2, null), (0..5).map { r.round(it)?.first })
        assertEquals(2, r.round(4)?.second)
    }

    @Test fun anotherMachineLowersTheRangesAndRenamesRunning() {
        val r = ride(1)
        assertEquals(RunStep("work", 180, 2, "Faster", 131, 144), r.steps[1])
        assertEquals(listOf(118, 131, 144, 157, 170), r.zones)
        assertEquals("Easy intervals", r.title)
        assertEquals(listOf("cycling", "bike", "planned"), listOf(r.activity, r.machine, r.option))
        assertEquals(listOf("bike", "treadmill"), plan.ordered.map { it.id })
    }

    @Test fun theDayDecidesWhatIsOffered() {
        assertEquals(listOf("w1-d1", "w1-d0"), plan.open("2027-01-15").map { it.key })
        assertEquals("after midnight, without a word from the phone", "w1-d2", plan.open("2027-01-17").first().key)
    }

    @Test fun theWeekIsThereToLookAtAndToStartFrom() {
        val days = listOf("w1-d0" to "2027-01-13", "w1-d1" to "2027-01-15", "w1-d2" to "2027-01-17").map { CardioDay(it.first, "", it.second, "Easy", 30) }
        assertEquals("any of them on a day without one", listOf("w1-d0", "w1-d1", "w1-d2"), days.map { plan.startable(it, "2027-01-14")?.key })
        assertNull(plan.startable(days[0].copy(done = true), "2027-01-14"))
        assertNull(plan.startable(days[1].copy(skipped = true), "2027-01-14"))
        assertNull(plan.startable(days[2].copy(race = true), "2027-01-14"))
        assertEquals("a race on its day", "w1-d2", plan.startable(days[2].copy(race = true), "2027-01-17")?.key)
    }

    @Test fun startIsThereOnARestDayToo() {
        assertEquals("w1-d1", plan.offer("2027-01-15")?.key)
        val later = plan.sessions.first { it.key == "w1-d2" }
        assertNull("not said to be early: an easy one is offered", plan.copy(sessions = listOf(later)).offer("2027-01-15"))
        val rest = plan.copy(sessions = listOf(later.copy(early = true)))
        assertEquals("w1-d2", rest.offer("2027-01-15")?.key)
        assertNull("one a day", rest.copy(doneToday = true).offer("2027-01-15"))
        assertEquals("w1-d2", rest.copy(doneToday = true).offer("2027-01-16")?.key)
    }

    @Test fun aSessionRunsWithoutThePhoneAndIsHandedOver() {
        var d = Deck().start(ride(), t0)!!
        assertNull("one at a time", d.start(ride(), t0))
        d = d.pauseRun(t(30)).pauseRun(t(40))
        assertEquals(30, d.session!!.run!!.at(t(500)).secondsLeft)
        d = d.resumeRun(t(500)).skipStep(t(510))!!
        assertEquals(1, d.session!!.run!!.at(t(510)).index)
        assertEquals("a skip is not work done", 40, d.session!!.run!!.active(t(510)))
        assertEquals(listOf(Op.CardioStart, Op.CardioPause, Op.CardioResume, Op.CardioSkip), d.outbox.map { it.op })
        // The phone has taken over the start and the pause; the rest is still on top.
        val shown = d.session!!.run
        d = d.receive(LiveState(rev = 1, cardio = ride().pause(t(30)), acked = d.outbox.take(2).map { it.id }))!!
        assertNull(d.local)
        assertEquals(shown, d.session!!.run)
        d = d.finish(true, t(520))
        assertEquals(Op.CardioFinish, d.outbox.last().op)
        assertNull(d.session)
    }

    @Test fun aSessionOnThePhoneIsShownHere() {
        var d = Deck().receive(LiveState(rev = 1, cardio = ride()))!!
        assertEquals("c-1", d.session!!.id)
        assertFalse(d.session!!.isWorthKeeping(t(59)))
        assertTrue(d.session!!.isWorthKeeping(t(60)))
        d = d.receive(LiveState(rev = 2, last = Ending("c-1", outcome = "finished", xp = 120)))!!
        assertNull(d.session)
        assertEquals(120, d.ending("c-1")?.xp)
    }

    @Test fun whatIsSentIsWhatDartReads() {
        val sent = json.parseToJsonElement(json.encodeToString(Command.serializer(), Deck().start(ride(), t0)!!.outbox[0])).jsonObject
        val r = sent["run"]!!.jsonObject
        assertEquals("cardioStart", sent["op"]!!.jsonPrimitive.content)
        assertEquals(setOf("id", "key", "title", "activity", "indoor", "steps", "startedAt", "pausedMs", "skipped", "option", "machine", "zones"), r.keys)
        assertEquals("125", r["steps"]!!.jsonArray[0].jsonObject["lo"]!!.jsonPrimitive.content)
        assertTrue(json.encodeToString(Command.serializer(), Command(Op.Record, "c-1", within = 5)).contains("\"in\":5"))
    }

    @Test fun timeInTheRange() {
        val r = ride()
        fun RunLog.at(range: IntProgression, bpm: Double) = plus(range.map { t(it) to bpm }, r)
        fun RunLog.said() = listOf(target, inRange, above)
        var log = RunLog().at(60..160 step 5, 145.0)
        assertEquals(listOf(100.0, 100.0, 0.0), log.said())
        log = log.pause().at(165..215 step 5, 160.0)
        assertEquals(listOf(150.0, 100.0, 50.0), log.said())
        assertEquals("a gap is not counted", 150.0, log.at(300..300, 160.0).target, 0.0)
        assertEquals("warming up has nothing to hit", 0.0, RunLog().at(0..55 step 5, 60.0).target, 0.0)
    }

    private fun cues(r: CardioRun, to: Int, bpm: Double?): List<Pair<Int, RunCue>> {
        var c = RunCoach()
        return (0..to).mapNotNull { s -> c.hear(r, bpm, t(s)).also { c = it.first }.second?.let { s to it } }
    }

    @Test fun stepsAreAnnouncedWithThreeTapsBefore() {
        val all = cues(ride(), 370, null)
        assertEquals(listOf(60, 240, 300, 360), all.filter { it.second != RunCue.Tick }.map { it.first })
        assertEquals(listOf(57, 58, 59), all.filter { it.second == RunCue.Tick }.take(3).map { it.first })
        assertEquals(RunCue.Done, all.last().second)
    }

    @Test fun theRangeIsOnlyMentionedWhenItMatters() {
        assertEquals(listOf(135, 180, 225), cues(ride(), 300, 160.0).filter { it.second == RunCue.Slower }.map { it.first })
        assertEquals(3, cues(ride(), 239, 100.0).count { it.second == RunCue.Faster })
        assertTrue(cues(ride(), 239, 145.0).none { it.second == RunCue.Slower || it.second == RunCue.Faster })
        assertTrue(cues(ride().pause(t(10)), 300, 180.0).isEmpty())
    }

    @Test fun repeatsAreSaidOnce() {
        val x = listOf(steps[0], steps[1], steps[2], steps[1], steps[2], steps[3])
        assertEquals(listOf(steps[0] to 1, steps[1] to 2, steps[2] to 2, steps[3] to 1), x.short())
        assertEquals(steps.map { it to 1 }, steps.short())
    }
}
