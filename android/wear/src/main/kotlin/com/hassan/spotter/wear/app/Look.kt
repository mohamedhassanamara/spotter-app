package com.hassan.spotter.wear.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.wear.compose.material3.TimeText
import androidx.wear.compose.foundation.CurvedScope
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTag
import androidx.compose.ui.semantics.testTagsAsResourceId
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material3.ColorScheme
import androidx.wear.compose.material3.Icon
import androidx.wear.compose.material3.Text
import com.hassan.spotter.wear.core.ThemeColors
import kotlin.math.max
import kotlin.math.min

/** The phone's theme on a black screen. */
@Immutable
data class Look(val accent: Color, val onAccent: Color, val warm: Color, val streak: Color) {
    val danger = Color(0xFFFF5C5C)
    val panel = Color(0xFF24272C)
    val quiet = Color(0xFFA9AFB8)

    fun zone(z: Int?) = when (z) {
        1 -> Color(0xFF9AA0A6)
        2 -> accent
        3 -> warm
        4 -> streak
        5 -> danger
        else -> Color.White
    }

    val scheme get() = ColorScheme(
        primary = accent, onPrimary = onAccent, primaryDim = accent, primaryContainer = accent.copy(alpha = 0.22f), onPrimaryContainer = Color.White,
        surfaceContainer = panel, surfaceContainerLow = panel, surfaceContainerHigh = Color(0xFF30343A), onSurface = Color.White, onSurfaceVariant = quiet,
    )

    companion object {
        fun of(c: ThemeColors): Look {
            // A light theme's colors are dark enough for paper; here they have to shine.
            fun lit(v: Long): Color {
                val k = Color(v)
                if (c.dark) return k
                val up = max(1f, 0.92f / max(0.01f, max(k.red, max(k.green, k.blue))))
                fun part(x: Float) = min(1f, x * up * 0.8f + 0.2f)
                return Color(part(k.red), part(k.green), part(k.blue))
            }
            return Look(lit(c.accent), if (c.dark) Color(c.onAccent) else Color.Black, lit(c.warm), lit(c.streak))
        }
    }
}

val LocalLook = staticCompositionLocalOf { Look.of(ThemeColors()) }

/** A press area that fills what it is given. */
@Composable
fun Pad(
    onClick: () -> Unit,
    fill: Color,
    modifier: Modifier = Modifier,
    radius: Dp = 16.dp,
    enabled: Boolean = true,
    outline: Color? = null,
    name: String? = null,
    tag: String? = null,
    chosen: Boolean? = null,
    content: @Composable BoxScope.() -> Unit,
) {
    val touch = remember { MutableInteractionSource() }
    val pressed by touch.collectIsPressedAsState()
    val shape = RoundedCornerShape(radius)
    Box(
        modifier
            .scale(if (pressed) 0.95f else 1f)
            .alpha(if (!enabled) 0.4f else if (pressed) 0.7f else 1f)
            .clip(shape)
            .background(fill)
            .then(if (outline != null) Modifier.border(1.5.dp, outline, shape) else Modifier)
            .clickable(touch, null, enabled, role = Role.Button, onClick = onClick)
            .semantics(mergeDescendants = true) {
                testTagsAsResourceId = true
                if (name != null) contentDescription = name
                if (tag != null) testTag = tag
                if (chosen != null) selected = chosen
            },
        contentAlignment = Alignment.Center,
        content = content,
    )
}

/** One line in the app's voice: shortened rather than wrapped. */
@Composable
fun Line(text: String, size: TextUnit, modifier: Modifier = Modifier, color: Color = Color.White, weight: FontWeight = FontWeight.SemiBold, lines: Int = 1, align: TextAlign = TextAlign.Center) =
    Text(
        text, modifier, color = color, maxLines = lines, overflow = TextOverflow.Ellipsis, textAlign = align,
        style = TextStyle(fontSize = size, fontWeight = weight, lineHeight = size * 1.15f, fontFeatureSettings = "tnum"),
    )

@Composable
fun Glyph(icon: ImageVector, size: Dp, color: Color = Color.White) = Icon(icon, null, Modifier.size(size), tint = color)

/** The few icons the app needs (Material Icons, Apache 2.0), without the library of thousands. */
object Icons {
    private fun icon(name: String, vararg paths: String) = ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f).apply { paths.forEach { addPath(addPathNodes(it), fill = SolidColor(Color.White)) } }.build()

    val check = icon("check", "M9,16.17L4.83,12l-1.42,1.41L9,19 21,7l-1.41,-1.41z")
    val plus = icon("plus", "M19,13h-6v6h-2v-6H5v-2h6V5h2v6h6v2z")
    val minus = icon("minus", "M19,13H5v-2h14v2z")
    val close = icon("close", "M19,6.41L17.59,5 12,10.59 6.41,5 5,6.41 10.59,12 5,17.59 6.41,19 12,13.41 17.59,19 19,17.59 13.41,12z")
    val play = icon("play", "M8,5v14l11,-7z")
    val pause = icon("pause", "M6,19h4V5H6v14zM14,5v14h4V5h-4z")
    val skip = icon("skip", "M6,18l8.5,-6L6,6v12zM16,6v12h2V6h-2z")
    val previous = icon("previous", "M6,6h2v12H6zM9.5,12l8.5,6V6z")
    val playPause = icon("playPause", "M2,6v12l9,-6zM13,6h3v12h-3zM18,6h3v12h-3z")
    val louder = icon("louder", "M3,9v6h4l5,5V4L7,9H3zM16.5,12c0,-1.77 -1.02,-3.29 -2.5,-4.03v8.05c1.48,-0.73 2.5,-2.25 2.5,-4.02zM14,3.23v2.06c2.89,0.86 5,3.54 5,6.71s-2.11,5.85 -5,6.71v2.06c4.01,-0.91 7,-4.49 7,-8.77s-2.99,-7.86 -7,-8.77z")
    val quieter = icon("quieter", "M18.5,12c0,-1.77 -1.02,-3.29 -2.5,-4.03v8.05c1.48,-0.73 2.5,-2.25 2.5,-4.02zM5,9v6h4l5,5V4L9,9H5z")
    val undo = icon("undo", "M12.5,8c-2.65,0 -5.05,0.99 -6.9,2.6L2,7v9h9l-3.62,-3.62c1.39,-1.16 3.16,-1.88 5.12,-1.88 3.54,0 6.55,2.31 7.6,5.5l2.37,-0.78C21.08,11.03 17.15,8 12.5,8z")
    val edit = icon("edit", "M3,17.25V21h3.75L17.81,9.94l-3.75,-3.75L3,17.25zM20.71,7.04c0.39,-0.39 0.39,-1.02 0,-1.41l-2.34,-2.34c-0.39,-0.39 -1.02,-0.39 -1.41,0l-1.83,1.83 3.75,3.75 1.83,-1.83z")
    val down = icon("down", "M7.41,8.59L12,13.17l4.59,-4.58L18,10l-6,6 -6,-6 1.41,-1.41z")
    val heart = icon("heart", "M12,21.35l-1.45,-1.32C5.4,15.36 2,12.28 2,8.5 2,5.42 4.42,3 7.5,3c1.74,0 3.41,0.81 4.5,2.09C13.09,3.81 14.76,3 16.5,3 19.58,3 22,5.42 22,8.5c0,3.78 -3.4,6.86 -8.55,11.54L12,21.35z")
    val phone = icon("phone", "M17,1.01L7,1c-1.1,0 -2,0.9 -2,2v18c0,1.1 0.9,2 2,2h10c1.1,0 2,-0.9 2,-2V3c0,-1.1 -0.9,-1.99 -2,-1.99zM17,19H7V5h10v14z")
    val battery = icon("battery", "M15.67,4H14V2h-4v2H8.33C7.6,4 7,4.6 7,5.33v15.33C7,21.4 7.6,22 8.33,22h7.33c0.74,0 1.34,-0.6 1.34,-1.33V5.33C17,4.6 16.4,4 15.67,4zM11,20v-5.5H9L13,7v5.5h2L11,20z")
    val bolt = icon("bolt", "M11,21h-1l1,-7H7.5c-0.58,0 -0.57,-0.32 -0.38,-0.66 0.19,-0.34 0.05,-0.08 0.07,-0.12C8.48,10.94 10.42,7.54 13,3h1l-1,7h3.5c0.49,0 0.56,0.33 0.47,0.51l-0.07,0.15C12.96,17.55 11,21 11,21z")
    val trophy = icon("trophy", "M19,5h-2V3H7v2H5C3.9,5 3,5.9 3,7v1c0,2.55 1.92,4.63 4.39,4.94 0.63,1.5 1.98,2.63 3.61,2.96V19H7v2h10v-2h-4v-3.1c1.63,-0.33 2.98,-1.46 3.61,-2.96C19.08,12.63 21,10.55 21,8V7c0,-1.1 -0.9,-2 -2,-2zM5,8V7h2v3.82C5.84,10.4 5,9.3 5,8zM19,8c0,1.3 -0.84,2.4 -2,2.82V7h2v1z")
    val shield = icon("shield", "M12,1L3,5v6c0,5.55 3.84,10.74 9,12 5.16,-1.26 9,-6.45 9,-12V5l-9,-4z")
    val up = icon("up", "M12,2C6.48,2 2,6.48 2,12s4.48,10 10,10 10,-4.48 10,-10S17.52,2 12,2zM13,12v4h-2v-4H8l4,-4 4,4h-3z")
    val run = icon("run", "M13.49,5.48c1.1,0 2,-0.9 2,-2s-0.9,-2 -2,-2 -2,0.9 -2,2 0.9,2 2,2zM9.89,19.38l1,-4.4 2.1,2v6h2v-7.5l-2.1,-2 0.6,-3c1.3,1.5 3.3,2.5 5.5,2.5v-2c-1.9,0 -3.5,-1 -4.3,-2.4l-1,-1.6c-0.4,-0.6 -1,-1 -1.7,-1 -0.3,0 -0.5,0.1 -0.8,0.1l-5.2,2.2v4.7h2v-3.4l1.8,-0.7 -1.6,8.1 -4.9,-1 -0.4,2 7,1.4z")
    val flame = icon("flame", "M13.5,0.67s0.74,2.65 0.74,4.8c0,2.06 -1.35,3.73 -3.41,3.73 -2.07,0 -3.63,-1.67 -3.63,-3.73l0.03,-0.36C5.21,7.51 4,10.62 4,14c0,4.42 3.58,8 8,8s8,-3.58 8,-8C20,8.61 17.41,3.8 13.5,0.67zM11.71,19c-1.78,0 -3.22,-1.4 -3.22,-3.14 0,-1.62 1.05,-2.76 2.81,-3.12 1.77,-0.36 3.6,-1.21 4.62,-2.58 0.39,1.29 0.59,2.65 0.59,4.04 0,2.65 -2.15,4.8 -4.8,4.8z")
}

/** The line along the top edge. It has room for one size only: larger text there would run into the title below. */
@Composable
fun Clock(content: CurvedScope.(String) -> Unit) = CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, (LocalConfiguration.current.screenHeightDp / 225f).coerceIn(0.8f, 1f))) { TimeText(content = content) }
