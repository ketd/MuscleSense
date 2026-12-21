package com.musclesense.app

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset
import org.junit.Assert.*
import org.junit.Test

class HealthMappingTest {
    private val t = Instant.parse("2026-01-02T02:03:04Z")
    private val now = LocalDate.of(2026,1,2)
    private val metrics = listOf(BodyMetric("weight","体重","kg","基础",min=0.01,max=1500.0),
        BodyMetric("fatPct","体脂率","%","基础",min=0.0,max=100.0),
        BodyMetric("height","身高","cm","基础",min=1.0,max=300.0))
    private fun sample(key:String,value:Double,source:String="test") =
        HealthPoint(t,ZoneOffset.ofHours(-5),source,key,value)
    @Test fun retainsLocalDateAndSourceAndPercentage() {
        val preview=healthPreview(listOf(sample("fatPct",20.5),sample("weight",65.0),
            sample("height",177.0,"other")),emptyList(),metrics,now,ZoneOffset.UTC)
        assertEquals(2,preview.records.size)
        assertEquals(now.minusDays(1),preview.records.first().date)
        assertEquals(mapOf("fatPct" to 20.5,"weight" to 65.0),preview.records.first().values)
        assertTrue(preview.records.last().source.contains("other"))
    }
    @Test fun dedupPartialAndInvalidData() {
        val previous = BodyRecord(date=now.minusDays(1),values=mapOf("weight" to 70.5,"height" to 165.0))
        val preview=healthPreview(listOf(sample("weight",70.50000000001),sample("fatPct",104.0),
            sample("height",165.0),sample("weight",69.9),sample("weight",69.9,"second"),
            sample("weight",Double.NaN),sample("fatPct",0.0)),listOf(previous),metrics,now)
        assertEquals(5,preview.skipped)
        assertEquals(mapOf("weight" to 69.9,"fatPct" to 0.0),preview.records.single().values)
    }
    @Test fun stableIdAndActiveDurationOnlyAfterFinishing() {
        val set=WorkoutSet("squat",8,30.0,STANDARD,true)
        val move=WorkoutMove(PlanMove("squat"),"squat",listOf(set))
        val record=WorkoutRecord("123","plan",now,"title",listOf(move),1000L,notes="do not send")
        assertNull(record.healthWorkout(20000L))
        val closed=record.pause(6000L).close(10000L)
        val export=closed.healthWorkout(20000L)!!
        assertEquals(5L,export.activeSeconds)
        assertEquals(Instant.ofEpochMilli(10000L),export.end)
        assertFalse(export.toString().contains("do not send"))
        assertEquals(export.key,closed.healthWorkout(25000L)?.key)
        assertNull(closed.copy(moves=emptyList()).healthWorkout(20000L))
        assertNull(closed.healthWorkout(5000L))
    }
}
