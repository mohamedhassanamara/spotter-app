package com.hassan.spotter.wear.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hassan.spotter.wear.core.Ending
import com.hassan.spotter.wear.core.Show
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Heart rate over the workout. Moments without a reading are gaps. */
@Composable
fun HeartChart(points: List<Int>, color: Color, modifier: Modifier) {
    val real = points.filter { it > 0 }
    if (real.size < 2) return Box(modifier, Alignment.Center) { Line("The graph starts in a moment", 11.sp, color = LocalLook.current.quiet, weight = FontWeight.Medium) }
    val low = real.min() - 5f
    val high = max(real.max() + 5f, low + 20)
    Canvas(modifier.semantics { contentDescription = "Heart rate graph, ${real.min()} to ${real.max()} beats per minute" }) {
        fun at(i: Int) = Offset(size.width * i / (points.size - 1), size.height * (1 - (points[i] - low) / (high - low)))
        var i = 0
        while (i < points.size) {
            if (points[i] == 0) {
                i++
                continue
            }
            var j = i
            while (j + 1 < points.size && points[j + 1] > 0) j++
            val line = Path().apply {
                moveTo(at(i).x, at(i).y)
                for (k in i + 1..j) lineTo(at(k).x, at(k).y)
            }
            if (i == j) drawCircle(color, 1.5.dp.toPx(), at(i))
            else {
                val under = Path().apply {
                    addPath(line)
                    lineTo(at(j).x, size.height)
                    lineTo(at(i).x, size.height)
                    close()
                }
                drawPath(under, Brush.verticalGradient(listOf(color.copy(alpha = 0.45f), Color.Transparent)))
                drawPath(line, color, style = Stroke(2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
            i = j + 1
        }
    }
}

@Composable
fun SummaryScreen(done: Finished) {
    val model = LocalModel.current
    val look = LocalLook.current
    val s = done.session
    val end = model.deck.ending(s.sid ?: s.id) ?: model.deck.ending(s.id)
    BackHandler(onBack = model::closeSummary)
    Scroll(top = end) { _ ->
        item {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Line(s.run?.let { if (it.active(done.end) * 2 < it.total) "Cardio saved" else "Cardio done" } ?: "Workout done", 17.sp, weight = FontWeight.Bold)
                Line(s.name, 13.sp, Modifier.padding(horizontal = 20.dp), color = look.accent)
            }
        }
        item {
            Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp)) {
                val run = s.run
                if (run != null) {
                    Fact(Show.clock(run.active(done.end).toLong()), "TIME")
                    Fact("${min(100, run.active(done.end) * 100 / max(1, run.total))}%", "OF PLAN")
                    done.metres?.takeIf { it >= 10 }?.let { Fact(Show.km(it), "KM") }
                } else {
                    Fact(Show.clock((done.end - s.start) / 1000), "TIME")
                    Fact("${s.doneCount}", "SETS")
                    Fact("${s.volume.roundToInt()}", "KG")
                }
            }
        }
        if (end?.finished == true) item { Earned(end) }
        if (done.recorded) {
            item { HeartChart(done.heart.steps(done.heart.first ?: s.start, done.end, 50), look.danger, Modifier.fillMaxWidth().padding(horizontal = 10.dp).height(56.dp)) }
            item {
                Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp)) {
                    Fact(Show.bpm(done.heart.average), "AVG BPM")
                    Fact(Show.bpm(done.heart.highest), "MAX")
                    Fact("${done.kcal.roundToInt()}", "KCAL")
                }
            }
            if (done.heart.zoneSeconds.sum() > 0) item { Zones(done.heart.zoneSeconds) }
        }
        item {
            val waiting = done.record != null && model.deck.outbox.any { it.id == done.record }
            Line(
                when {
                    waiting -> "Goes to your phone when it is near"
                    done.record != null -> "Your phone has it, heart rate included"
                    end != null -> "Your phone has it"
                    else -> "Goes to your phone when it is near"
                },
                12.sp, Modifier.padding(horizontal = 12.dp), color = look.quiet, weight = FontWeight.Medium, lines = 2,
            )
        }
        item { Choice("Done", look.accent, look.onAccent, "done", model::closeSummary) }
    }
}

@Composable
private fun Earned(e: Ending) {
    val look = LocalLook.current
    @Composable
    fun row(icon: ImageVector, text: String, color: Color) = Row(verticalAlignment = Alignment.CenterVertically) {
        Glyph(icon, 15.dp, color)
        Line(" $text", 14.sp, color = color, weight = FontWeight.Bold)
    }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
        e.xp?.takeIf { it > 0 }?.let { row(Icons.bolt, "+$it XP", look.warm) }
        e.prs?.takeIf { it > 0 }?.let { row(Icons.trophy, if (it == 1) "1 new record" else "$it new records", look.warm) }
        e.level?.let { row(Icons.up, "Level $it", look.accent) }
        e.rank?.let { row(Icons.shield, it, look.accent) }
        e.streak?.takeIf { it > 0 }?.let { row(Icons.flame, "$it-day streak", look.streak) }
    }
}

@Composable
private fun Zones(z: List<Double>) {
    val look = LocalLook.current
    Column(Modifier.fillMaxWidth().padding(horizontal = 14.dp), Arrangement.spacedBy(3.dp)) {
        for (i in 4 downTo 0) Row(verticalAlignment = Alignment.CenterVertically) {
            Line("Z${i + 1}", 11.sp, Modifier.width(22.dp), color = look.quiet, weight = FontWeight.Bold)
            Box(Modifier.weight(1f)) { Box(Modifier.fillMaxWidth(max(0.03f, (z[i] / z.sum()).toFloat())).height(6.dp).clip(CircleShape).background(look.zone(i + 1))) }
            Line(Show.clock(z[i].toLong()), 11.sp, Modifier.width(44.dp), weight = FontWeight.Medium)
        }
    }
}
