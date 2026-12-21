package com.mpbunce.forge.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.AppViewModel
import com.mpbunce.forge.core.Goal
import com.mpbunce.forge.core.Goals
import com.mpbunce.forge.core.PersonalBests
import com.mpbunce.forge.core.LiftChart
import com.mpbunce.forge.core.WeightConverter

private val Green = com.mpbunce.forge.ui.Palette.good

// ---- Charts ----

@Composable
fun ChartsSection(vm: AppViewModel) {
    val cycles by vm.cycles.collectAsState()
    val s by vm.settings.collectAsState()
    val names = remember(cycles) { PersonalBests.lifts(cycles).filter { n -> LiftChart.points(n, cycles, false).isNotEmpty() } }
    var picked by remember { mutableStateOf<String?>(null) }
    val lift = picked?.takeIf { it in names } ?: names.firstOrNull()
    if (lift == null) {
        Card {
            Text("No chart yet", fontWeight = FontWeight.SemiBold)
            Caption("Tick off sets and finish a training day. Forge then charts your estimated one-rep max for each lift.")
        }
        return
    }
    val points = LiftChart.points(lift, cycles, s.usesKilograms)
    Chips(names, lift, { it }, onSelect = { picked = it })
    Card {
        SectionLabel("$lift · estimated 1RM (${s.unit})")
        if (points.size < 2) Caption("One finished session so far. The line appears after your second.")
        else LineChart(points.map { it.oneRepMax })
        val latest = points.last().oneRepMax; val top = points.maxOf { it.oneRepMax }
        KeyRow("Latest", "${WeightConverter.format(Math.round(latest * 10) / 10.0)} ${s.unit}")
        KeyRow("Highest", "${WeightConverter.format(Math.round(top * 10) / 10.0)} ${s.unit}")
        KeyRow("Sessions", points.size.toString())
    }
}

@Composable
private fun LineChart(values: List<Double>) {
    val line = MaterialTheme.colorScheme.primary
    val grid = MaterialTheme.colorScheme.surfaceVariant
    val lo = values.min(); val hi = values.max()
    val pad = maxOf((hi - lo) * 0.15, 1.0)
    val bottom = lo - pad; val span = (hi + pad) - bottom
    Canvas(Modifier.fillMaxWidth().height(170.dp)) {
        repeat(4) { i -> val y = size.height * i / 3f; drawLine(grid, Offset(0f, y), Offset(size.width, y), strokeWidth = 2f) }
        fun at(i: Int) = Offset(size.width * i / (values.size - 1), (size.height * (1 - (values[i] - bottom) / span)).toFloat())
        val path = Path().apply { moveTo(at(0).x, at(0).y); for (i in 1 until values.size) lineTo(at(i).x, at(i).y) }
        drawPath(path, line, style = Stroke(width = 5f))
        values.indices.forEach { drawCircle(line, 7f, at(it)) }
    }
}

// ---- Goals ----

@Composable
fun GoalsSection(vm: AppViewModel) {
    val goals by vm.goals.collectAsState()
    val cycles by vm.cycles.collectAsState()
    androidx.compose.runtime.LaunchedEffect(cycles.size, goals.size) { vm.syncGoals() }
    Caption("Lift goals tick themselves off when you log a set at the target weight. Tick the rest off yourself.")
    goals.forEach { g -> GoalRow(vm, g, cycles) }
    OutlinedButton(onClick = { vm.editingGoal = null; vm.open(com.mpbunce.forge.Screen.EditGoal) }, modifier = Modifier.fillMaxWidth()) { Text("＋ Add goal") }
    RunningGoals(vm)
}

@Composable
private fun GoalRow(vm: AppViewModel, g: Goal, cycles: List<com.mpbunce.forge.core.Cycle>) {
    Card(onClick = { vm.editingGoal = g; vm.open(com.mpbunce.forge.Screen.EditGoal) }) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(if (g.isCompleted) "✔" else "○", Modifier.clickable { vm.toggleGoal(g) }.padding(4.dp), fontSize = 24.sp, color = if (g.isCompleted) Green else MaterialTheme.colorScheme.onSurfaceVariant)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(g.text, fontWeight = FontWeight.Medium)
                val target = g.targetLbs
                if (g.isCompleted && g.completionDate != null) Caption("Completed on ${date(g.completionDate!!)}", color = Green)
                else if (target != null) {
                    val best = Goals.progress(g, cycles)?.lbs ?: 0.0
                    Caption("Best: ${WeightConverter.format(Math.rint(best))} / ${WeightConverter.format(target)} lbs")
                    Bar(best / target, MaterialTheme.colorScheme.primary)
                }
            }
        }
    }
}

@Composable
fun GoalFormScreen(vm: AppViewModel) {
    val goal = vm.editingGoal
    var text by remember { mutableStateOf(goal?.text ?: "") }
    var lift by remember { mutableStateOf(goal?.autoLift) }
    var target by remember { mutableStateOf(goal?.targetLbs?.let { WeightConverter.format(it) } ?: "") }
    var confirmDelete by remember { mutableStateOf(false) }
    val tracked = lift != null
    val lbs = target.toDoubleOrNull()
    Scaffold(topBar = { TopBar(if (goal == null) "New goal" else "Edit goal", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Card {
                OutlinedTextField(text, { text = it }, label = { Text("Goal") }, modifier = Modifier.fillMaxWidth())
                SectionLabel("Track automatically")
                Chips(listOf<String?>(null) + Goals.lifts + Goals.TOTAL, lift, { when (it) { null -> "By hand"; Goals.TOTAL -> "Squat + Bench + Deadlift"; else -> it } }, onSelect = { lift = it })
                if (tracked) NumberField(target, { target = it }, "Target weight (lbs)", Modifier.fillMaxWidth())
                Caption(if (tracked) "Ticks itself off when your logged sets reach the target." else "You tick this goal off yourself.")
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                androidx.compose.material3.Button(
                    onClick = { vm.saveGoal(goal, text, lift, lbs); vm.back() },
                    enabled = text.isNotBlank() && (!tracked || (lbs != null && lbs > 0)),
                ) { Text("Save") }
                if (goal != null) OutlinedButton(onClick = { confirmDelete = true }) { Text("Delete") }
            }
        }
    }
    if (confirmDelete && goal != null) AlertDialog(
        onDismissRequest = { confirmDelete = false }, title = { Text("Delete this goal?") },
        confirmButton = { TextButton(onClick = { vm.deleteGoal(goal); confirmDelete = false; vm.back() }) { Text("Delete") } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } },
    )
}
