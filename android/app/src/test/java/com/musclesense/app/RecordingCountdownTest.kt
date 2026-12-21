package com.musclesense.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RecordingCountdownTest {
    @Test fun stableFramingThenThreeFullSeconds() {
        var setup = RecordingCountdown()
        for (t in 0L..3600L step 100L) {
            setup = setup.observe(t, true)
            val expected = when {
                t < 600 -> null
                t < 1600 -> 3
                t < 2600 -> 2
                t < 3600 -> 1
                else -> 0
            }
            assertEquals("Time $t", expected, setup.digit)
        }
    }

    @Test fun leavingFrameEvenAtLastInstantRestartsPreparation() {
        var setup = RecordingCountdown()
        for (t in 0L..3500L step 100L) setup = setup.observe(t, true)
        assertEquals(1, setup.digit)
        setup = setup.observe(3600, false)
        assertNull(setup.digit)
        for (t in 3700L..4200L step 100L) {
            setup = setup.observe(t, true)
            assertNull(setup.digit)
        }
        assertEquals(3, setup.observe(4300, true).digit)
    }

    @Test fun stalledOrRewoundClockCannotTriggerRecording() {
        var setup = RecordingCountdown()
        for (t in 0L..3300L step 100L) setup = setup.observe(t, true)
        assertFalse(setup.stale(3800))
        assertTrue(setup.stale(3801))
        assertNull(setup.observe(3801, true).digit)
        assertNull(setup.observe(0, true).digit)
        assertNull(setup.observe(12000, true).digit)
    }
}
