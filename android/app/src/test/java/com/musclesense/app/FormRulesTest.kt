package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test

/** Synthetic detector inputs exercise the event logic. They do not measure real-world accuracy. */
class FormRulesTest {
    private fun p(x:Int,y:Int,c:Float=1f) = PosePoint(x.toFloat(),y.toFloat(),c)
    private val stand = mapOf(SHOULDER to p(400,300), ELBOW to p(400,425), WRIST to p(400,550), HIP to p(400,510), KNEE to p(400,680), ANKLE to p(400,875))
    private val bent = mapOf(SHOULDER to p(400,420), HIP to p(350,620), KNEE to p(530,635), ANKLE to p(535,810))
    private val push = mapOf(SHOULDER to p(200,280), ELBOW to p(200,400), WRIST to p(200,530), HIP to p(450,355), KNEE to p(630,409), ANKLE to p(830,469))
    private val lower = mapOf(SHOULDER to p(200,400), ELBOW to p(342,427), WRIST to p(320,535), HIP to p(450,427), KNEE to p(630,451), ANKLE to p(830,469))
    private val curled = mapOf(SHOULDER to p(400,300), ELBOW to p(400,425), WRIST to p(300,345), HIP to p(400,510))
    private val reach = mapOf(SHOULDER to p(400,300), ELBOW to p(275,300), WRIST to p(150,300), HIP to p(400,510))
    private val rack = mapOf(SHOULDER to p(400,300), ELBOW to p(275,300), WRIST to p(275,175), HIP to p(400,510))
    private val overhead = mapOf(SHOULDER to p(400,300), ELBOW to p(365,175), WRIST to p(330,50), HIP to p(400,510))
    private val press = mapOf(SHOULDER to p(400,300), ELBOW to p(460,395), WRIST to p(337,365), HIP to p(400,510))
    private val row = mapOf(SHOULDER to p(400,300), ELBOW to p(445,420), WRIST to p(320,410), HIP to p(400,510))
    private val dipped = mapOf(SHOULDER to p(400,420), ELBOW to p(530,425), WRIST to p(530,550), HIP to p(400,630))
    private val seated = mapOf(SHOULDER to p(400,300), HIP to p(400,510), KNEE to p(580,510), ANKLE to p(580,680))
    private val legStraight = mapOf(SHOULDER to p(400,300), HIP to p(400,510), KNEE to p(580,510), ANKLE to p(750,510))
    private val prone = mapOf(SHOULDER to p(200,410), HIP to p(400,410), KNEE to p(580,410), ANKLE to p(750,410))
    private val proneBent = mapOf(SHOULDER to p(200,410), HIP to p(400,410), KNEE to p(580,410), ANKLE to p(580,240))
    private val gluteLow = mapOf(SHOULDER to p(200,620), HIP to p(400,620), KNEE to p(520,470), ANKLE to p(585,642))
    private val gluteHigh = mapOf(SHOULDER to p(200,620), HIP to p(378,510), KNEE to p(535,415), ANKLE to p(585,623))
    private val kick = mapOf(SHOULDER to p(300,300), HIP to p(500,320), ELBOW to p(425,300), WRIST to p(425,425))
    private val kickEnd = mapOf(SHOULDER to p(300,300), HIP to p(500,320), ELBOW to p(425,300), WRIST to p(550,300))
    private val lying = mapOf(SHOULDER to p(300,300), HIP to p(500,300), ELBOW to p(300,175), WRIST to p(300,50))
    private val lyingBent = mapOf(SHOULDER to p(300,300), HIP to p(500,300), ELBOW to p(300,175), WRIST to p(175,175))

    private fun flipped(points:Map<Int,PosePoint>) =
        points.mapKeys { it.key+1 }.mapValues { it.value.copy(x=1000-it.value.x) }

    private fun cycle(ids:List<String>,start:Map<Int,PosePoint>,end:Map<Int,PosePoint>,front:Boolean=false) {
        for(id in ids) {
            val action=actionFor(id)
            assertTrue(action.hasRules)
            assertEquals(front,action.needsBothArms)
            for(mirror in listOf(false,true)) {
                val meter=PoseCounter(action)
                var result=PoseReading()
                for((time,points) in listOf(0L to start,180L to start,410L to end,700L to end,980L to start,1240L to start)) {
                    val frame = if(front) points+flipped(points) else if(mirror) flipped(points) else points
                    result=meter.update(frame,1000,1000,time)
                    assertFalse("$id $time ${result.message}",result.caution)
                    assertNotNull(result.degrees)
                    if(time<1240)assertEquals(0,result.reps)
                }
                assertEquals(id,1,result.reps)
            }
        }
    }

    @Test fun dynamicRulesCountOneCycle() {
        cycle(listOf("squat", "box-squat"),stand,bent)
        cycle(listOf("push-up", "incline-push-up", "decline-push-up"),push,lower)
        cycle(listOf("biceps-curl", "hammer-curl", "barbell-curl", "reverse-curl", "cable-curl", "ez-curl"),stand,curled)
        cycle(listOf("db-front-raise", "bar-front-raise"),stand,reach)
        cycle(listOf("lateral-raise"),stand,reach,front=true)
        cycle(listOf("lateral-machine"),stand,reach,front=true)
        cycle(listOf("db-shoulder-press", "shoulder-press"),rack,overhead,front=true)
        cycle(listOf("pull-up", "chin-up", "assisted-pull-up"),overhead,rack,front=true)
        cycle(listOf("lat-pulldown"),overhead,rack,front=true)
        cycle(listOf("cable-pushdown"),curled,stand)
        cycle(listOf("preacher-machine"),stand,curled)
        cycle(listOf("chest-press"),press,reach)
        cycle(listOf("seated-row", "seated-cable-row"),reach,row)
        cycle(listOf("dip", "assisted-dip"),stand,dipped)
        cycle(listOf("leg-extension"),seated,legStraight)
        cycle(listOf("seated-leg-curl"),legStraight,seated)
        cycle(listOf("leg-curl"),prone,proneBent)
        cycle(listOf("glute-bridge", "band-bridge"),gluteLow,gluteHigh)
        cycle(listOf("hip-thrust"),gluteLow,gluteHigh)
        cycle(listOf("triceps-kickback"),kick,kickEnd)
        cycle(listOf("skullcrusher"),lying,lyingBent)
    }

    @Test fun missingAndUnevenArmHandling() {
        val front=PoseCounter(actionFor("lateral-raise"))
        assertNull(front.update(stand,1000,1000,0).side)
        val uneven=stand+flipped(reach)
        assertTrue(front.update(uneven,1000,1000,200).message.contains("不同步"))
        val hidden=uneven+(WRIST+1 to p(800,300,.1f))
        assertNull(front.update(hidden,1000,1000,400).side)
        val missing=uneven+(WRIST+1 to uneven.getValue(ELBOW+1))
        assertNull(front.update(missing,1000,1000,600).side)
    }

    @Test fun postureWarnings() {
        val knee=PoseCounter(actionFor("leg-extension"))
        assertTrue(knee.update(seated+(HIP to p(400,390)),1000,1000,0).caution)
        val seat=PoseCounter(actionFor("seated-cable-row"))
        seat.update(reach,1000,1000,0)
        assertTrue(seat.update(row+(SHOULDER to p(500,300)),1000,1000,200).message.contains("摆动"))
        val hip=PoseCounter(actionFor("glute-bridge"))
        assertTrue(hip.update(gluteHigh+(HIP to p(380,432)),1000,1000,0).message.contains("抬髋"))
    }

    @Test fun fallbackDoesNotPresumeRepetitions() {
        for(id in listOf("unknown","calf-raise","cable-fly","ab-crunch")) {
            val action=actionFor(id)
            assertFalse(action.hasRules)
            val meter=PoseCounter(action)
            for (time in 0L..3900L step 180L) {
                val frame=meter.update(stand,1000,1000,time)
                assertEquals("仅取景",frame.stage)
                assertEquals(0,frame.reps)
                assertEquals(0L,frame.heldMs)
                assertNull(frame.degrees)
            }
        }
    }
}
