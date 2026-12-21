package com.musclesense.app

import java.io.Serializable
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.cos

/** The header and byte offsets for a single MSA1 mesh with shared topology. */
internal class MotionClip(data: ByteBuffer) {
    val vertices: Int
    val indices: Int
    val frames: Int
    val durationSec: Float
    val span: Float
    val yaw: Float
    val elevation: Float
    val floorY: Float
    val groundX: Float
    val groundZ: Float
    val shadowRadius: Float

    val indexOffset = 48
    val colorOffset: Int
    val poseOffset: Int
    val poseStride: Int

    init {
        val reader = data.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        require(reader.remaining() >= indexOffset && reader.int == 0x3141534D)
        vertices = reader.int
        indices = reader.int
        frames = reader.int
        require(vertices in 1..250_000 && indices in 3..1_500_000 && indices % 3 == 0)
        require(frames in 1..32)
        durationSec = reader.float
        span = reader.float
        yaw = reader.float
        elevation = reader.float
        floorY = reader.float
        groundX = reader.float
        groundZ = reader.float
        shadowRadius = reader.float
        require(durationSec.isFinite() && durationSec > 0 && span.isFinite() && span > 0)
        require(yaw.isFinite() && elevation.isFinite() && floorY.isFinite())
        require(groundX.isFinite() && groundZ.isFinite() && shadowRadius.isFinite() && shadowRadius >= 0f)

        colorOffset = indexOffset + indices * 4
        poseOffset = colorOffset + vertices * 4
        poseStride = vertices * 8
        require(data.remaining() == poseOffset + frames * poseStride)
        val topology = reader.asIntBuffer()
        for (i in 0 until indices) require(topology[i] in 0 until vertices)
    }

    // MSA stores the outward motion once. Smoothly traverse the very same path on return.
    fun keyAt(fraction: Float): Float =
        ((frames - 1) * (0.5 - 0.5 * cos(2.0 * PI * fraction))).toFloat()
}

/** Relative to the clip's authored starting view. Shifts are measured in viewport widths. */
internal data class MotionCamera(
    val yaw: Float = 0f,
    val tilt: Float = 0f,
    val zoom: Float = 1f,
    val shiftX: Float = 0f,
    val shiftY: Float = 0f,
) : Serializable {
    fun orbit(dx: Float, dy: Float, homeElevation: Float) = copy(
        yaw = (yaw - dx * 255f) % 360f,
        tilt = (homeElevation + tilt + dy * 160f).coerceIn(-80f, 80f) - homeElevation,
    )

    // Preserve the 3D point under the pinch centroid while allowing two-finger inspection.
    fun pinch(scale: Float, x: Float = 0f, y: Float = 0f, dx: Float = 0f, dy: Float = 0f): MotionCamera {
        val nextZoom = (zoom * scale).coerceIn(1f, 3.5f)
        val ratio = nextZoom / zoom
        val limit = (nextZoom - 1f) * 0.5f
        return copy(
            zoom = nextZoom,
            shiftX = (x + dx + (shiftX - x) * ratio).coerceIn(-limit, limit),
            shiftY = (y + dy + (shiftY - y) * ratio).coerceIn(-limit, limit),
        )
    }
}
