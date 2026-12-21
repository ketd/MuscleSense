package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class TrainingPlanTest {
    private val start = LocalDate.of(2028, 2, 28) // Monday, leap year.
    private fun day(i: Int) = start.plusDays(i.toLong())
    private val plan = TrainingPlan(name="三分化", split="ppl", goal="增肌", start=start, alternate=true,
        days=listOf("推", "拉", "腿").map {
            PlanDay(it, listOf(PlanMove(it)), listOf(PlanMove("$it-2")))
        })

    @Test fun rollingKeepsTheSplitAndABIndependentFromRecovery() {
        val p = plan.copy(trainDays=2, restDays=1)
        assertNull(p.entry(day(-1)))
        assertEquals(listOf("推 A","拉 A","休息日","腿 A","推 B","休息日","拉 B","腿 B","休息日","推 A"),
            (0..9).map { p.entry(day(it))?.name })
        assertEquals("推-2", p.entry(day(4))?.moves?.first()?.id)
        assertEquals(day(55), p.end)
        assertNull(p.entry(day(56)))
        assertNotNull(p.copy(weeks=0).entry(day(50000)))
        assertEquals("推 B",p.copy(restDays=0).entry(day(3))?.name)
    }

    @Test fun weeklyBeginsMidweekAndDoesNotResetOnMondays() {
        val p = plan.copy(start=day(2), rhythm=Rhythm.Week, weekdays=listOf(1,5))
        assertEquals(listOf("休息日","休息日","推 A","休息日","休息日","拉 A"),
            (2..7).map { p.entry(day(it))?.name })
        assertEquals("腿 A",p.entry(day(11))?.name)
        assertEquals("推 B",p.entry(day(14))?.name)
        assertNotNull(p.copy(weekdays=emptyList()).problem())
    }

    @Test fun exactSequenceIncludesInsertedRestDays() {
        val p=plan.copy(rhythm=Rhythm.Exact, days=plan.days.take(1)+PlanDay("休",rest=true)+plan.days.last())
        assertEquals(listOf("推 A","休息日","腿 A","推 B","休息日","腿 B","推 A"),
            (0..6).map {p.entry(day(it))?.name})
        assertNotNull(p.copy(days=emptyList()).problem())
        assertNotNull(p.copy(days=listOf(PlanDay("推",listOf(PlanMove("推"))))).problem())
    }

    @Test fun delayExtendsEndAndSkipsProtectedSlots() {
        val locks=setOf(day(1),day(4))
        val shifted=plan.adjusted(Change(Adjustment.Delay,day(0)),locks)
        assertEquals(day(56),shifted.end)
        assertEquals("休息日",shifted.entry(day(0))?.name)
        assertEquals(plan.entry(day(0)),shifted.entry(day(2)))
        assertEquals(plan.entry(day(2)),shifted.entry(day(3)))
        assertEquals(plan.entry(day(3)),shifted.entry(day(5)))
        assertEquals(plan.entry(day(55)),shifted.entry(day(56)))
        locks.forEach { assertEquals(plan.entry(it),shifted.entry(it)) }
        assertEquals(plan,shifted.undo(locks))
        assertEquals(shifted,shifted.undo(locks+day(2)))
    }

    @Test fun swapAndSetAreLocalAndRespectFinishedDates() {
        val swap=Change(Adjustment.Swap,day(0),day(2))
        assertEquals(plan,plan.adjusted(swap,setOf(day(2))))
        val swapped=plan.adjusted(swap,emptySet())
        assertEquals(plan.entry(day(0)),swapped.entry(day(2)))
        assertEquals(plan.entry(day(2)),swapped.entry(day(0)))
        assertEquals(swapped,swapped.undo(setOf(day(0))))
        val only=swapped.adjusted(Change(Adjustment.Set,day(1),value=Routine.Rest),emptySet())
        assertFalse(only.entry(day(1))!!.train)
        assertEquals(plan,only.undo(emptySet()).undo(emptySet()))
        assertEquals(plan,plan.adjusted(Change(Adjustment.Delay,day(65)),emptySet()))
    }

    @Test fun editingAndCopyingPreserveRealRecords() {
        val locked=plan.copy(start=day(10)).preserve(plan,setOf(day(2)))
        assertEquals(plan.entry(day(2)),locked.entry(day(2)))
        assertNull(locked.entry(day(3)))
        val copy=locked.duplicate()
        assertNotEquals(copy.id,locked.id)
        assertTrue(copy.pinned.isEmpty())
    }

    private fun exercise(id:String,muscle:Int,gear:String="徒手") = Exercise(
        id,id,"胸部","胸大肌","",listOf(muscle),emptyList(),gear,"",emptyList(),"","","")

    @Test fun exclusionsNeverBackfillWithAnUnrelatedOrDuplicateExercise() {
        val p=Profile(avoid=listOf("avoid"),available=listOf("哑铃"))
        val ids=listOf("avoid","machine","body")
        val split=SplitTemplate("demo","推","",listOf(SplitDay("推",emptyList(),ids,ids)))
        val catalog=listOf(exercise("avoid",1),exercise("machine",2,"哑铃、训练凳"),
            exercise("wrong",3), exercise("body",1),exercise("alternate",1,"哑铃"))
        val day=split.prepare(p,catalog,30).single()
        assertEquals(listOf("alternate","body"),day.a.map { it.id })
        assertEquals(day.a,day.b)
        assertTrue(day.a.all { it.sets==2 && it.kg==0.0 })
        assertEquals(30,p.move("plank").reps)
    }

    @Test fun atlasAndSearchShareTheFilteredPoolIncludingSecondaryMuscles() {
        val catalog = listOf(exercise("push",1), exercise("row",2).copy(secondaryIds=listOf(1)),
            exercise("restricted",1,"哑铃"), exercise("avoid",1))
        val p=Profile(avoid=listOf("avoid"),available=listOf("徒手"))
        val pool=p.pickerPool(catalog,"push",avoiding=false)
        assertEquals(listOf("row"),pool.filter{it.involves(1)}.map{it.id})
        assertEquals(pool,pool.matching("胸大肌",null))
        assertEquals(catalog,p.pickerPool(catalog,"",avoiding=true))
    }
}
