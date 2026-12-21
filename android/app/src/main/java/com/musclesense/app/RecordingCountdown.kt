package com.musclesense.app

/** Exists only while the user has armed the camera. A timer can clear a
 * stalled preview, but only a fresh, well-framed sample can start recording. */
internal data class RecordingCountdown(
    private val steadySince: Long? = null,
    private val lastFrame: Long? = null,
    private val countingSince: Long? = null,
) {
    val digit: Int?
        get() = if (countingSince == null || lastFrame == null) null
            else (3 - (lastFrame - countingSince) / 1000L).coerceAtLeast(0L).toInt()

    fun stale(now: Long): Boolean = lastFrame != null && now - lastFrame !in 0L..500L

    fun observe(now: Long, ready: Boolean): RecordingCountdown {
        if (!ready) return RecordingCountdown()
        if (steadySince == null || stale(now)) return RecordingCountdown(now, now)
        val start = countingSince ?: now.takeIf { it - steadySince >= 600L }
        return RecordingCountdown(steadySince, now, start)
    }
}
