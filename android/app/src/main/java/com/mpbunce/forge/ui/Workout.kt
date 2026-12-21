package com.mpbunce.forge.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.AppViewModel
import com.mpbunce.forge.Screen
import com.mpbunce.forge.core.Bodyweight
import com.mpbunce.forge.core.Cycle
import com.mpbunce.forge.core.ExSet
import com.mpbunce.forge.core.Exercise
import com.mpbunce.forge.core.PersonalBests
import com.mpbunce.forge.core.PlateCalculator
import com.mpbunce.forge.core.Progression
import com.mpbunce.forge.core.SetStatus
import com.mpbunce.forge.core.TimedHold
import com.mpbunce.forge.core.TrainingDay
import com.mpbunce.forge.core.WarmUp
import com.mpbunce.forge.core.WeightConverter
import kotlinx.coroutines.delay

@Composable
fun WorkoutScreen(vm: AppViewModel, s: Screen.Workout) {
    val cycles by vm.cycles.collectAsState()
    val settings by vm.settings.collectAsState()
    val day = cycles.flatMap { it.days }.firstOrNull { it.id == s.dayId }
    val cycle = day?.let { d -> cycles.firstOrNull { it.id == d.cycleId } }
    var adding by remember { mutableStateOf(false) }

    Scaffold(
        topBar = { TopBar(day?.displayName ?: "Workout", vm::back) },
        bottomBar = {
            if (day != null) Column {
                RestBar(vm)
                if (day.completedDate == null) {
                    Button(onClick = { vm.finish(day) }, modifier = Modifier.fillMaxWidth().padding(16.dp)) {
                        Text("Finish workout · ${day.completedSets}/${day.totalSets} sets")
                    }
                } else {
                    OutlinedButton(onClick = { vm.reopen(day) }, modifier = Modifier.fillMaxWidth().padding(16.dp)) { Text("Completed. Tap to reopen") }
                }
            }
        },
    ) { pad ->
        if (day != null && cycle != null) {
            Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Bar(day.completion, if (day.completedDate != null) Palette.good else MaterialTheme.colorScheme.primary)
                day.ordered.forEach { e -> ExerciseCard(vm, e, cycle, cycles, settings.step, settings.bar, settings.smallestPlate) }
                OutlinedButton(onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) { Text("Add exercise") }
            }
            if (adding) AddExerciseDialog(onDismiss = { adding = false }) { n, sets, reps -> vm.addExercise(day, n, sets, reps); adding = false }
        }
    }
}

@Composable
private fun RestBar(vm: AppViewModel) {
    var now by remember { mutableStateOf(System.currentTimeMillis()) }
    LaunchedEffect(vm.restEnd) {
        while (vm.restEnd > System.currentTimeMillis()) { now = System.currentTimeMillis(); delay(250) }
        now = System.currentTimeMillis()
        if (vm.restEnd in 1..now) vm.skipRest()
    }
    val left = ((vm.restEnd - now) / 1000).toInt()
    if (vm.restEnd > 0 && left > 0) {
        Row(
            Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.secondaryContainer).padding(horizontal = 16.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text("Rest  %d:%02d".format(left / 60, left % 60), fontWeight = FontWeight.Bold, fontSize = 18.sp, color = MaterialTheme.colorScheme.onSecondaryContainer)
            Row {
                TextButton(onClick = { vm.addRest(30) }) { Text("+30s") }
                TextButton(onClick = vm::skipRest) { Text("Skip") }
            }
        }
    }
}

@Composable
private fun ExerciseCard(vm: AppViewModel, e: Exercise, cycle: Cycle, all: List<Cycle>, step: Double, bar: Double, smallest: Double) {
    val unit = cycle.weightUnit
    val bw = Bodyweight.isBodyweight(e.name)
    val timed = TimedHold.isTimed(e.name)
    val mode = Progression.mode(e, cycle.template)
    val best = remember(all.size, e.id) { PersonalBests.best(e.name, all, excluding = e.sets.map { it.id }.toSet()) }
    val suggested = vm.suggestedWeight(e, cycle)
    val next = e.orderedSets.firstOrNull { it.status == SetStatus.NotStarted }
    val working = next?.weight ?: suggested
    var showWarmUp by remember { mutableStateOf(false) }

    Card {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Text(e.name, fontWeight = FontWeight.Bold, fontSize = 18.sp, modifier = Modifier.weight(1f))
            if (e.isFullyCompleted) Pill("Done", Palette.good)
        }
        val hints = ArrayList<String>()
        if (suggested != null && !bw && e.sets.none { it.isCompleted }) hints.add("Last: ${WeightConverter.format(suggested)} $unit")
        best?.let { hints.add("Best: ${WeightConverter.format(it.weight)} × ${it.reps}") }
        if (hints.isNotEmpty()) Caption(hints.joinToString("  ·  "))
        if (mode != null && e.sets.isNotEmpty() && e.sets.all { it.isCompleted } && Progression.earnedIncrease(e.orderedSets, mode)) {
            Caption("Hit the top. Add ${WeightConverter.format(step)} $unit next time.", color = Palette.good)
        }
        Row(Modifier.fillMaxWidth()) {
            Caption("Set", Modifier.width(40.dp)); Caption(if (bw) "+$unit" else unit, Modifier.weight(1f)); Caption(if (timed) "Sec" else "Reps", Modifier.weight(1f)); Spacer48()
        }
        e.orderedSets.forEach { s -> SetRow(vm, e, s, cycle, bw, timed) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextButton(onClick = { vm.addSet(e) }) { Text("+ Set") }
            if (!bw && !timed && working != null && working > bar) {
                TextButton(onClick = { showWarmUp = !showWarmUp }) { Text(if (showWarmUp) "Hide plates" else "Plates & warm-up") }
            }
        }
        if (showWarmUp && working != null) {
            val plates = PlateCalculator.plates(working, bar, smallest, cycle.usesKilograms)
            if (plates != null) Caption("${WeightConverter.format(working)} $unit: per side ${PlateCalculator.describe(plates.plates)}" + if (plates.remainder > 0) " (+${WeightConverter.format(plates.remainder)} short)" else "")
            val steps = WarmUp.steps(working, bar, smallest, WarmUp.isBarbell(e.name))
            if (steps.isNotEmpty()) Caption("Warm-up: " + steps.joinToString(", ") { "${WeightConverter.format(it.weight)}×${it.reps}" })
        }
    }
}

@Composable
private fun Spacer48() = Box(Modifier.width(52.dp))

@Composable
private fun SetRow(vm: AppViewModel, e: Exercise, s: ExSet, cycle: Cycle, bw: Boolean, timed: Boolean) {
    var weight by remember(s.id) { mutableStateOf(num(s.weight)) }
    var reps by remember(s.id) { mutableStateOf(s.reps?.toString() ?: "") }
    // A weight filled in by tapping the set (last used) shows up here.
    LaunchedEffect(s.weight) { if (s.weight != null && digits(weight, true).toDoubleOrNull() != s.weight) weight = num(s.weight) }
    LaunchedEffect(s.reps) { if (s.reps != null && reps.toIntOrNull() != s.reps) reps = s.reps.toString() }
    val ranged = Progression.mode(e, cycle.template) == Progression.Mode.Ranges && s.isAmrap && s.amrapTarget != null
    val target = if (ranged && !timed) Progression.rangeText(s) else s.reps?.toString() ?: ""

    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Text("${s.setIndex + 1}", Modifier.width(34.dp), fontWeight = FontWeight.SemiBold)
        OutlinedTextField(
            value = weight, onValueChange = { t -> weight = digits(t, true); s.weight = weight.toDoubleOrNull(); vm.saveSet(s) },
            enabled = s.isEditable || bw, singleLine = true, placeholder = { Text(if (bw) "BW" else "—") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal), modifier = Modifier.weight(1f),
        )
        OutlinedTextField(
            value = reps, onValueChange = { t -> reps = digits(t, false); s.reps = reps.toIntOrNull(); vm.saveSet(s) },
            singleLine = true, placeholder = { Text(target.ifEmpty { "—" }) },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), modifier = Modifier.weight(1f),
        )
        val (bg, label) = when (s.status) {
            SetStatus.NotStarted -> MaterialTheme.colorScheme.surfaceVariant to ""
            SetStatus.Done -> Palette.good to "✓"
            SetStatus.Failed -> Palette.bad to "✕"
        }
        Box(
            Modifier.size(46.dp).clip(CircleShape).background(bg).clickable { vm.tapSet(s, e, cycle) },
            contentAlignment = Alignment.Center,
        ) { Text(label, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 20.sp, textAlign = TextAlign.Center) }
    }
}

@Composable
private fun AddExerciseDialog(onDismiss: () -> Unit, onAdd: (String, Int, Int) -> Unit) {
    var name by remember { mutableStateOf("") }
    var sets by remember { mutableStateOf("3") }
    var reps by remember { mutableStateOf("10") }
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text("Add exercise") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(name, { name = it }, label = { Text("Name") }, singleLine = true)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    NumberField(sets, { sets = it }, "Sets", Modifier.weight(1f), decimal = false)
                    NumberField(reps, { reps = it }, "Reps", Modifier.weight(1f), decimal = false)
                }
            }
        },
        confirmButton = { TextButton(onClick = { onAdd(name, sets.toIntOrNull() ?: 3, reps.toIntOrNull() ?: 10) }, enabled = name.isNotBlank()) { Text("Add") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

@Composable
fun SummaryDialog(vm: AppViewModel) {
    val s = vm.summary ?: return
    AlertDialog(
        onDismissRequest = { vm.summary = null; vm.back() },
        title = { Text("Workout done") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(s.dayName, fontWeight = FontWeight.Bold)
                Text("${s.sets} sets · ${WeightConverter.format(Math.round(s.volume).toDouble())} ${s.unit} lifted")
                if (s.prs.isEmpty()) Caption("No new personal bests today. Keep stacking.")
                s.prs.forEach { Text("🏆 PB  $it", color = Palette.pr, fontWeight = FontWeight.SemiBold) }
            }
        },
        confirmButton = { TextButton(onClick = { vm.summary = null; vm.back() }) { Text("Nice") } },
    )
}
