package com.hassan.spotter.wear.app

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumnScope
import androidx.wear.compose.material3.Button
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.SurfaceTransformation
import androidx.wear.compose.material3.lazy.TransformationSpec
import androidx.wear.compose.material3.lazy.transformedHeight
import com.hassan.spotter.wear.core.CardioPlan
import com.hassan.spotter.wear.core.Machine
import com.hassan.spotter.wear.core.PlannedCardio
import com.hassan.spotter.wear.core.RunOption
import com.hassan.spotter.wear.core.Show
import com.hassan.spotter.wear.core.short
import java.time.LocalDate

/** What was opened: a session of the plan, or an easy one. */
data class CardioChoice(val session: PlannedCardio?, val easy: RunOption? = null)

/** Cardio on the first page: the session of the plan, else a way to an easy one. */
fun TransformingLazyColumnScope.cardioRows(plan: CardioPlan, edge: TransformationSpec, look: Look, open: (CardioChoice) -> Unit, easy: () -> Unit) {
    val today = LocalDate.now().toString()
    val sessions = plan.open(today)
    val done = plan.doneToday && plan.date == today
    sessions.firstOrNull()?.let { s ->
        val o = s.picked ?: return@let
        val m = plan.machine(s.machine)
        item {
            Pad({ open(CardioChoice(s)) }, look.warm.copy(alpha = 0.14f), Modifier.fillMaxWidth(), radius = 26.dp, tag = "cardio-today") {
                Column(Modifier.padding(horizontal = 14.dp, vertical = 11.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Line(if (s.date == today) "CARDIO TODAY" else "CARDIO FROM ${s.day.uppercase()}", 11.sp, color = look.warm, weight = FontWeight.Bold)
                    Line(o.title(m), 17.sp, weight = FontWeight.Bold, lines = 2)
                    Line("${o.minutes} min · ${m.label}", 12.sp, color = look.quiet, weight = FontWeight.Medium)
                }
            }
        }
    }
    items(maxOf(0, sessions.size - 1)) { i ->
        val s = sessions[i + 1]
        CardioButton("From ${s.day}", "${s.picked?.minutes ?: 0} min · ${plan.machine(s.machine).label}", false, Modifier.transformedHeight(this, edge), SurfaceTransformation(edge)) { open(CardioChoice(s)) }
    }
    item { CardioButton("Easy cardio", if (done) "Today's session is done" else "Any machine", done, Modifier.transformedHeight(this, edge), SurfaceTransformation(edge), easy) }
}

@Composable
private fun CardioButton(title: String, detail: String, done: Boolean, modifier: Modifier, shape: SurfaceTransformation, tap: () -> Unit) {
    val look = LocalLook.current
    Button(
        onClick = tap, modifier = modifier.fillMaxWidth(), transformation = shape, colors = ButtonDefaults.filledTonalButtonColors(),
        icon = { Glyph(if (done) Icons.check else Icons.run, 20.dp, look.warm) },
        secondaryLabel = { Line(detail, 12.sp, color = look.quiet, weight = FontWeight.Medium) },
        label = { Line(title, 15.sp) },
    )
}

@Composable
fun EasyList(plan: CardioPlan, open: (RunOption) -> Unit) {
    Scroll { edge ->
        item { Line("Easy cardio", 16.sp, weight = FontWeight.Bold) }
        items(plan.easy.size) { i ->
            val o = plan.easy[i]
            Button(
                onClick = { open(o) }, modifier = Modifier.fillMaxWidth().transformedHeight(this, edge), transformation = SurfaceTransformation(edge), colors = ButtonDefaults.filledTonalButtonColors(),
                label = { Line(o.label, 15.sp, Modifier.fillMaxWidth()) },
            )
        }
    }
}

/** Start at the top; below it what can be changed: how hard, and on what. */
@Composable
fun CardioStart(plan: CardioPlan, choice: CardioChoice, start: (CardioPlan, RunOption, Machine, String?) -> Unit) {
    val model = LocalModel.current
    val look = LocalLook.current
    val s = choice.session
    var option by remember(choice) { mutableStateOf(s?.picked?.id) }
    var machine by remember(choice) { mutableStateOf(s?.machine ?: model.lastMachine) }
    val o = choice.easy ?: s?.options?.firstOrNull { it.id == option } ?: s?.picked ?: return
    val m = plan.machine(machine)
    val options = s?.options.orEmpty()
    val machines = plan.ordered
    val parts = o.steps(m).short()

    Scroll { edge ->
        item {
            Column(Modifier.padding(horizontal = 18.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Line(o.title(m), 17.sp, weight = FontWeight.Bold, lines = 2)
                Line("${o.minutes} min · ${m.label}", 12.sp, color = look.quiet, weight = FontWeight.Medium)
            }
        }
        item { StartButton { start(plan, o, m, s?.key) } }
        if (options.size > 1) {
            item { Line("HOW HARD", 11.sp, Modifier.padding(top = 6.dp), color = look.quiet, weight = FontWeight.Bold) }
            items(options.size) { i -> options[i].let { x -> Pick(x.label, "${x.minutes} min", x.id == o.id) { option = x.id } } }
        }
        item { Line("ON", 11.sp, Modifier.padding(top = 6.dp), color = look.quiet, weight = FontWeight.Bold) }
        items(machines.size) { i -> machines[i].let { x -> Pick(x.label, null, x.id == m.id) { machine = x.id } } }
        item { Line("PARTS", 11.sp, Modifier.padding(top = 6.dp), color = look.quiet, weight = FontWeight.Bold) }
        items(parts.size) { i ->
            val (p, n) = parts[i]
            Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 2.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.width(4.dp).height(26.dp).clip(CircleShape).background(look.zone(p.z)))
                Spacer(Modifier.width(8.dp))
                Column(Modifier.weight(1f)) {
                    Line(p.n, 13.sp)
                    Line(if (p.lo != null && p.hi != null) "${p.lo}–${p.hi} bpm" else "By effort", 11.sp, color = look.quiet, weight = FontWeight.Medium)
                }
                Line((if (n > 1) "$n × " else "") + Show.clock(p.s.toLong()), 13.sp, color = look.quiet)
            }
        }
    }
}

@Composable
private fun Pick(title: String, detail: String?, on: Boolean, tap: () -> Unit) {
    val look = LocalLook.current
    Pad(tap, if (on) look.accent.copy(alpha = 0.16f) else look.panel, Modifier.fillMaxWidth().height(48.dp), radius = 22.dp, outline = if (on) look.accent else null, chosen = on) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Line(title, 14.sp, align = TextAlign.Start)
                if (detail != null) Line(detail, 11.sp, color = look.quiet, weight = FontWeight.Medium)
            }
            if (on) Glyph(Icons.check, 18.dp, look.accent)
        }
    }
}
