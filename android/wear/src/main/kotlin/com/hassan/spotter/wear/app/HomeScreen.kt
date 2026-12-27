package com.hassan.spotter.wear.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumn
import androidx.wear.compose.foundation.lazy.TransformingLazyColumnScope
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import androidx.wear.compose.material3.Button
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.Dialog
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.SurfaceTransformation
import androidx.wear.compose.material3.SwitchButton
import androidx.wear.compose.material3.lazy.TransformationSpec
import androidx.wear.compose.material3.lazy.rememberTransformationSpec
import androidx.wear.compose.material3.lazy.transformedHeight
import com.hassan.spotter.wear.core.CardioPlan
import com.hassan.spotter.wear.core.Machine
import com.hassan.spotter.wear.core.Routine
import com.hassan.spotter.wear.core.RunOption
import com.hassan.spotter.wear.core.SetKind
import com.hassan.spotter.wear.core.Show
import java.time.LocalDate

/** A list on a round screen, moved by finger or crown. */
@Composable
fun Scroll(top: Any? = Unit, content: TransformingLazyColumnScope.(TransformationSpec) -> Unit) {
    val edge = rememberTransformationSpec()
    val state = rememberTransformingLazyColumnState()
    // A list that grows keeps its middle in place, which would push the title off: a new [top] shows it from the start.
    LaunchedEffect(top) { state.scrollToItem(0) }
    ScreenScaffold(scrollState = state) { padding ->
        TransformingLazyColumn(state = state, contentPadding = padding, verticalArrangement = Arrangement.spacedBy(6.dp)) { content(edge) }
    }
}

/** Before a workout: the next one with its Start, the others below, and the battery saver. */
@Composable
fun HomeScreen(start: (Routine) -> Unit, startRun: (CardioPlan, RunOption, Machine, String?) -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    var shown by remember { mutableStateOf<Routine?>(null) }
    val routines = model.deck.plan?.ordered.orEmpty()
    val cardio = model.deck.plan?.cardio
    var going by remember { mutableStateOf<CardioChoice?>(null) }
    var easy by remember { mutableStateOf(false) }
    var week by remember { mutableStateOf(false) }
    if (routines.isEmpty() && cardio == null) return Empty()
    Scroll { edge ->
        item {
            val streak = model.deck.plan?.streak?.on(LocalDate.now()) ?: 0
            if (streak > 0) Row(Modifier.semantics(mergeDescendants = true) { contentDescription = "Streak: $streak days" }, verticalAlignment = Alignment.CenterVertically) {
                Glyph(Icons.flame, 15.dp, look.streak)
                Line(" $streak", 14.sp, color = look.streak, weight = FontWeight.Bold)
            } else Line("Spotter", 14.sp, color = look.quiet)
        }
        if (routines.isNotEmpty()) item { NextCard(routines.first(), { shown = routines.first() }) { start(routines.first()) } }
        if (cardio != null) cardioRows(cardio, edge, look, model.lastMachine, startRun, { going = it }, { week = true }) { easy = true }
        items(maxOf(0, routines.size - 1)) { i ->
            val r = routines[i + 1]
            Button(
                onClick = { shown = r }, modifier = Modifier.fillMaxWidth().transformedHeight(this, edge), transformation = SurfaceTransformation(edge), colors = ButtonDefaults.filledTonalButtonColors(),
                secondaryLabel = { Line("${r.setCount} sets · ${r.minutes} min", 12.sp, color = look.quiet, weight = FontWeight.Medium) },
                label = { Line(r.name, 15.sp) },
            )
        }
        item {
            SwitchButton(
                checked = model.deck.saver, onCheckedChange = model::setSaver, modifier = Modifier.fillMaxWidth().transformedHeight(this, edge), transformation = SurfaceTransformation(edge),
                secondaryLabel = { Line("In workouts only", 12.sp, color = look.quiet, weight = FontWeight.Medium) },
                label = { Line("Battery saver", 14.sp) },
            )
        }
    }
    if (cardio != null) {
        Dialog(visible = week, onDismissRequest = { week = false }) { WeekList(cardio) { going = it } }
        Dialog(visible = easy, onDismissRequest = { easy = false }) { EasyList(cardio) { going = CardioChoice(null, it) } }
        Dialog(visible = going != null, onDismissRequest = { going = null }) { going?.let { CardioStart(cardio, it, startRun) } }
    }
    Dialog(visible = shown != null, onDismissRequest = { shown = null }) {
        shown?.let { r ->
            RoutineScreen(r) {
                shown = null
                start(r)
            }
        }
    }
}

@Composable
private fun NextCard(r: Routine, open: () -> Unit, start: () -> Unit) {
    val look = LocalLook.current
    Pad(open, look.accent.copy(alpha = 0.16f), Modifier.fillMaxWidth(), radius = 28.dp) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Line("NEXT", 11.sp, color = look.accent, weight = FontWeight.Bold)
            Line(r.name, 19.sp, weight = FontWeight.Bold)
            Line("${r.setCount} sets · ${r.minutes} min", 12.sp, color = look.quiet, weight = FontWeight.Medium)
            Spacer(Modifier.height(8.dp))
            StartButton(start)
        }
    }
}

@Composable
fun StartButton(start: () -> Unit) {
    val look = LocalLook.current
    Pad(start, look.accent, Modifier.fillMaxWidth().height(48.dp), radius = 24.dp, tag = "start") {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Glyph(Icons.play, 20.dp, look.onAccent)
            Line(" Start", 16.sp, color = look.onAccent, weight = FontWeight.Bold)
        }
    }
}

@Composable
private fun RoutineScreen(r: Routine, start: () -> Unit) {
    val look = LocalLook.current
    Scroll { edge ->
        item { Line(r.name, 17.sp, Modifier.padding(horizontal = 24.dp), weight = FontWeight.Bold, lines = 2) }
        item { StartButton(start) }
        items(r.exercises.size) { i ->
            val e = r.exercises[i]
            val work = e.sets.filter { it.kind != SetKind.Warmup }
            Column(Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 3.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Line(e.n, 14.sp, lines = 2)
                work.firstOrNull()?.let { Line("${work.size} × ${Show.target(it)}", 12.sp, color = look.quiet, weight = FontWeight.Medium) }
            }
        }
    }
}

@Composable
private fun Empty() {
    val look = LocalLook.current
    ScreenScaffold {
        Column(Modifier.fillMaxSize().padding(horizontal = 22.dp), Arrangement.spacedBy(6.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            Glyph(Icons.phone, 28.dp, look.accent)
            Line("Open Spotter on your phone", 16.sp, weight = FontWeight.Bold, lines = 2)
            Line("Your workouts appear here. After that you can train without it.", 13.sp, color = look.quiet, weight = FontWeight.Medium, lines = 4)
        }
    }
}

/** What the system links to from the heart-rate permission. */
@Composable
fun PrivacyScreen(close: () -> Unit) {
    BackHandler(onBack = close)
    val look = LocalLook.current
    Scroll { edge ->
        item { Glyph(Icons.heart, 24.dp, look.danger) }
        item { Line("Heart rate and calories", 16.sp, Modifier.padding(horizontal = 16.dp), weight = FontWeight.Bold, lines = 2) }
        item {
            Line(
                "Spotter reads them only during a workout, to show them here and in the workout's summary. In cardio it also reads the distance. They go to Spotter on your own phone, which saves them to Health Connect if you allow it, and nowhere else.",
                13.sp, Modifier.padding(horizontal = 8.dp), color = Color.White, weight = FontWeight.Medium, lines = 20,
            )
        }
        item { Button(onClick = close, modifier = Modifier.fillMaxWidth(), label = { Line("OK", 15.sp, Modifier.fillMaxWidth(), color = look.onAccent) }) }
    }
}
