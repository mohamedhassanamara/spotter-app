package com.hassan.spotter.wear.app

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material3.AlertDialog
import com.hassan.spotter.wear.core.CardioRun
import com.hassan.spotter.wear.core.RunPace
import com.hassan.spotter.wear.core.RunPosition
import com.hassan.spotter.wear.core.RunStep
import com.hassan.spotter.wear.core.Show
import kotlinx.coroutines.delay
import kotlin.math.max
import kotlin.math.min

/** A cardio session: controls on the left, what to do now in the middle, the heart on the right. The same places as in a workout. */
@Composable
fun RunScreen() = Paged({ back -> RunControls(back) }) { NowPage() }

/** The time now, on the second of the session, so the phone and the watch turn over together. */
@Composable
private fun second(run: CardioRun): Long {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    val from = run.startedAt + run.pausedMs
    LaunchedEffect(from) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1010 - Math.floorMod(now - from, 1000L))
        }
    }
    return now
}

@Composable
private fun NowPage() {
    val model = LocalModel.current
    val look = LocalLook.current
    val run = model.session?.run ?: return
    val p = run.at(second(run))
    if (p.isOver) return Over(run, p)
    val tint = look.zone(p.step.z)
    val bpm = model.tracked?.heart?.latest
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 31), horizontalAlignment = Alignment.CenterHorizontally) {
            Row(Modifier.width(u * 150), Arrangement.Center, Alignment.CenterVertically) {
                Line(p.step.n, text(u, 16), Modifier.weight(1f, fill = false), color = tint, weight = FontWeight.Bold)
                Line(run.round(p.index)?.let { (n, of) -> "  Round $n/$of" } ?: "  ${p.index + 1}/${run.steps.size}", text(u, 12), color = look.quiet)
            }
            Line(
                if (run.isPaused) "Paused" else Show.clock(p.secondsLeft.toLong()), text(u, 44),
                Modifier.semantics { contentDescription = if (run.isPaused) "Paused" else "${p.secondsLeft} seconds left" }, color = if (run.isPaused) look.warm else Color.White, weight = FontWeight.Bold,
            )
            val lo = p.step.lo
            val hi = p.step.hi
            if (lo != null && hi != null) RangeBar(u, bpm, lo, hi, p.step.pace(bpm), tint)
            else Row(Modifier.width(u * 176), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                Beats(u, Show.bpm(bpm), look.zone(model.zone))
                Line("Go by effort", text(u, 12), color = look.quiet)
            }
            Spacer(Modifier.height(u * 4))
            Line(model.said ?: p.next?.let { "Next: ${it.n} ${Show.clock(it.s.toLong())}" } ?: "Last part", text(u, 12), Modifier.width(u * 168), color = if (model.said == null) look.quiet else Color.White)
            Spacer(Modifier.height(u * 3))
            Profile(run.steps, p, Modifier.width(u * 152).height(u * 26))
        }
    }
}

@Composable
private fun Beats(u: Dp, bpm: String, color: Color) = Row(verticalAlignment = Alignment.CenterVertically) {
    Glyph(Icons.heart, u * 15, color)
    Line(" $bpm", text(u, 21), weight = FontWeight.Bold)
}

/** Where the heart rate should be and where it is. The range is the middle half, so "a little over" looks like it. */
@Composable
private fun RangeBar(u: Dp, bpm: Double?, lo: Int, hi: Int, pace: RunPace, tint: Color) {
    val look = LocalLook.current
    Column(Modifier.width(u * 184), horizontalAlignment = Alignment.CenterHorizontally) {
        Row(Modifier.width(u * 176), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Beats(u, Show.bpm(bpm), when (pace) { RunPace.Right -> look.accent; RunPace.None -> look.quiet; else -> look.warm })
            Line("$lo–$hi", text(u, 15), Modifier.semantics { contentDescription = "Range $lo to $hi" }, color = tint)
        }
        Canvas(Modifier.width(u * 184).height(u * 13)) {
            val h = size.height * 0.6f
            val top = (size.height - h) / 2
            val round = CornerRadius(h / 2)
            drawRoundRect(look.panel, Offset(0f, top), Size(size.width, h), round)
            drawRoundRect(tint.copy(alpha = 0.75f), Offset(size.width * 0.25f, top), Size(size.width * 0.5f, h), round)
            if (bpm != null) {
                val w = 4.dp.toPx()
                val at = (0.25f + ((bpm - lo) / max(1, hi - lo) * 0.5).toFloat()).coerceIn(0f, 1f)
                drawRoundRect(Color.White, Offset((size.width - w) * at, 0f), Size(w, size.height), CornerRadius(w / 2))
            }
        }
    }
}

/** The session as the profile of a course, the same picture as on the phone: up where it gets harder, lit up to where you are. */
@Composable
private fun Profile(steps: List<RunStep>, p: RunPosition, modifier: Modifier) {
    val look = LocalLook.current
    Canvas(modifier) {
        fun rise(s: RunStep) = floatArrayOf(0.24f, 0.52f, 0.68f, 0.84f, 1f)[(s.z - 1).coerceIn(0, 4)]
        val lift = max(1f, 0.74f / steps.maxOf(::rise))
        val top = 5.dp.toPx()
        fun y(s: RunStep) = top + (size.height - top) * (1 - rise(s) * if (s.z == 1) 1f else lift)
        val all = max(1, steps.sumOf { it.s }).toFloat()
        val edges = steps.runningFold(0f) { x, s -> x + s.s / all * size.width }
        val stops = mutableListOf(0f to look.zone(steps[0].z))
        val line = Path().apply {
            moveTo(0f, y(steps[0]))
            for (i in 0 until steps.lastIndex) {
                val x = edges[i + 1]
                val d = min(1.8.dp.toPx(), min(edges[i + 1] - edges[i], edges[i + 2] - edges[i + 1]) * 0.16f)
                val a = y(steps[i])
                val b = y(steps[i + 1])
                lineTo(x - d, a)
                cubicTo(x, a, x, b, x + d, b)
                stops += (x - d) / size.width to look.zone(steps[i].z)
                stops += (x + d) / size.width to look.zone(steps[i + 1].z)
            }
            lineTo(size.width, y(steps.last()))
        }
        stops += 1f to look.zone(steps.last().z)
        val area = Path().apply {
            addPath(line)
            lineTo(size.width, size.height)
            lineTo(0f, size.height)
            close()
        }
        val across = Brush.horizontalGradient(*stops.toTypedArray())
        val head = edges[p.index] + (edges[p.index + 1] - edges[p.index]) * (p.secondsIn.toFloat() / max(1, p.step.s)).coerceIn(0f, 1f)
        fun part(from: Float, to: Float, strength: Float) {
            if (to > from) clipRect(left = from, right = to) {
                drawPath(area, across, alpha = 0.35f * strength)
                drawPath(line, across, alpha = strength, style = Stroke(2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
        }
        // The part under way stands out from the ones around it.
        val from = Offset(edges[p.index], y(steps[p.index]))
        drawRoundRect(look.zone(steps[p.index].z).copy(alpha = 0.35f), from, Size(edges[p.index + 1] - from.x, size.height - from.y), CornerRadius(1.5.dp.toPx()))
        part(head, size.width, 0.4f)
        part(0f, head, 1f)
        val r = 4.dp.toPx()
        val at = Offset(head.coerceIn(r, size.width - r), y(steps[p.index]))
        drawCircle(Color.Black, r * 1.35f, at)
        drawCircle(Color.White, r * 0.95f, at)
    }
}

@Composable
private fun Over(run: CardioRun, p: RunPosition) {
    val model = LocalModel.current
    val look = LocalLook.current
    val over = p.over ?: 0
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 38), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(Modifier.size(u * 40).clip(CircleShape).background(look.accent), Alignment.Center) { Glyph(Icons.check, u * 27, look.onAccent) }
            Line("All done", text(u, 17), Modifier.padding(top = u * 6), weight = FontWeight.Bold)
            Line(if (over < 60) "${run.total / 60} min as planned" else "+${Show.clock(over.toLong())} on top", text(u, 12), Modifier.padding(bottom = u * 8), color = look.quiet)
            Pad(model::finish, look.accent, Modifier.width(u * 176).height(u * 48), radius = u * 24, tag = "finish") { Line("Finish", text(u, 16), color = look.onAccent, weight = FontWeight.Bold) }
        }
    }
}

@Composable
private fun RunControls(back: () -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    var ending by remember { mutableStateOf(false) }
    val run = model.session?.run ?: return
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 36), Arrangement.spacedBy(u * 5), Alignment.CenterHorizontally) {
            Row(horizontalArrangement = Arrangement.spacedBy(u * 5)) {
                Control(u, "End", Icons.close, look.danger, 76, tag = "end") { ending = true }
                Control(u, if (run.isPaused) "Resume" else "Pause", if (run.isPaused) Icons.play else Icons.pause, look.warm, 76, tag = "pause") {
                    val resumed = run.isPaused
                    model.togglePause()
                    if (resumed) back()
                }
            }
            Control(u, "Skip part", Icons.skip, look.accent, 157, !run.at(System.currentTimeMillis()).isOver, "skip") { model.skipStep(); back() }
            val on = model.deck.saver
            Control(u, if (on) "Saver on" else "Saver", Icons.battery, if (on) look.warm else Color.White, 104, tag = "saver") { model.setSaver(!on) }
        }
    }
    val now = System.currentTimeMillis()
    val left = run.total - run.active(now) - run.skipped
    AlertDialog(
        visible = ending, onDismissRequest = { ending = false },
        title = {
            Line(
                when {
                    run.active(now) < CardioRun.LEAST -> "Under a minute is not kept"
                    run.at(now).isOver -> "All done"
                    left < 60 -> "Almost done"
                    else -> "${left / 60} min left"
                },
                16.sp, lines = 2,
            )
        },
    ) {
        if (run.active(now) >= CardioRun.LEAST) item { Choice("Finish and save", look.accent, look.onAccent, "finish") { ending = false; model.finish() } }
        item { Choice("Keep going", look.panel, Color.White, "keep") { ending = false; back() } }
        item { Choice("Discard session", look.danger.copy(alpha = 0.22f), look.danger, "discard") { ending = false; model.discard() } }
    }
}
