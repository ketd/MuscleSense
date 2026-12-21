package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

class WorkoutTest {
    private val press = PlanMove("flat-press", sets = 3, kg = 32.5)
    private val row = PlanMove("bent-over-row", sets = 2)
    private val timed = PlanMove("plank", sets = 1, reps = 40, kg = 20.0)

    private fun session(vararg moves: PlanMove) = WorkoutRecord(
        "session", "split", LocalDate.of(2026, 12, 21), "推",
        moves.map { initialMove(it, emptyList()) }, 1000L,
    )

    @Test
    fun onlyLoggedRowsCountAndDuplicateTapsAreIdempotent() {
        val original = session(press)
        val session = original.log(0, 0, 6000)
        assertEquals(1, session.totalSets)
        assertEquals(3, session.expectedSets)
        assertEquals(325.0, session.kg, 0.0)
        assertEquals(session, session.log(0, 0, 8000))
        assertEquals(0, original.totalSets)
        assertEquals(0.0, original.kg, 0.0)
        val archived = session.close(8000)
        assertEquals(7L, archived.seconds)
        assertEquals(archived, archived.resume(10200))
        assertEquals(archived, archived.log(0, 1, 10300))
    }

    @Test
    fun pausePreservesRestAndElapsedAcrossBackgroundTime() {
        val running = session(press).log(0, 0, 5000)
        val paused = running.pause(25000)
        assertEquals(70_000L, paused.remaining(120000))
        assertEquals(24_000L, paused.elapsed(130000))
        assertEquals(paused, paused.log(0, 1, 140000))
        assertEquals(paused, paused.pause(150000))
        val back = paused.resume(200000)
        assertEquals(64_000L, back.remaining(206000))
        assertEquals(30_000L, back.elapsed(206000))
        assertEquals(79_000L, back.adjustRest(15, 206000).remaining(206000))
        assertEquals(0L, back.adjustRest(0, 206000).remaining(206000))
        assertEquals(0L, back.remaining(9999999))
        assertEquals(24L, paused.close(500000).seconds)
    }

    @Test
    fun supersetPairsAlternateWithoutRestBetweenPartnersAndFinishUnequalSets() {
        val plan = session(press.copy(kind = SUPER), row, timed)
        assertEquals(1, plan.partner(0))
        assertEquals(0, plan.partner(1))
        assertNull(plan.partner(2))
        val first = plan.log(0, 0, 2000)
        assertEquals(1, first.current)
        assertEquals(0L, first.remaining(2000))
        val afterPair = first.log(1, 0, 3000)
        assertEquals(0, afterPair.current)
        assertEquals(90000L, afterPair.remaining(3000))
        val extra = afterPair.log(0, 1, 94000).log(1, 1, 95000)
        assertEquals(0, extra.current)
        val plank = extra.log(0, 2, 185000)
        assertEquals(2, plank.current)
        val end = plank.log(2, 0, 300000)
        assertEquals(0L, end.remaining(300000))
        assertTrue(end.completed)
        assertEquals(6, end.totalSets)
        assertEquals(32.5 * 10 * 3, end.kg, 0.0)
    }

    @Test
    fun dropsContinueIntoEachOtherButRestBeforeNextExercise() {
        val start = session(press.copy(kind = DROP), row)
        val first = start.log(0, 0, 1000)
        val second = first.log(0, 1, 2000)
        assertEquals(0L, first.restUntil)
        assertEquals(0L, second.restUntil)
        val last = second.log(0, 2, 3000)
        assertEquals(1, last.current)
        assertEquals(90_000L, last.remaining(3000))
    }

    @Test
    fun midExerciseReplacementRetainsCompletedRowsAndDoesNotCarryUnrelatedWeights() {
        val started = session(press).log(0, 0, 3500)
        val swapped = started.updateMove(0) { it.alternate("plank", emptyList()) }
        val move = swapped.moves.single()
        assertEquals(press, move.target)
        assertEquals(started.moves.single().sets.first(), move.sets.first())
        assertEquals(30, move.sets[1].reps)
        assertEquals(0.0, move.sets[1].kg, 0.0)
        val finished = swapped.log(0, 1, 100000).close(101000)
        assertEquals(325.0, finished.kg, 0.0)
        val history = listOf(finished)
        assertEquals(1, history.previous(press.id).size)
        assertEquals("plank", history.previous("plank").single().exerciseId)
        assertEquals(32.5, initialMove(press.copy(kg = 0.0), history).sets.last().kg, 0.0)
        assertEquals(50.0, initialMove(press.copy(kg = 50.0), history).sets.first().kg, 0.0)
        val undo = move.editSet(0, move.sets[1], false)
        assertEquals(0, undo.count)
        assertEquals("plank", undo.sets.first().exerciseId)
    }

    @Test
    fun editPropagationAndAddedSetsExcludeDoneRowsAndOldExertion() {
        val started = session(press).log(0, 1, 2000).moves.first()
        val first = started.sets[0].copy(kg = 11.5, reps = 8, kind = WARMUP, rpe = 7)
        val edited = started.editSet(0, first, true)
        assertEquals(first, edited.sets[0])
        assertEquals(started.sets[1], edited.sets[1])
        assertEquals(11.5, edited.sets[2].kg, 0.0)
        assertEquals(8, edited.sets[2].reps)
        assertEquals(STANDARD, edited.sets[2].kind)
        val extra = edited.addSet(emptyList())
        assertNull(extra.sets.last().rpe)
        assertEquals(4, extra.sets.size)
        assertEquals(1, extra.count)
    }

    @Test
    fun nextLocalReminderRespectsClockChangeAndDoesNotRepeatImmediately() {
        val zone = ZoneId.of("America/New_York")
        val now = ZonedDateTime.of(2026, 3, 7, 18, 0, 0, 0, zone)
        val next = nextReminder(now, 18 * 60)
        assertEquals(18, next.hour)
        assertEquals(8, next.dayOfMonth)
        assertEquals(23 * 60 * 60L, next.toEpochSecond() - now.toEpochSecond())
        assertEquals(now, nextReminder(now.minusMinutes(5), 18 * 60))
    }
}
