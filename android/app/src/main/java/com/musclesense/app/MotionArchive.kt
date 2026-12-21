package com.musclesense.app

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.DataFormatException
import java.util.zip.Inflater

private const val MSZ1 = 0x315A534D
private const val MAX_SCENE_BYTES = 80 * 1024 * 1024

/** Called on the EGL worker. Plain MSA1 stays memory mapped, MSZ1 is expanded once per load. */
internal fun decodeMotion(source: ByteBuffer): Pair<MotionClip, ByteBuffer> {
    val input = source.slice().order(ByteOrder.LITTLE_ENDIAN)
    require(input.remaining() >= 8)
    if (input.getInt(0) != MSZ1) return MotionClip(input) to input
    val size = input.getInt(4)
    require(size in 48..MAX_SCENE_BYTES)
    input.position(8)
    val payload = input.remaining()
    require(payload in 1..MAX_SCENE_BYTES)
    // Inflater in raw mode may look one byte beyond the DEFLATE stream.
    val packed = ByteArray(payload + 1)
    input.get(packed, 0, payload)
    val raw = ByteArray(size)
    val inflater = Inflater(true)
    try {
        inflater.setInput(packed)
        var offset = 0
        while (offset < size) {
            val count = inflater.inflate(raw, offset, size - offset)
            require(count > 0)
            offset += count
        }
        // A final empty block may follow the last output byte.
        if (!inflater.finished()) require(inflater.inflate(ByteArray(1)) == 0)
        require(inflater.finished() && inflater.bytesRead == payload.toLong())
    } catch (e: DataFormatException) {
        throw IllegalArgumentException("Invalid MSZ1 payload", e)
    } finally {
        inflater.end()
    }

    val data = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN)
    // Validate the expanded header, bounds and topology before using any offsets.
    val clip = MotionClip(data)
    if (clip.frames > 1) {
        // The index stream can leave poseOffset on a 4-byte boundary. Use a byte
        // buffer view at that exact offset, with a pair of reusable frame arrays.
        val words = data.duplicate().order(ByteOrder.nativeOrder()).apply {
            position(clip.poseOffset)
        }.asLongBuffer()
        var previous = LongArray(clip.vertices)
        var current = LongArray(clip.vertices)
        words.get(previous)
        for (frame in 1 until clip.frames) {
            val at = words.position()
            words.get(current)
            for (i in current.indices) current[i] = current[i] xor previous[i]
            words.position(at)
            words.put(current)
            val swap = previous
            previous = current
            current = swap
        }
    }
    return clip to data
}
