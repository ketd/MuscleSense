package com.musclesense.app

import java.io.Serializable

/** Intent is independent of lifecycle suspension, switching models and scrubbing. */
internal data class Playback(
    val paused: Boolean = false,
    val slow: Boolean = false,
) : Serializable {
    val speed: Float get() = if (slow) 0.5f else 1f
    fun canPlay(foreground: Boolean, seeking: Boolean) = foreground && !paused && !seeking

    fun advance(position: Float, deltaNanos: Long, durationSec: Float): Float =
        ((position + deltaNanos * 1e-9 * speed / durationSec) % 1.0).toFloat()
}
