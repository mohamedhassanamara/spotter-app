package com.hassan.spotter.wear.app

import android.content.Context
import android.media.AudioManager
import android.view.KeyEvent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import com.hassan.spotter.wear.core.MediaKey
import com.hassan.spotter.wear.core.Player
import kotlinx.coroutines.delay

/** Sound on this watch, the way a headset's buttons work: no permission, and any player answers. */
class WatchMedia(context: Context) {
    private val audio = context.getSystemService(AudioManager::class.java)

    val isPlaying get() = audio.isMusicActive

    fun press(key: MediaKey) {
        when (key) {
            MediaKey.PlayPause -> send(KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE)
            MediaKey.Next -> send(KeyEvent.KEYCODE_MEDIA_NEXT)
            MediaKey.Previous -> send(KeyEvent.KEYCODE_MEDIA_PREVIOUS)
            MediaKey.Louder -> audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_RAISE, 0)
            MediaKey.Quieter -> audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_LOWER, 0)
        }
    }

    private fun send(code: Int) {
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, code))
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, code))
    }
}

/** Music during a workout: the last page, the same in lifting and cardio. What plays is not named: reading it would need access to all notifications. */
@Composable
fun MediaPage(active: Boolean) {
    val model = LocalModel.current
    val look = LocalLook.current
    LaunchedEffect(active) {
        while (active) {
            model.listen()
            delay(1000)
        }
    }
    val phone = model.media.player == Player.Phone
    val there = !phone || model.reachable
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 38), horizontalAlignment = Alignment.CenterHorizontally) {
            Line("Music", text(u, 16), weight = FontWeight.Bold)
            Row(Modifier.padding(top = u * 8), Arrangement.spacedBy(u * 7), Alignment.CenterVertically) {
                Key(u, MediaKey.Previous, Icons.previous, "Previous", 48, look.panel, Color.White, there)
                Key(u, MediaKey.PlayPause, Icons.playPause, "Play or pause", 64, look.accent, look.onAccent, there)
                Key(u, MediaKey.Next, Icons.skip, "Next", 48, look.panel, Color.White, there)
            }
            Row(Modifier.padding(top = u * 8), Arrangement.spacedBy(u * 7), Alignment.CenterVertically) {
                Key(u, MediaKey.Quieter, Icons.quieter, "Quieter", 48, look.panel, Color.White, there, 62)
                Key(u, MediaKey.Louder, Icons.louder, "Louder", 48, look.panel, Color.White, there, 62)
            }
            Pad(model::switchPlayer, Color.Transparent, Modifier.width(u * 130).height(u * 32), radius = u * 16, name = "Plays on the ${if (phone) "phone" else "watch"}. Switch", tag = "player") {
                Line(if (!there) "Phone not connected" else if (phone) "On your phone" else "On this watch", text(u, 12), color = if (there) look.quiet else look.warm)
            }
        }
    }
}

@Composable
private fun Key(u: androidx.compose.ui.unit.Dp, key: MediaKey, icon: androidx.compose.ui.graphics.vector.ImageVector, name: String, size: Int, fill: Color, ink: Color, enabled: Boolean, width: Int = size) {
    val model = LocalModel.current
    Pad({ model.press(key) }, fill, Modifier.size(u * width, u * size), radius = u * size / 2, enabled = enabled, name = name, tag = "media-${key.word}") { Glyph(icon, u * size * 0.52f, ink) }
}
