package com.musclesense.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AtlasCameraTest {
    @Test
    fun posteriorExercisesCenterOnTheTargetRatherThanTheGenericThighView() {
        val calf = atlasView("腿部", "calf-raise")
        val glute = atlasView("腿部", "glute-bridge")
        val extension = atlasView("腿部", "leg-extension")
        assertTrue(calf.centerY < extension.centerY && glute.centerY > extension.centerY)
        assertTrue(calf.yaw > 90f && glute.yaw > 90f && extension.yaw < 90f)
        assertEquals(atlasView("肩部"), atlasView("肩部", "lateral-raise"))
    }

    @Test
    fun panAndZoomStayWithinBodyAndResetAtMinimumZoom() {
        val enlarged = AtlasCamera(0f).transformed(410f, 9f, 8f)
        assertEquals(50f, enlarged.yaw, 0.0001f)
        assertEquals(4f, enlarged.zoom, 0.0001f)
        assertEquals(0.375f, enlarged.shift, 0.0001f)
        val reset = enlarged.transformed(0f, 0.01f, 0f)
        assertEquals(1f, reset.zoom, 0.0001f)
        assertEquals(0f, reset.shift, 0.0001f)
    }

    @Test
    fun framingTracksModelScaleAndNarrowViewport() {
        val view = atlasView(null)
        val camera = AtlasCamera(180f)
        val male = camera.projected(view, 0.65f, BodyModel.Male)
        val female = camera.projected(view, 0.65f, BodyModel.Female)
        assertEquals(male.height * 0.963f, female.height, 0.001f)
        assertEquals(male.centerY * 0.963f, female.centerY, 0.001f)
        assertEquals(180f, female.yaw, 0f)
        assertEquals(0.76f, camera.projected(view, 0.3f, BodyModel.Male).height * 0.3f, 0.001f)
    }
}
