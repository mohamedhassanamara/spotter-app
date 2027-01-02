package com.hassan.spotter.wear.app

import android.text.format.DateFormat
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.curvedComposable
import androidx.wear.compose.foundation.pager.HorizontalPager
import androidx.wear.compose.foundation.pager.rememberPagerState
import androidx.wear.compose.material3.AlertDialog
import androidx.wear.compose.material3.Button
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.Dialog
import androidx.wear.compose.material3.HorizontalPagerScaffold
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.SurfaceTransformation
import androidx.wear.compose.material3.timeTextCurvedText
import androidx.wear.compose.material3.lazy.transformedHeight
import androidx.wear.compose.material3.timeTextSeparator
import com.hassan.spotter.wear.core.Position
import com.hassan.spotter.wear.core.SetKind
import com.hassan.spotter.wear.core.Show
import com.hassan.spotter.wear.core.WatchSession
import com.hassan.spotter.wear.core.WatchSet
import com.hassan.spotter.wear.core.WeightGrid
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.Date
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

private const val CONTROLS = 0
private const val LOG = 1
private const val HEART = 2
private const val MEDIA = 3

/** The time now, looked at every [every] milliseconds. */
@Composable
fun ticking(every: Long): Long {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(every) {
        while (true) {
            now = System.currentTimeMillis()
            delay(every - now % every)
        }
    }
    return now
}

/** The workout: controls on the left, the set in the middle, the heart rate on the right. */
@Composable
fun WorkoutScreen() {
    val model = LocalModel.current
    Paged({ back -> ControlsPage(back) }) { active -> if (model.current == null) AllDone() else if (model.isResting) RestPage() else LogPage(active) }
}

/** The pages of anything under way: [controls], [now], the heart rate, and the music. */
@Composable
fun Paged(controls: @Composable (back: () -> Unit) -> Unit, now: @Composable (active: Boolean) -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    val pager = rememberPagerState(LOG) { 4 }
    val scope = rememberCoroutineScope()
    fun go(page: Int) = scope.launch { if (model.saver.animates) pager.animateScrollToPage(page) else pager.scrollToPage(page) }
    BackHandler(pager.currentPage != LOG) { go(LOG) }
    val bpm = model.tracked?.heart?.latest
    // Heart rate beside the clock on every page.
    ScreenScaffold(timeText = {
        Clock { time ->
            timeTextCurvedText(time)
            if (bpm != null) {
                timeTextSeparator()
                curvedComposable { Glyph(Icons.heart, 11.dp, look.zone(model.zone)) }
                timeTextCurvedText(" ${bpm.roundToInt()}")
            }
        }
    }) {
        HorizontalPagerScaffold(pagerState = pager) {
            HorizontalPager(state = pager) { page ->
                when (page) {
                    CONTROLS -> controls { go(LOG) }
                    LOG -> now(pager.currentPage == LOG)
                    HEART -> HeartPage()
                    else -> MediaPage(pager.currentPage == MEDIA)
                }
            }
        }
    }
}

/** Fits a page made for a 225 dp watch to this one: [u] is a unit of that size. Text on these pages follows it and the user's text size a little. */
@Composable
fun Round(content: @Composable (u: Dp) -> Unit) = BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) { content(maxHeight / 225) }

@Composable
fun text(u: Dp, size: Int) = with(LocalDensity.current) { (u * size * min(fontScale, 1.12f)).toSp() }

// ---- the set ----

@Composable
private fun LogPage(active: Boolean) {
    val model = LocalModel.current
    val look = LocalLook.current
    val s = model.session ?: return
    val p = model.current ?: return
    val v = model.values ?: return
    val ex = s.exercises[p.ex]
    val set = ex.sets[p.set]
    var asking by remember { mutableStateOf(false) }
    var listing by remember { mutableStateOf(false) }
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 29), horizontalAlignment = Alignment.CenterHorizontally) {
            Pad({ listing = true }, Color.Transparent, Modifier.width(u * 158).height(u * 33), radius = u * 10, name = "${ex.n}. Show all exercises", tag = "exercise") {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Line(ex.n, text(u, 15), Modifier.weight(1f, fill = false), weight = FontWeight.Bold)
                        Glyph(Icons.down, u * 14, look.quiet)
                    }
                    Line(detail(s, p), text(u, 12), color = look.accent, weight = FontWeight.Medium)
                }
            }
            Spacer(Modifier.height(u * 3))
            NumberPad(u, set, ex.grid, v.weight, v.reps, v.effort, active && !asking && !listing, { w, r, e -> model.change { it.copy(weight = w, reps = r, effort = e) } }) {
                Pad({ if (!model.log()) asking = true }, look.accent, Modifier.weight(1f).fillMaxHeight(), radius = u * 21, name = "Log set", tag = "log") { Glyph(Icons.check, u * 28, look.onAccent) }
            }
            Line(following(s, model), text(u, 11), Modifier.padding(top = u * 3).width(u * 122), color = look.quiet, weight = FontWeight.Medium)
        }
    }
    Dialog(visible = asking, onDismissRequest = { asking = false }) {
        Scroll { edge ->
            item { Line("Heavier than planned and short on reps. What happened?", 13.sp, Modifier.padding(horizontal = 14.dp), color = look.quiet, lines = 4) }
            items(model.deck.live.reasons.size) { i ->
                val r = model.deck.live.reasons[i]
                Button(onClick = { asking = false; model.log(r.id) }, modifier = Modifier.fillMaxWidth().transformedHeight(this, edge), transformation = SurfaceTransformation(edge), colors = ButtonDefaults.filledTonalButtonColors(), label = { Line(r.label, 14.sp, lines = 2) })
            }
        }
    }
    Dialog(visible = listing, onDismissRequest = { listing = false }) { ExerciseList { listing = false } }
}

private fun detail(s: WatchSession, p: Position): String {
    val ex = s.exercises[p.ex]
    val set = s.at(p)
    var out = s.label(p)
    val last = ex.last.getOrNull(ex.sets.take(p.set + 1).count { it.kind == SetKind.Working } - 1)
    if (set.kind == SetKind.Working && last != null) out += " · last ${Show.weight(last.w)}×${last.r}"
    else if (set.min != null && set.max != null) out += if (set.min == set.max) " · ${set.min} reps" else " · ${set.min}–${set.max} reps"
    return out
}

private fun following(s: WatchSession, model: WatchModel): String {
    val n = model.following ?: return "Last set"
    val target = Show.target(s.at(n))
    return if (n.ex == model.current?.ex) "Next: $target" else "Next: ${s.exercises[n.ex].n}"
}

/** Weight, reps and effort, moved by the crown or − and +. The weight only stops at loads the gym has. */
@Composable
private fun NumberPad(
    u: Dp, set: WatchSet, grid: List<Double>, weight: Double, reps: Int, effort: Int?, active: Boolean,
    onChange: (Double, Int, Int?) -> Unit, action: @Composable RowScope.() -> Unit,
) {
    val look = LocalLook.current
    val hold = set.kind == SetKind.Hold
    var onReps by remember(set.a) { mutableStateOf(false) }
    val focus = remember { FocusRequester() }
    val haptics = LocalHapticFeedback.current
    var turned by remember { mutableFloatStateOf(0f) }
    val notch = with(LocalDensity.current) { 32.dp.toPx() }
    fun step(n: Int) {
        val by = if (hold) 5 else 1
        if (onReps) onChange(weight, (reps + n * by).coerceIn(by, 999), effort) else onChange(WeightGrid.moved(weight, n, grid), reps, effort)
    }
    LaunchedEffect(active) { if (active) focus.requestFocus() }
    Column(
        Modifier.onRotaryScrollEvent {
            turned += it.verticalScrollPixels
            val n = (turned / notch).toInt()
            if (n != 0) {
                turned -= n * notch
                haptics.performHapticFeedback(HapticFeedbackType.SegmentTick)
                step(n)
            }
            true
        }.focusRequester(focus).focusable(),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(u * 4),
    ) {
        Row(Modifier.width(u * 196).height(u * 47), horizontalArrangement = Arrangement.spacedBy(u * 5)) {
            Number(u, if (weight == 0.0) "BW" else Show.weight(weight), if (weight < 0) "KG ASSIST" else "KG", !onReps, "weight") { onReps = false }
            Number(u, "$reps", if (hold) "SEC" else "REPS", onReps, "reps") { onReps = true }
        }
        if (set.e != null) Row(Modifier.width(u * 202).height(u * 29), horizontalArrangement = Arrangement.spacedBy(u * 4), verticalAlignment = Alignment.CenterVertically) {
            Line("Reps\nleft", text(u, 9), Modifier.width(u * 26), color = look.quiet, lines = 2)
            listOf("0", "1", "2", "3+").forEachIndexed { e, name ->
                val on = effort == e
                val said = listOf("No reps left", "One rep left", "Two reps left", "Three or more reps left")[e]
                Pad({ onChange(weight, reps, e) }, if (on) look.warm else look.panel, Modifier.weight(1f).fillMaxHeight(), radius = u * 12, name = said, tag = "effort$e", chosen = on) {
                    Line(name, text(u, 15), color = if (on) Color.Black else Color.White, weight = FontWeight.Bold)
                }
            }
        }
        Row(Modifier.width(u * if (set.e != null) 170 else 196).height(u * if (set.e != null) 40 else 54), horizontalArrangement = Arrangement.spacedBy(u * 5)) {
            Pad({ step(-1) }, look.panel, Modifier.width(u * if (set.e != null) 44 else 48).fillMaxHeight(), radius = u * 21, name = if (onReps) "Fewer" else "Lighter", tag = "minus") { Glyph(Icons.minus, u * 22) }
            action()
            Pad({ step(1) }, look.panel, Modifier.width(u * if (set.e != null) 44 else 48).fillMaxHeight(), radius = u * 21, name = if (onReps) "More" else "Heavier", tag = "plus") { Glyph(Icons.plus, u * 22) }
        }
    }
}

@Composable
private fun RowScope.Number(u: Dp, value: String, unit: String, on: Boolean, tag: String, pick: () -> Unit) {
    val look = LocalLook.current
    Pad(pick, if (on) look.accent.copy(alpha = 0.18f) else look.panel, Modifier.weight(1f).fillMaxHeight(), radius = u * 16, outline = if (on) look.accent else null, name = "$value ${unit.lowercase()}", tag = tag, chosen = on) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            BasicText(
                value, Modifier.padding(horizontal = u * 6).height(u * 30), maxLines = 1, autoSize = TextAutoSize.StepBased(text(u, 14), text(u, 28)),
                style = TextStyle(color = Color.White, fontWeight = FontWeight.Bold, fontFeatureSettings = "tnum", textAlign = TextAlign.Center),
            )
            Line(unit, text(u, 10), color = if (on) look.accent else look.quiet, weight = FontWeight.Bold)
        }
    }
}

@Composable
private fun ExerciseList(close: () -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    val s = model.session ?: return
    Scroll { edge ->
        // A Yellow or Red day: this exercise at last time's weights, or lighter.
        val at = model.current?.ex
        if (at != null && s.exercises[at].canSwitch) item {
            val full = s.exercises[at].day == "full"
            Button(
                onClick = { model.feelGood(!full, at); close() }, modifier = Modifier.fillMaxWidth().transformedHeight(this, edge), transformation = SurfaceTransformation(edge),
                colors = ButtonDefaults.filledTonalButtonColors(), label = { Line(if (full) "This one lighter" else "This one at last time's weights", 14.sp, color = look.warm, lines = 2, align = TextAlign.Start) },
            )
        }
        items(s.exercises.size) { i ->
            val e = s.exercises[i]
            Button(
                onClick = { model.pick(i); close() }, modifier = Modifier.fillMaxWidth().transformedHeight(this, edge), transformation = SurfaceTransformation(edge), enabled = !e.isDone,
                colors = if (i == model.current?.ex) ButtonDefaults.filledVariantButtonColors() else ButtonDefaults.filledTonalButtonColors(),
                icon = if (e.isDone) ({ Glyph(Icons.check, 18.dp, look.accent) }) else null,
                secondaryLabel = { Line("${e.sets.count { it.isDone }} of ${e.sets.size} sets", 12.sp, color = look.quiet, weight = FontWeight.Medium) },
                label = { Line(e.n, 14.sp, lines = 2, align = TextAlign.Start) },
            )
        }
    }
}

// ---- the rest ----

@Composable
private fun RestPage() {
    val model = LocalModel.current
    val look = LocalLook.current
    val s = model.session ?: return
    val end = s.restEnd ?: return
    val p = model.current ?: return
    var correcting by remember { mutableStateOf<WatchSet?>(null) }
    val now = ticking(1000)
    val left = max(0L, end - now)
    Box(Modifier.fillMaxSize()) {
        // The rest runs out around the edge of the watch.
        val part = left.toFloat() / (max(1, s.restTotal ?: 1) * 1000f)
        Canvas(Modifier.fillMaxSize().padding(5.dp)) {
            val w = 6.dp.toPx()
            val at = Offset(w / 2, w / 2)
            val size = Size(size.width - w, size.height - w)
            // Open at the top, where the clock is.
            drawArc(look.panel, -50f, 280f, false, at, size, style = Stroke(w, cap = StrokeCap.Round))
            drawArc(look.accent, -50f, 280f * min(1f, part), false, at, size, style = Stroke(w, cap = StrokeCap.Round))
        }
        Round { u ->
            Column(Modifier.fillMaxSize().padding(top = u * 32), horizontalAlignment = Alignment.CenterHorizontally) {
                Line("REST", text(u, 11), color = look.quiet, weight = FontWeight.Bold)
                Line(Show.clock((left + 999) / 1000), text(u, 42), weight = FontWeight.Bold)
                Spacer(Modifier.height(u * 3))
                Row(Modifier.width(u * 182).height(u * 42), horizontalArrangement = Arrangement.spacedBy(u * 5)) {
                    Pad({ model.adjustRest(-15) }, look.panel, Modifier.weight(1f).fillMaxHeight(), radius = u * 21, name = "15 seconds less", tag = "less") { Line("−15", text(u, 15), weight = FontWeight.Bold) }
                    Pad(model::skipRest, look.accent, Modifier.weight(1f).fillMaxHeight(), radius = u * 21, name = "Skip rest", tag = "skip") { Glyph(Icons.skip, u * 24, look.onAccent) }
                    Pad({ model.adjustRest(15) }, look.panel, Modifier.weight(1f).fillMaxHeight(), radius = u * 21, name = "15 seconds more", tag = "more") { Line("+15", text(u, 15), weight = FontWeight.Bold) }
                }
                Spacer(Modifier.height(u * 4))
                Line(s.exercises[p.ex].n, text(u, 13), Modifier.width(u * 172))
                Line("${s.label(p)} · ${Show.target(s.at(p))}", text(u, 12), Modifier.width(u * 164), color = look.accent, weight = FontWeight.Bold)
                s.lastDone?.let { last ->
                    Pad({ correcting = last }, look.panel, Modifier.padding(top = u * 4).width(u * 92).height(u * 26), radius = u * 14, name = "Change the last set", tag = "correct") {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Glyph(Icons.edit, u * 13)
                            Line(" Last set", text(u, 12))
                        }
                    }
                }
            }
        }
    }
    Dialog(visible = correcting != null, onDismissRequest = { correcting = null }) { correcting?.let { set -> Correct(set) { correcting = null } } }
}

/** The last set again: its weight, reps and effort. */
@Composable
private fun Correct(set: WatchSet, close: () -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    var weight by remember { mutableStateOf(set.w) }
    var reps by remember { mutableStateOf(set.r) }
    var effort by remember { mutableStateOf(set.e) }
    ScreenScaffold {
        Round { u ->
            Column(Modifier.fillMaxSize().padding(top = u * 30), horizontalAlignment = Alignment.CenterHorizontally) {
                Line("Last set", text(u, 14), color = look.quiet)
                Line(model.exercise(set)?.n ?: "", text(u, 12), Modifier.width(u * 160), color = look.accent)
                Spacer(Modifier.height(u * 5))
                NumberPad(u, set, model.exercise(set)?.grid.orEmpty(), weight, reps, effort, true, { w, r, e -> weight = w; reps = r; effort = e }) {
                    Pad({ model.correct(set, weight, reps, effort); close() }, look.accent, Modifier.weight(1f).fillMaxHeight(), radius = u * 21, tag = "save") { Line("Save", text(u, 16), color = look.onAccent, weight = FontWeight.Bold) }
                }
            }
        }
    }
}

@Composable
private fun AllDone() {
    val model = LocalModel.current
    val look = LocalLook.current
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 36), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(Modifier.size(u * 38).clip(CircleShape).background(look.accent), Alignment.Center) { Glyph(Icons.check, u * 26, look.onAccent) }
            Line("All sets done", text(u, 16), Modifier.padding(vertical = u * 6), weight = FontWeight.Bold)
            Pad(model::finish, look.accent, Modifier.width(u * 184).height(u * 46), radius = u * 23, tag = "finish") { Line("Finish workout", text(u, 16), color = look.onAccent, weight = FontWeight.Bold) }
            Pad(model::addSet, look.panel, Modifier.padding(top = u * 6).width(u * 124).height(u * 34), radius = u * 17) { Line("Add a set", text(u, 13)) }
        }
    }
}

// ---- the heart ----

@Composable
fun HeartPage() {
    val model = LocalModel.current
    val look = LocalLook.current
    val t = model.tracked
    val heart = t?.heart
    val now = ticking(if (model.saver.isOn) 10_000 else 2000)
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 28), horizontalAlignment = Alignment.CenterHorizontally) {
            if (model.recording == Recorder.State.Idle && t != null && heart?.latest == null) {
                Line("Not recording. Allow heart rate and activity for Spotter in the watch's settings.", text(u, 12), Modifier.width(u * 176).padding(top = u * 8), color = look.quiet, lines = 4)
            } else {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Pulse(u, look.zone(model.zone), heart?.latest != null && model.saver.animates)
                    Line(" ${Show.bpm(heart?.latest)}", text(u, 38), weight = FontWeight.Bold)
                }
                Line(model.zone?.let { "Zone $it" } ?: if (heart?.latest == null) "Looking for your pulse" else "bpm", text(u, 12), color = if (model.zone == null) look.quiet else look.zone(model.zone))
            }
            if (heart != null && model.saver.showsGraph) HeartChart(heart.steps(heart.graphStart(now), now, 50), look.danger, Modifier.padding(top = u * 2).width(u * 190).height(u * 48))
            else Spacer(Modifier.height(u * 16))
            Row(Modifier.width(u * 176).height(u * 12).clearAndSetSemantics {}, Arrangement.spacedBy(u * 3), Alignment.CenterVertically) {
                for (z in 1..5) Box(Modifier.weight(1f).height(u * if (z == model.zone) 8 else 5).clip(CircleShape).background(look.zone(z).copy(alpha = if (z == model.zone) 1f else 0.28f)))
            }
            Row(Modifier.width(u * 168).padding(top = u * 2)) {
                Fact("${t?.kcal?.roundToInt() ?: 0}", "KCAL", text(u, 17), text(u, 9))
                Fact(Show.bpm(heart?.average), "AVG", text(u, 17), text(u, 9))
                Fact(Show.bpm(heart?.highest), "MAX", text(u, 17), text(u, 9))
                t?.metres?.takeIf { it >= 10 }?.let { Fact(Show.km(it), "KM", text(u, 17), text(u, 9)) }
            }
            model.session?.let { Line(it.run?.let { r -> Show.clock(r.active(now).toLong()) } ?: "${Show.clock((now - it.start) / 1000)} · ${it.doneCount}/${it.workingSets.size} sets", text(u, 12), Modifier.padding(top = u * 2), color = look.quiet) }
            if (model.saver.isOn) Row(verticalAlignment = Alignment.CenterVertically) {
                Glyph(Icons.battery, u * 11, look.warm)
                Line(if (model.lowPower) " Watch saver on" else " Saver on", text(u, 11), color = look.warm)
            }
        }
    }
}

@Composable
private fun Pulse(u: Dp, color: Color, beating: Boolean) {
    if (!beating) return Glyph(Icons.heart, u * 20, color)
    val t = rememberInfiniteTransition()
    val k by t.animateFloat(0.88f, 1.08f, infiniteRepeatable(tween(450), RepeatMode.Reverse))
    Box(Modifier.scale(k)) { Glyph(Icons.heart, u * 20, color) }
}

@Composable
fun RowScope.Fact(value: String, unit: String, size: androidx.compose.ui.unit.TextUnit = 18.sp, small: androidx.compose.ui.unit.TextUnit = 10.sp) {
    Column(Modifier.weight(1f).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally) {
        Line(value, size, weight = FontWeight.Bold)
        Line(unit, small, color = LocalLook.current.quiet, weight = FontWeight.Bold)
    }
}

// ---- controls ----

@Composable
private fun ControlsPage(back: () -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    var ending by remember { mutableStateOf(false) }
    val paused = model.recording == Recorder.State.Paused
    Round { u ->
        Column(Modifier.fillMaxSize().padding(top = u * 36), Arrangement.spacedBy(u * 5), Alignment.CenterHorizontally) {
            Row(horizontalArrangement = Arrangement.spacedBy(u * 5)) {
                Control(u, "End", Icons.close, look.danger, 76, tag = "end") { ending = true }
                Control(u, if (paused) "Resume" else "Pause", if (paused) Icons.play else Icons.pause, look.warm, 76, paused || model.recording == Recorder.State.Running, "pause") { model.togglePause() }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(u * 5)) {
                Control(u, "Add set", Icons.plus, look.accent, 92, tag = "add") { model.addSet(); back() }
                Control(u, "Undo", Icons.undo, Color.White, 92, model.session?.lastDone != null, "undo") { model.undo(); back() }
            }
            val on = model.deck.saver
            val s0 = model.session
            val good = s0?.feelsGood
            if (good == null) Control(u, if (on) "Saver on" else "Saver", Icons.battery, if (on) look.warm else Color.White, 104, tag = "saver") { model.setSaver(!on) }
            else Row(horizontalArrangement = Arrangement.spacedBy(u * 5)) {
                Control(u, if (good) "Lighter" else "Feel good", if (good) Icons.down else Icons.bolt, look.warm, 76, tag = "day") { model.feelGood(!good); back() }
                Control(u, if (on) "Saver on" else "Saver", Icons.battery, if (on) look.warm else Color.White, 76, tag = "saver") { model.setSaver(!on) }
            }
        }
    }
    val s = model.session
    val left = s?.let { it.workingSets.size - it.doneCount } ?: 0
    AlertDialog(
        visible = ending, onDismissRequest = { ending = false },
        title = { Line(if (s == null || s.doneCount == 0) "No sets logged yet" else if (left == 0) "All sets done" else if (left == 1) "1 set is still open" else "$left sets are still open", 16.sp, lines = 2) },
    ) {
        if ((s?.doneCount ?: 0) > 0) item { Choice("Finish and save", look.accent, look.onAccent, "finish") { ending = false; model.finish() } }
        item { Choice("Keep going", look.panel, Color.White, "keep") { ending = false; back() } }
        item { Choice("Discard workout", look.danger.copy(alpha = 0.22f), look.danger, "discard") { ending = false; model.discard() } }
    }
}

@Composable
fun Choice(name: String, fill: Color, ink: Color, tag: String, act: () -> Unit) =
    Pad(act, fill, Modifier.fillMaxWidth().height(48.dp), radius = 24.dp, tag = tag) { Line(name, 15.sp, color = ink, weight = FontWeight.Bold) }

@Composable
fun Control(u: Dp, name: String, icon: ImageVector, color: Color, width: Int, enabled: Boolean = true, tag: String, act: () -> Unit) =
    Pad(act, color.copy(alpha = 0.18f), Modifier.width(u * width).height(u * 50), radius = u * 22, enabled = enabled, tag = tag) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Glyph(icon, u * 22, color)
            Line(name, text(u, 12))
        }
    }

// ---- wrist down ----

/** Always-on: what matters at a glance, thin and grey, redrawn once a minute, moved a little each time so nothing burns in. */
@Composable
fun GlanceScreen(minute: Int) {
    val model = LocalModel.current
    val context = LocalContext.current
    val s = model.session ?: return
    val look = LocalLook.current
    val clock = DateFormat.getTimeFormat(context)
    fun time(at: Long) = clock.format(Date(at))
    Column(
        Modifier.fillMaxSize().background(Color.Black).offset(x = (minute % 5 - 2).dp, y = (minute * 2 % 5 - 2).dp).padding(horizontal = 26.dp),
        Arrangement.Center, Alignment.CenterHorizontally,
    ) {
        Line(time(System.currentTimeMillis()), 14.sp, color = look.quiet, weight = FontWeight.Normal)
        // Seconds would stand still here, so it says when the rest is over. The watch taps the wrist then.
        if (model.isResting) Line("Rest until ${time(s.restEnd ?: 0)}", 17.sp, Modifier.padding(top = 8.dp), color = Color.LightGray, weight = FontWeight.Normal)
        val p = model.current
        val run = s.run
        if (run != null) {
            val at = run.at(System.currentTimeMillis())
            Line(if (at.isOver) "All done" else at.step.n, 20.sp, Modifier.padding(top = 8.dp), color = look.accent, weight = FontWeight.Normal)
            if (run.isPaused) Line("Paused", 17.sp, color = Color.LightGray, weight = FontWeight.Normal)
            else if (!at.isOver) Line("until ${time(System.currentTimeMillis() + at.secondsLeft * 1000L)}", 17.sp, color = Color.LightGray, weight = FontWeight.Normal)
            if (at.step.lo != null && at.step.hi != null && !at.isOver) Line("${at.step.lo}–${at.step.hi} bpm", 13.sp, color = look.quiet, weight = FontWeight.Normal)
        } else if (p != null) {
            Line(s.exercises[p.ex].n, 15.sp, Modifier.padding(top = 8.dp), color = Color.LightGray, weight = FontWeight.Normal, lines = 2)
            Line(Show.target(s.at(p)), 24.sp, color = look.accent, weight = FontWeight.Normal)
            Line(s.label(p), 12.sp, color = look.quiet, weight = FontWeight.Normal)
        } else Line("All sets done", 17.sp, Modifier.padding(top = 8.dp), color = Color.LightGray, weight = FontWeight.Normal)
        model.tracked?.heart?.latest?.let { Line("♡ ${it.roundToInt()}", 13.sp, Modifier.padding(top = 6.dp), color = look.quiet, weight = FontWeight.Normal) }
    }
}
