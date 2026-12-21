package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class BodyProgressTest {
    private val today=LocalDate.of(2026,1,2)
    @Test fun datedAgeSnapshotsNeverUseCurrentAgeForOldTests() {
        val profile=Profile(age="37",height="170")
        val old=BodyRecord(date=today.minusDays(1))
        assertNull(old.snap(profile,today).snapshot?.age)
        val exact=profile.copy(birthDate="2000-01-02")
        assertEquals(25,old.snap(exact,today).snapshot?.age)
        assertEquals(26,exact.effectiveAge(today))
        val frozen=old.snap(exact,today)
        assertEquals(frozen,frozen.snap(profile.copy(height="187"),today))
    }

    @Test fun atlasLimbsAreDistinctFromTrunk() {
        assertEquals(0,siteIndex(42))
        assertEquals(1,siteIndex(84))
        assertEquals(2,siteIndex(24))
        assertFalse(siteIndex(53)==siteIndex(60))
        assertFalse(siteIndex(11)==siteIndex(98))
        for(m in 1..109) assertTrue(siteIndex(m) in 0..8)
    }

    @Test fun useActualMovementForCompletedWorkingSetsOnly() {
        val rows=listOf(
            WorkoutSet("a",9,8.0,STANDARD,true), WorkoutSet("a",10,8.0,STANDARD,true),
            WorkoutSet("a",10,10.0,WARMUP,true), WorkoutSet("a",10,9.0,STANDARD,false),
            WorkoutSet("b",12,6.0,STANDARD,true))
        val workout=WorkoutRecord("id","",today,"",listOf(WorkoutMove(PlanMove("a"),"b",rows)),0)
        val records=listOf(workout)
        val e=Exercise("a","","","","",listOf(1,1,2),listOf(3),"","",emptyList(),"","","")
        val catalog=mapOf("a" to e,"b" to e.copy(id="b",primaryIds=listOf(3)))
        assertEquals(mapOf(1 to 2,2 to 2,3 to 1),records.primaryCounts(catalog))
        val marks=records.strengthMarks()
        assertEquals(rows[1],marks["a"]?.set)
        assertEquals(rows.last(),marks["b"]?.set)
    }

    @Test fun relativeAndEpleyAreRestrictedToLoadedSets() {
        val set=WorkoutSet("flat-press",6,60.0,STANDARD,true,10)
        val mark=StrengthMark(today,set)
        assertEquals(.75,mark.relative(80.0)!!,1e-8)
        assertEquals(72.0,mark.estimatedMax!!,1e-8)
        assertNull(mark.relative(null))
        assertNull(mark.relative(0.0))
        for(s in listOf(set.copy(kg=0.0),set.copy(exerciseId="assisted-pull-up"),set.copy(exerciseId="plank"))) {
            assertNull(mark.copy(set=s).relative(80.0))
            assertNull(mark.copy(set=s).estimatedMax)
        }
        for(s in listOf(set.copy(rpe=9),set.copy(rpe=null),set.copy(reps=1),set.copy(reps=11)))
            assertNull(mark.copy(set=s).estimatedMax)
    }

    @Test fun completionExcludesRestPendingPartialAndOtherPlans() {
        val plan=TrainingPlan(name="Test",split="test",goal="Test",start=today,
            days=listOf(PlanDay("a",listOf(PlanMove("a")))),trainDays=2,restDays=1)
        val set=WorkoutSet("a",6,10.0,STANDARD,true)
        val done=WorkoutRecord("id",plan.id,today,"",
            listOf(WorkoutMove(PlanMove("a"),"a",listOf(set))),0,finishedAt=10L)
        val incomplete=done.copy(date=today.plusDays(1),moves=listOf(
            WorkoutMove(PlanMove("a"),"a",listOf(set,set.copy(done=false)))))
        val rows=listOf(done,done,incomplete,done.copy(planId="b",date=today.plusDays(1)))
        assertEquals(1 to 2,plan.completion(today,today.plusDays(2),rows))
        assertEquals(1 to 1,plan.completion(today,today,rows))
    }
}
