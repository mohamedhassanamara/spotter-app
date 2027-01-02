package com.hassan.spotter.wear.core

/** What the media page can do. [word] is what travels to the phone. */
enum class MediaKey(val word: String) { PlayPause("toggle"), Next("next"), Previous("previous"), Louder("louder"), Quieter("quieter") }

/** Where the music plays. The buttons go there. */
enum class Player { Phone, Watch }

/**
 * Which player the buttons are for. Nobody has to choose: it is the phone until sound comes out of the watch, and then the watch, also after a
 * pause (its play button must not start the phone). What the person picks by hand counts until the other one is heard starting.
 */
data class MediaTarget(val player: Player = Player.Phone, private val heard: Boolean = false) {
    /** [onWatch]: sound is coming out of the watch now. */
    fun heard(onWatch: Boolean): MediaTarget = if (onWatch && !heard) MediaTarget(Player.Watch, true) else copy(heard = onWatch)

    fun other(): MediaTarget = copy(player = if (player == Player.Phone) Player.Watch else Player.Phone)
}
