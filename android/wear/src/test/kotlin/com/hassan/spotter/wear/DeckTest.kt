package com.hassan.spotter.wear

import com.hassan.spotter.wear.core.*
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

/** The same cases as the Apple Watch app's DeckTests.swift: both watches must behave the same. */
class DeckTest {
    private val t0 = 1_800_000_000_000L
    private fun s(n: Int) = t0 + n * 1000L

    private fun routine(superset: Boolean = false): Routine {
        fun sets(r: String, n: Int, w: Double, rest: Int = 90) =
            (1..n).map { WatchSet(k = "$r:s$it", a = "$r:s$it", w = w, r = 8, min = 6, max = 8, e = 2, rest = rest, over = w * 1.05, short = 5) }
        val a = WatchExercise("r1", "r1", "Bench", "Bench Press", ss = if (superset) "1" else null, grid = listOf(75.0, 77.5, 80.0, 82.5, 85.0), sets = sets("r1", 2, 80.0, if (superset) 0 else 90))
        val b = WatchExercise("r2", "r2", "Row", "Row", ss = if (superset) "1" else null, grid = listOf(50.0, 55.0, 60.0), sets = sets("r2", 2, 60.0))
        return Routine(7, "Upper", exercises = listOf(a, b), order = if (superset) listOf("r1:s1", "r2:s1", "r1:s2", "r2:s2") else listOf("r1:s1", "r1:s2", "r2:s1", "r2:s2"))
    }

    /** The phone's answer: the same workout under its own ids, with [done] logged. */
    private fun phone(client: String?, done: Map<String, Long> = emptyMap(), rev: Long, acked: List<String> = emptyList()): LiveState {
        var n = 100
        val exercises = routine().exercises.mapIndexed { i, e ->
            e.copy(k = "${i + 1}", sets = e.sets.map { x -> x.copy(k = "${++n}", done = if (x.a in done) true else null, at = done[x.a]) })
        }
        return LiveState(rev = rev, active = WatchSession("Upper", "42", client, 1, exercises, listOf("101", "102", "103", "104")), acked = acked)
    }

    private fun started(superset: Boolean = false) = Deck().start(routine(superset), t0)!!
    private fun Deck.done(key: String, at: Int, w: Double = 80.0, r: Int = 8, e: Int? = 2) = log(key, w, r, e, now = s(at))!!

    @Test fun aWorkoutRunsWithoutThePhone() {
        var d = started()
        assertEquals("r1:s1", d.session!!.nextKey)
        d = d.done("r1:s1", 60, 82.5, 7, 1)
        val x = d.session!!
        assertEquals("r1:s2", x.nextKey)
        assertEquals(82.5, x.exercises[0].sets[0].w, 0.0)
        assertEquals(1, x.exercises[0].sets[0].e)
        assertEquals(s(150), x.restEnd)
        assertEquals(listOf(Op.Start, Op.Log), d.outbox.map { it.op })
        assertNull("a logged set is not logged again", d.log("r1:s1", 80.0, 8, 2, now = s(61)))
    }

    @Test fun thePhoneTakesOverWithoutLosingOrDoublingASet() {
        var d = started()
        val client = d.session!!.client
        d = d.done("r1:s1", 60)
        val first = d.outbox.map { it.id }
        d = d.done("r1:s2", 200, r = 7, e = 1)
        // The phone has carried out the first two commands only.
        d = d.receive(phone(client, mapOf("r1:s1" to s(60)), 1, first))!!
        assertNull(d.local)
        assertEquals("42", d.session!!.sid)
        assertEquals("the second set is still shown from the queue, by its shared name", 2, d.session!!.doneCount)
        assertEquals("103", d.session!!.nextKey)
        d = d.done("103", 400, 60.0)
        assertEquals("103", d.outbox.last().set)
        assertEquals(client, d.outbox.last().sid)
        d = d.receive(phone(client, mapOf("r1:s1" to 1, "r1:s2" to 2, "r2:s1" to 3), 2, first + d.outbox.map { it.id }))!!
        assertEquals(3, d.session!!.doneCount)
        assertTrue(d.outbox.isEmpty())
    }

    @Test fun anOlderOrNewerVersionStateIsIgnored() {
        val d = Deck().receive(phone(null, mapOf("r1:s1" to 1), 5))!!
        assertNull(d.receive(phone(null, rev = 4)))
        assertEquals(1, d.session!!.doneCount)
        assertNull(d.receive(LiveState(v = WATCH_PROTOCOL + 1, rev = 9)))
    }

    @Test fun undoTakesBackTheLastSetAndItsRest() {
        val (d, key) = started().done("r1:s1", 60).undo(s(61))!!
        assertEquals("r1:s1", key)
        assertEquals(0, d.session!!.doneCount)
        assertNull(d.session!!.restEnd)
        assertEquals("r1:s1", d.session!!.nextKey)
        assertNull(d.undo(s(62)))
    }

    @Test fun supersetsAlternateAndRestAfterTheRound() {
        var d = started(superset = true).done("r1:s1", 60)
        assertNull(d.session!!.restEnd)
        assertEquals("r2:s1", d.session!!.nextKey)
        d = d.done("r2:s1", 90, 60.0)
        assertNotNull(d.session!!.restEnd)
        assertEquals("r1:s2", d.session!!.nextKey)
    }

    @Test fun restCanBeMadeLongerShorterAndSkipped() {
        var d = started().done("r1:s1", 0).adjustRest(15, s(0))
        assertEquals(s(105), d.session!!.restEnd)
        assertEquals(105, d.session!!.restTotal)
        d = d.adjustRest(-15, s(95))
        assertNull("taking off more than is left ends it", d.session!!.restEnd)
        d = d.done("r1:s2", 120).skipRest(s(121))
        assertNull(d.session!!.restEnd)
    }

    @Test fun anAddedSetHasTheNameThePhoneWillGiveIt() {
        val (d, key) = started().addSet(0, s(1))!!
        assertEquals("r1:s3", key)
        assertEquals(listOf("r1:s1", "r1:s2", "r1:s3", "r2:s1", "r2:s2"), d.session!!.order)
        assertNotNull(d.log("r1:s3", 80.0, 6, 0, now = s(2)))
    }

    @Test fun onlyTheLastEditOfASetIsSent() {
        var d = started().edit("r1:s1", 82.5, 8, 2, s(1)).edit("r1:s1", 85.0, 8, 2, s(2))
        assertEquals(1, d.outbox.count { it.op == Op.Edit })
        assertEquals(85.0, d.session!!.exercises[0].sets[0].w, 0.0)
        d = d.edit("r1:s1", 85.0, 8, 2, s(3))
        assertEquals("nothing changed, nothing sent", 2, d.outbox.size)
    }

    @Test fun finishEndsItHereAtOnceAndTheNextCanStart() {
        val first = started().done("r1:s1", 0).finish(true, s(600))
        assertNull(first.session)
        assertEquals(true, first.outbox.last().rec)
        val d = first.start(routine(), s(9000))!!
        val second = d.session!!.client
        assertEquals(0, d.session!!.doneCount)
        // The phone has the first one, finished, and not the second yet.
        val after = d.receive(LiveState(rev = 1, last = Ending("42", first.outbox[0].client, "finished"), acked = first.outbox.map { it.id }))!!
        assertEquals(second, after.session!!.client)
    }

    @Test fun thePhonesEndingIsFoundByEitherName() {
        val d = Deck().receive(LiveState(rev = 1, last = Ending("42", "abc", "discarded")))!!
        assertEquals(false, d.ending("42")?.finished)
        assertNotNull(d.ending("abc"))
        assertNull(d.ending("43"))
    }

    @Test fun tooHeavyAndShortAsksWhy() {
        val x = routine().exercises[0].sets[0]
        assertTrue(x.needsReason(90.0, 4))
        assertFalse(x.needsReason(90.0, 6))
        assertFalse(x.needsReason(80.0, 3))
    }

    @Test fun theDeckSurvivesTheDisk() {
        val d = Deck().receive(Plan(next = 7, routines = listOf(routine()))).start(routine(), t0)!!.done("r1:s1", 1)
        assertEquals(d, json.decodeFromString(Deck.serializer(), json.encodeToString(Deck.serializer(), d)))
    }

    @Test fun effortScoreIsTheAverageOfTheWorkingSets() {
        assertNull(started().session!!.effortScore)
        assertEquals(9, started().done("r1:s1", 1, e = 0).done("r1:s2", 2, e = 2).session!!.effortScore)
    }

    @Test fun theCrownMovesAlongTheWeightsThatExist() {
        val g = listOf(20.0, 22.5, 25.0, 30.0)
        for ((from, by, to) in listOf(Triple(22.5, 1, 25.0), Triple(23.0, 1, 25.0), Triple(23.0, -1, 22.5), Triple(20.0, -3, 20.0), Triple(30.0, 2, 40.0)))
            assertEquals("$from by $by", to, WeightGrid.moved(from, by, g), 0.001)
        assertEquals(12.5, WeightGrid.moved(10.0, 1, emptyList()), 0.001)
    }

    @Test fun numbersReadAsOnThePhone() {
        assertEquals("82.5 kg × 8", Show.target(WatchSet("", "", w = 82.5, r = 8)))
        assertEquals("12 reps", Show.target(WatchSet("", "", w = 0.0, r = 12)))
        assertEquals("20 kg assist × 8", Show.target(WatchSet("", "", w = -20.0, r = 8)))
        assertEquals("30 s", Show.target(WatchSet("", "", SetKind.Hold, 0.0, 30)))
        assertEquals("1:02:05", Show.clock(3725))
        assertEquals("1:05", Show.clock(65))
    }

    @Test fun thePartsOfAWorkoutFollowItsExercises() {
        val d = started().done("r1:s1", 60).done("r1:s2", 200).done("r2:s1", 400, 60.0)
        assertEquals(listOf(Part(t0, s(200), 16), Part(s(200), s(400), 8)), d.session!!.parts(s(500)))
    }

    /** What lib/features/watch/domain/watch_protocol.dart writes: whole numbers for doubles, names left out, fields this version does not know. */
    @Test fun readsWhatThePhoneWrites() {
        val live = json.decodeFromString(
            LiveState.serializer(),
            """{"v":1,"rev":1766800000000,"palette":{"accent":4286509722,"onAccent":4278917648,"warm":4294951237,"streak":4294937149,"background":1,"dark":true},
            "saver":false,"haptics":true,"follow":true,"reasons":[{"id":"justDidIt","label":"Just did it"}],"zones":[98,117,137,156,176],
            "active":{"name":"Arms","sid":"3","startedAt":1766800000000,"order":["9"],"exercises":[{"k":"4","a":"r1","x":"Curl","n":"Curl","grid":[10,12.5],"last":[{"w":10,"r":8}],
            "sets":[{"k":"9","a":"r1:w1","kind":"warmup","w":10,"r":8,"rest":60,"new":1}]}]},"acked":[]}""",
        )
        assertEquals("9", live.active!!.nextKey)
        assertEquals(4286509722L, live.palette!!.accent)
    }

    @Test fun packedMessagesComeBackWhole() = assertEquals("weight × 8 ✓", unpack(pack("weight × 8 ✓")))

    @Test fun theStreakGoesOnWithoutThePhone() {
        val x = StreakInfo(5, "2026-12-20", true, "2026-12-23", listOf("2026-12-20"))
        fun on(d: Int) = x.on(LocalDate.of(2026, 12, d))
        assertEquals(listOf(5, 5, 6, 7, 0), (20..24).map(::on))
    }
}

class LighterDayTest {
    private val s = json.decodeFromString<WatchSession>(
        """{"name":"Upper","sid":"7","order":["1","2","3"],"exercises":[{"k":"9","a":"r1","x":"b","n":"Raise","grid":[],"last":[],"day":"lighter","sets":[
        {"k":"1","a":"r1:s1","kind":"working","w":10,"r":11,"e":3,"rest":90,"done":true,"at":1,"alt":{"w":10,"r":15,"e":0,"rest":90}},
        {"k":"2","a":"r1:s2","kind":"working","w":10,"r":9,"e":3,"rest":0,"alt":{"w":10,"r":13,"e":0,"rest":90}},
        {"k":"3","a":"r1:d1","kind":"drop","w":7.5,"r":5,"e":2,"rest":90,"half":1}]}]}""",
    )

    @Test fun aYellowDaySwitchesHereAtOnceAndOnlyOpenSetsChange() {
        val deck = Deck(live = LiveState(active = s))
        assertEquals(false, deck.session!!.feelsGood)
        val full = deck.feelGood(true, now = 5)
        val now = full.session!!
        assertEquals("the done set stays, the drop is gone", listOf(11, 13), now.exercises[0].sets.map { it.r })
        assertEquals(90, now.exercises[0].sets[1].rest)
        assertEquals(listOf("1", "2"), now.order)
        assertEquals(true, now.feelsGood)
        val back = full.feelGood(false, 0, 6).session!!
        assertEquals(9, back.exercises[0].sets[1].r)
        assertEquals(false, back.feelsGood)
    }
}

class HeartTest {
    private val zones = listOf(100, 120, 140, 160, 180)
    private val t0 = 1_800_000_000_000L

    @Test fun zonesCountTheTimeBetweenReadings() {
        var h = HeartLog().plus(listOf(90.0, 110.0, 110.0, 150.0, 150.0).mapIndexed { i, b -> t0 + i * 5000L to b }, zones)
        assertEquals(listOf(10.0, 0.0, 5.0, 0.0, 0.0), h.zoneSeconds)
        h = h.plus(listOf(t0 + 300_000 to 150.0), zones)
        assertEquals("a silence counts for nothing", 5.0, h.zoneSeconds[2], 0.0)
        assertEquals(150.0, h.highest!!, 0.0)
    }

    @Test fun anOldOrImpossibleReadingIsLeftOut() =
        assertEquals(1, HeartLog().plus(listOf(t0 to 120.0, t0 to 130.0, t0 + 5000 to 0.0), emptyList()).times.size)

    @Test fun theShortVersionKeepsTheShapeAndTheGaps() {
        val h = HeartLog().plus((0 until 120).filter { it < 40 || it >= 80 }.map { t0 + it * 10_000L to if (it < 40) 100.0 else 150.0 }, emptyList())
        assertEquals(listOf(100, 100, 100, 100, 0, 0, 0, 0, 150, 150, 150, 150), h.steps(t0, t0 + 1_200_000, 12))
    }

    @Test fun healthConnectGetsAReadingEveryFiveSeconds() {
        val h = HeartLog().plus((0..12).map { t0 + it * 1000L to 100.0 + it }, emptyList())
        assertEquals(listOf(0, 100, 5, 105, 5, 110), h.compact(t0 + 60_000))
        assertEquals("nothing after the end", listOf(0, 100, 5, 105), h.compact(t0 + 8000))
    }

    @Test fun theSaverIsOnOnlyDuringAWorkout() {
        val s = BatterySaver(wanted = true, lowPower = false, inWorkout = false)
        assertFalse(s.isOn)
        assertTrue(s.copy(inWorkout = true).isOn)
        assertFalse(s.copy(inWorkout = true).showsGraph)
        assertTrue("the watch's own Battery Saver counts too", BatterySaver(false, true, true).isOn)
        assertEquals(10_000L, BatterySaver(false, false, true).beatEvery)
    }

    @Test fun inCardioEveryReadingGoesToThePhone() {
        for (saving in listOf(false, true)) {
            val s = BatterySaver(wanted = saving, lowPower = false, inWorkout = true)
            assertTrue("a new reading goes out at once", s.beatDue(cardio = true, since = 1000, fresh = true))
            assertFalse("readings that come in a bunch do not flood the link", s.beatDue(cardio = true, since = 200, fresh = true))
            assertFalse(s.beatDue(cardio = true, since = 3000, fresh = false))
            assertTrue("a sign of life without a reading", s.beatDue(cardio = true, since = 5000, fresh = false))
            assertFalse("lifting keeps its slow pace", s.beatDue(cardio = false, since = 9000, fresh = true))
            assertTrue("the sensor keeps its pace in cardio", s.frequent(cardio = true))
        }
        assertFalse(BatterySaver(true, false, true).frequent(cardio = false))
    }
}
