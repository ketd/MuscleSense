package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test

class PoseAnalysisTest {
    private fun p(x:Int,y:Int) = PosePoint(x.toFloat(),y.toFloat())
    private val standing = mapOf(
        SHOULDER to p(400,200), HIP to p(400,450), KNEE to p(400,640), ANKLE to p(400,850),
        ELBOW to p(400,380),WRIST to p(400,530),
    )
    private val squat = standing + mapOf(SHOULDER to p(400,350), HIP to p(300,600), KNEE to p(500,620),
        ANKLE to p(500,850))
    private val curl = standing + (WRIST to p(520,295))
    private val support = mapOf(
        SHOULDER to p(200,280), ELBOW to p(200,400), WRIST to p(200,530),
        HIP to p(450,355), KNEE to p(630,409), ANKLE to p(830,469),
    )
    private val forearm = support + (WRIST to p(83,398))
    private val lowered = support + mapOf(SHOULDER to p(200,400), ELBOW to p(342,427), WRIST to p(320,535),
        HIP to p(450,427))
    private fun PoseCounter.frame(m:Map<Int,PosePoint>,at:Long) = update(m,1000,1000,at)

    @Test fun squatRequiresFullCycleAndDoesNotCountTwiceAtRest() {
        val engine = PoseCounter(PoseAction.Squat)
        engine.frame(squat,0)
        engine.frame(squat,200)
        engine.frame(standing,350)
        assertEquals(0,engine.frame(standing,500).reps)
        assertEquals(0,engine.frame(squat,690).reps)
        assertEquals(0,engine.frame(squat,860).reps)
        engine.frame(squat,1210)
        engine.frame(standing,1280)
        assertEquals(1,engine.frame(standing,1510).reps)
        assertEquals(1,engine.frame(standing,1750).reps)
    }

    @Test fun tooFastAndMomentaryThresholdDoNotCount() {
        val e=PoseCounter(PoseAction.Curl)
        e.frame(standing,0);e.frame(standing,150)
        e.frame(curl,250);e.frame(curl,410);e.frame(standing,500)
        assertEquals(0,e.frame(standing,660).reps)
        e.frame(curl,800);e.frame(standing,870);e.frame(standing,1200)
        assertEquals(0,e.frame(standing,1560).reps)
    }

    @Test fun droppingOutOrSwitchingSideNeverStitchesTwoReps() {
        val e=PoseCounter(PoseAction.Curl)
        e.frame(standing,0); e.frame(standing,180)
        e.frame(curl,400); e.frame(curl,690)
        assertNull(e.frame(standing.mapKeys { it.key+1 },730).side)
        assertNull(e.frame(standing+(ELBOW to p(400,360).copy(confidence=.12f)),800).degrees)
        assertNull(e.frame(emptyMap(),970).side)
        e.frame(standing,1230)
        assertEquals(0,e.frame(standing,1600).reps)
        e.frame(curl,1900); e.frame(curl,2130)
        e.pause()
        e.frame(standing,2550)
        assertEquals(0,e.frame(standing,2820).reps)
    }

    @Test fun mirroredPushUpAndCurlUseRightLimb() {
        for ((action,pair) in listOf(PoseAction.PushUp to (support to lowered),PoseAction.Curl to (standing to curl))) {
            val e=PoseCounter(action)
            val (a,b)=pair.toList().map { m ->
                m.mapKeys { it.key+1 }.mapValues { it.value.copy(x=1000-it.value.x) }
            }
            e.frame(a,0);e.frame(a,200)
            e.frame(b,520);e.frame(b,820);e.frame(a,1140)
            val end=e.frame(a,1330)
            assertEquals(1,end.reps)
            assertEquals(1,end.side)
        }
    }

    @Test fun plankDoesNotTimeUnseenFaultyOrUprightFrames() {
        val e=PoseCounter(PoseAction.Plank)
        assertNull(e.frame(standing,100).degrees)
        e.frame(forearm,200)
        assertEquals(200,e.frame(forearm,400).heldMs)
        val fault=e.frame(forearm+(HIP to p(450,216)),600)
        assertTrue(fault.caution)
        assertEquals(200,fault.heldMs)
        e.frame(forearm,800); e.frame(emptyMap(),900)
        e.frame(forearm,1290)
        assertEquals(200,e.frame(forearm,4100).heldMs)
        assertEquals(450,e.frame(forearm,4350).heldMs)
    }

    @Test fun malformedOrFrontalFramesSuppressAngles() {
        val e=PoseCounter(PoseAction.Squat)
        assertNull(e.frame(standing+(HIP to p(-40,420)),100).degrees)
        assertNull(e.frame(standing+(KNEE to p(400,640).copy(x=Float.NaN)),200).degrees)
        assertNull(e.frame(standing+(KNEE to p(400,450)),320).degrees)
        val front=standing+mapOf(SHOULDER+1 to p(606,200),HIP+1 to p(557,430))
        assertNull(e.frame(front,540).degrees)
    }

    @Test fun angleStaysFiniteAndCorrectiveMessagesTrigger() {
        assertNull(poseAngle(p(0,0),p(0,0),p(20,10)))
        val e=PoseCounter(PoseAction.Curl)
        val out=e.frame(curl+(ELBOW to p(532,368)),50)
        assertTrue(out.caution)
        assertTrue(out.message.contains("上臂"))
        val squatHint=PoseCounter(PoseAction.Squat).frame(squat+(SHOULDER to p(570,500)),120)
        assertTrue(squatHint.message.contains("前倾"))
    }

    @Test fun pushUpProjectedElbowRequiresStableSupportsAndTrunkDescent() {
        val lower = support + mapOf(SHOULDER to p(200,385), ELBOW to p(240,464),
            WRIST to p(200,530), HIP to p(450,418), KNEE to p(630,441))
        val projected = poseAngle(lower.getValue(SHOULDER),lower.getValue(ELBOW),lower.getValue(WRIST))!!
        assertTrue(projected > 105 && projected < 135)
        val e=PoseCounter(PoseAction.PushUp)
        e.frame(support,0);e.frame(support,200)
        e.frame(lower,400);e.frame(lower,700)
        e.frame(support,1000)
        assertEquals(1,e.frame(support,1200).reps)
    }

    @Test fun plankAndCameraShiftNeverTriggerPushUp() {
        val e=PoseCounter(PoseAction.PushUp)
        e.frame(support,0);e.frame(support,200)
        val translated=support.mapValues { it.value.copy(y=it.value.y+123) }
        e.frame(translated,400);e.frame(translated,700)
        e.frame(support,1000)
        assertEquals(0,e.frame(support,1200).reps)
        val zoom=support.mapValues { it.value.copy(x=it.value.x*.8f,y=it.value.y*.8f) }
        e.frame(zoom,1400);e.frame(zoom,1600)
        e.frame(support,1900)
        assertEquals(0,e.frame(support,2150).reps)
        e.pause()
        for(t in 0L..2500L step 160) assertEquals(0,e.frame(forearm,t).reps)
        assertEquals(0,PoseCounter(PoseAction.Plank).frame(support,30).heldMs)
    }

    @Test fun projectedElbowAloneAndMaskedKneeDoNotCount() {
        val e=PoseCounter(PoseAction.PushUp)
        val small=support + (ELBOW to p(262,411))
        e.frame(support,0);e.frame(support,200)
        e.frame(small,400);e.frame(small,670)
        e.frame(support,1000)
        assertEquals(0,e.frame(support,1200).reps)
        val masked=lowered+(KNEE to p(600,420).copy(confidence=.16f))
        assertNull(e.frame(masked,1400).side)
        e.frame(masked,1780);e.frame(support,2100)
        assertEquals(0,e.frame(support,2400).reps)
    }

    @Test fun squatFromFrontCountsHeightCyclesOnlyWithBothFeetAndNoProjectedAngle() {
        fun pair(shoulderY:Int, hipY:Int, feetY:Int=850):Map<Int,PosePoint> {
            val one=mapOf(SHOULDER to p(400,shoulderY),HIP to p(435,hipY),
                KNEE to p(400,650),ANKLE to p(395,feetY))
            return one + one.entries.associate { (id,q) -> id+1 to q.copy(x=1000-q.x) }
        }
        val up=pair(200,440)
        val down=pair(432,620)
        fun cycle(bottom: Map<Int,PosePoint>, gap:Long=0L):PoseReading {
            val meter=PoseCounter(PoseAction.Squat)
            for ((ms,body) in listOf(0L to up,200L to up,450L to bottom,730L to bottom,970L+gap to up)) {
                assertNull(meter.frame(body,ms).degrees)
            }
            return meter.frame(up,1170L+gap)
        }
        val done=cycle(down)
        assertEquals(1,done.reps)
        assertTrue(done.pairedView)
        assertEquals(0,cycle(pair(315,505)).reps) // torso bend
        assertEquals(0,cycle(pair(432,620,720)).reps) // camera or feet moved
        assertEquals(0,cycle(down-(ANKLE+1)).reps)
        assertEquals(0,cycle(down,600L).reps)
        assertEquals(0,cycle(down+(HIP+1 to up.getValue(HIP+1))).reps)
    }

    @Test fun framingGuidesDistanceCroppingAndBothArmsByAction() {
        fun tip(points:Map<Int,PosePoint>)=setupHint(PoseAction.Squat,points,1000,1000)
        assertNull(tip(standing))
        assertTrue(tip(standing-ANKLE)!!.contains("后退"))
        assertTrue(tip(standing+(ANKLE to p(400,980)))!!.contains("活动空间"))
        assertTrue(tip(standing+(ANKLE to p(995,800)))!!.contains("中间"))
        assertTrue(tip(standing.mapValues { (_,p) -> p.copy(x=400+p.x/4,y=400+p.y/4) })!!.contains("靠近"))
        assertNotNull(setupHint(actionFor("lateral-raise"),standing,1000,1000))
        assertNotNull(tip(emptyMap()))
    }

    @Test fun frontCurlsNeedBothWristsAndNeverReportAProjectedElbowAngle() {
        fun cycle(sync:Boolean):PoseReading {
            val engine=PoseCounter(PoseAction.Curl)
            var last=PoseReading()
            for ((ms,arm) in listOf(0L to standing,200L to standing,450L to curl,
                    670L to curl,1000L to standing,1200L to standing)) {
                val right=(if(sync) arm else standing).entries.associate { (id,p) -> id+1 to p.copy(x=1000-p.x) }
                last=engine.frame(arm+right,ms)
            }
            return last
        }
        val done=cycle(true)
        assertEquals(1,done.reps)
        assertTrue(done.pairedView)
        assertNull(done.degrees)
        assertEquals(0,cycle(false).reps)
    }
}
