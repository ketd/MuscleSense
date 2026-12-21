package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test

class PlaybackTest {
    @Test
    fun advancingUsesTheSelectedSpeedAndWrapsAtTheEnd() {
        val player = Playback()
        assertEquals(.25f, player.advance(0f, 1_000_000_000, 4f), 1e-6f)
        assertEquals(.125f, player.copy(slow = true).advance(0f, 1_000_000_000, 4f), 1e-6f)
        assertEquals(.125f, player.advance(.875f, 1_000_000_000, 4f), 1e-6f)
        assertEquals(0f, player.advance(1f, 0, 4f), 0f)
    }

    @Test
    fun backgroundScrubbingAndExplicitPauseSuspendTheClock() {
        val playing = Playback()
        assertTrue(playing.canPlay(foreground = true, seeking = false))
        assertFalse(playing.canPlay(foreground = true, seeking = true))
        assertFalse(playing.canPlay(foreground = false, seeking = false))
        assertFalse(playing.copy(paused = true).canPlay(foreground = true, seeking = false))
    }
}
