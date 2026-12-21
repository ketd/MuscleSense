package com.musclesense.app

import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.*
import org.junit.Test

class MotionClipTest {
    private fun sample(frames: Int = 5): ByteBuffer {
        val bytes = ByteBuffer.allocate(48 + 3 * 4 + 3 * 4 + frames * 3 * 8).order(ByteOrder.LITTLE_ENDIAN)
        bytes.put("MSA1".toByteArray())
        bytes.putInt(3).putInt(3).putInt(frames)
        bytes.putFloat(4f).putFloat(1.8f).putFloat(40f).putFloat(20f)
        bytes.putFloat(-.9f).putFloat(.1f).putFloat(.2f).putFloat(.3f)
        bytes.putInt(0).putInt(2).putInt(1)
        bytes.rewind()
        return bytes
    }

    @Test
    fun gpuOffsetsAndSymmetricKeyInterpolation() {
        val data = sample()
        val clip = MotionClip(data)
        assertEquals(0, data.position())
        assertEquals(48, clip.indexOffset)
        assertEquals(60, clip.colorOffset)
        assertEquals(72, clip.poseOffset)
        assertEquals(24, clip.poseStride)
        assertEquals(0f, clip.keyAt(0f), 0f)
        assertEquals(4f, clip.keyAt(.5f), 0f)
        assertEquals(2f, clip.keyAt(.25f), 1e-5f)
        assertEquals(2f, clip.keyAt(.75f), 1e-5f)
        assertEquals(clip.keyAt(.19f), clip.keyAt(.81f), 1e-5f)
        assertEquals(0f, clip.keyAt(1f), 0f)
        assertEquals(0f, MotionClip(sample(1)).keyAt(.5f), 0f)
    }

    @Test
    fun corruptFilesAreRejectedBeforeRendering() {
        for (invalid in listOf(
            sample().putInt(0, 0), sample().putInt(4, Int.MAX_VALUE), sample().putInt(8, 4),
            sample(0), sample(33), sample().putFloat(16, 0f), sample().putFloat(20, Float.NaN),
            sample().putInt(48, -1), sample().putInt(56, 3), sample().apply { limit(capacity() - 1) },
        )) assertThrows(IllegalArgumentException::class.java) { MotionClip(invalid) }
    }

    @Test
    fun fullOrbitAndTiltLimitsRespectTheAuthoredCamera() {
        val clip = MotionClip(sample())
        val rotated = MotionCamera().orbit(-2f, 1f, clip.elevation)
        assertEquals(150f, rotated.yaw, 1e-5f)
        assertEquals(80f, rotated.tilt + clip.elevation, 1e-5f)
        val below = rotated.orbit(0f, -3f, clip.elevation)
        assertEquals(-80f, below.tilt + clip.elevation, 1e-5f)
    }

    @Test
    fun zoomAroundCentroidAndPanCannotLoseTheSubject() {
        val view = MotionCamera().pinch(2f, .3f, -.2f)
        assertEquals(-.3f, view.shiftX, 1e-5f)
        assertEquals(.2f, view.shiftY, 1e-5f)
        val edge = view.pinch(9f, dx = 99f, dy = -99f)
        assertEquals(3.5f, edge.zoom, 0f)
        assertEquals(1.25f, edge.shiftX, 0f)
        assertEquals(-1.25f, edge.shiftY, 0f)
        val fitted = edge.pinch(.1f)
        assertEquals(1f, fitted.zoom, 0f)
        assertEquals(0f, fitted.shiftX, 0f)
        assertEquals(0f, fitted.shiftY, 0f)
    }
}
