package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test

class FilmTimelineTest {
    @Test fun switchesRemainInOneFilm() {
        val t=FilmTimeline("squat")
        t.read(1200,PoseReading(reps=1))
        t.read(1270,PoseReading(reps=1))
        assertEquals(1,t.set(1320))
        t.switch("squat",1340)
        t.switch("push-up",4000)
        assertEquals(1,t.set(4900))
        t.read(6200,PoseReading(reps=1))
        val rows=t.snapshot()
        assertEquals(listOf(0L,1200L,1320L,4000L,4900L,6200L),rows.map{it.at})
        assertEquals(2,rows.count{it.kind==FilmKind.Exercise})
        assertEquals(2,rows.count{it.kind==FilmKind.Rep})
        assertEquals(2,rows.count{it.kind==FilmKind.Set})
        assertEquals("push-up",rows.last().exercise)
    }
    @Test fun debounceAndFraming() {
        val t=FilmTimeline("squat")
        val caution=PoseReading(side=1,caution=true,message="请调整")
        assertFalse(t.read(0,caution.copy(side=null)))
        assertFalse(t.read(600,caution))
        assertFalse(t.read(720,caution))
        assertFalse(t.read(750,PoseReading()))
        assertFalse(t.read(850,caution))
        assertTrue(t.read(1200,caution))
        assertFalse(t.read(1800,caution))
        assertFalse(t.read(6900,caution))
        assertEquals(1,t.snapshot().count{it.kind==FilmKind.Cue})
        assertFalse(t.read(7900,PoseReading()))
        assertFalse(t.read(8100,caution))
        assertTrue(t.read(8500,caution))
    }
    @Test fun pauseAndSwitchBreakWarningWindow() {
        val t=FilmTimeline("squat")
        val warning=PoseReading(caution=true,side=0,message="调整")
        assertFalse(t.read(0,warning))
        t.breakCue()
        assertFalse(t.read(400,warning))
        assertTrue(t.read(900,warning))
        t.switch("biceps-curl",1000)
        assertFalse(t.read(1100,warning))
        assertTrue(t.read(1450,warning))
    }
    @Test fun longRecordings() {
        assertEquals("00:00",movieTime(0))
        assertEquals("01:01",movieTime(61000))
        assertEquals("2:11:02",movieTime(7_862_000))
        val t=FilmTimeline("squat")
        t.set(7_862_000)
        assertEquals(7_862_000L,t.snapshot().last().at)
    }
}
