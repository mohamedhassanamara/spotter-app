package com.hassan.spotter.wear

import com.hassan.spotter.wear.core.MediaTarget
import com.hassan.spotter.wear.core.Player
import org.junit.Assert.assertEquals
import org.junit.Test

class MediaTest {
    @Test
    fun `the phone until the watch plays, then the watch, also while it is paused`() {
        val start = MediaTarget()
        assertEquals(Player.Phone, start.player)
        assertEquals(Player.Phone, start.heard(false).player)
        val playing = start.heard(true)
        assertEquals(Player.Watch, playing.player)
        assertEquals(Player.Watch, playing.heard(false).player)
    }

    @Test
    fun `a choice by hand stays until the watch starts to play`() {
        val phone = MediaTarget().heard(true).other()
        assertEquals(Player.Phone, phone.player)
        assertEquals("still the same sound", Player.Phone, phone.heard(true).player)
        assertEquals("it started again", Player.Watch, phone.heard(false).heard(true).player)
    }
}
