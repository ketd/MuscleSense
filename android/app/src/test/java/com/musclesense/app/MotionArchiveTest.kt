package com.musclesense.app

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.Deflater
import org.junit.Assert.*
import org.junit.Test

class MotionArchiveTest {
    // Three indices and four vertices leave the first pose offset at 76 bytes.
    private fun scene(frames: Int): ByteArray {
        val data = ByteBuffer.allocate(76 + 32 * frames).order(ByteOrder.LITTLE_ENDIAN)
        data.put("MSA1".toByteArray()).putInt(4).putInt(3).putInt(frames)
        listOf(4f, 2f, 30f, 15f, -1f, .2f, .1f, .5f).forEach { data.putFloat(it) }
        data.putInt(0).putInt(1).putInt(3)
        while (data.hasRemaining()) data.put((data.position() * 87 + 5).toByte())
        return data.array()
    }

    private fun packed(raw: ByteArray): ByteArray {
        val delta = raw.copyOf()
        for (i in 108 until delta.size) delta[i] = (raw[i].toInt() xor raw[i - 32].toInt()).toByte()
        val deflater = Deflater(6, true)
        return try {
            deflater.setInput(delta)
            deflater.finish()
            val bytes = ByteArray(raw.size + 128)
            val count = deflater.deflate(bytes, 8, bytes.size - 8)
            check(deflater.finished())
            ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).put("MSZ1".toByteArray()).putInt(raw.size)
            bytes.copyOf(8 + count)
        } finally {
            deflater.end()
        }
    }

    @Test
    fun restoresAllFramesIncludingUnalignedPositionsAndNormals() {
        for (frames in listOf(1, 2, 13)) {
            val original = scene(frames)
            val archive = packed(original)
            for (bytes in listOf(original, archive)) {
                val mapped = ByteBuffer.allocateDirect(bytes.size).apply { put(bytes); rewind() }.asReadOnlyBuffer()
                val (clip, data) = decodeMotion(mapped)
                assertEquals(0, mapped.position())
                assertEquals(76, clip.poseOffset)
                assertEquals(frames, clip.frames)
                assertEquals(ByteBuffer.wrap(original), data)
            }
        }
    }

    @Test
    fun rejectsOversizeTruncatedAndCorruptPayloads() {
        val good = packed(scene(4))
        for (invalid in listOf(
            good.copyOf(7), good.copyOf(good.size - 1), good.copyOf(good.size + 1),
            good.copyOf().apply { fill(0, 8) },
            packed(scene(4).apply { this[48] = 99 }),
            packed(scene(4).apply { this[12] = 32 }),
        )) assertThrows(IllegalArgumentException::class.java) { decodeMotion(ByteBuffer.wrap(invalid)) }
        for (length in listOf(-1, 0, 47, 200, 300, 80 * 1024 * 1024 + 1, Int.MAX_VALUE)) {
            val invalid = ByteBuffer.wrap(good.copyOf()).order(ByteOrder.LITTLE_ENDIAN).putInt(4, length)
            assertThrows(IllegalArgumentException::class.java) { decodeMotion(invalid) }
        }
    }
}
